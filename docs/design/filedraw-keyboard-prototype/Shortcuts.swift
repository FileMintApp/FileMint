import AppKit
import Carbon

/// Register just the two demo shortcuts. The app can coexist with an installed FileMint.
@MainActor
final class PrototypeShortcuts {
    private var handler: EventHandlerRef?
    private var registrations: [EventHotKeyRef] = []
    private var localBindings: [UInt16: (id: UInt32, flags: NSEvent.ModifierFlags)] = [:]
    private var localMonitor: Any?
    private let perform: (UInt32) -> Void
    private let signature: OSType = 0x46444B50
    private(set) var drawerTitle = "点按打开"
    private(set) var launcherTitle = "点按打开"

    init(perform: @escaping (UInt32) -> Void) {
        self.perform = perform
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))
        let status = InstallEventHandler(GetEventDispatcherTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                    nil, MemoryLayout<EventHotKeyID>.size, nil, &key) == noErr else {
                return OSStatus(eventNotHandledErr)
            }
            return MainActor.assumeIsolated {
                let owner = Unmanaged<PrototypeShortcuts>.fromOpaque(context).takeUnretainedValue()
                guard key.signature == owner.signature else { return OSStatus(eventNotHandledErr) }
                owner.perform(key.id)
                return noErr
            }
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
        if status == noErr {
            drawerTitle = register(id: 1, code: kVK_ANSI_D, letter: "D")
            launcherTitle = register(id: 2, code: kVK_ANSI_K, letter: "K")
            // Targeted key events delivered directly to our editor bypass the system hotkey dispatcher.
            localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, let binding = localBindings[event.keyCode],
                      event.modifierFlags.intersection([.control, .option, .command, .shift]) == binding.flags else { return event }
                if !event.isARepeat { perform(binding.id) }
                return nil
            }
        }
    }

    private func register(id: UInt32, code: Int, letter: String) -> String {
        let base = UInt32(controlKey | optionKey)
        var reserved: Unmanaged<CFArray>?
        let known = CopySymbolicHotKeys(&reserved) == noErr ? reserved?.takeRetainedValue() as? [[String: Any]] : nil
        for (flags, label) in [(base, "⌃⌥"), (base | UInt32(shiftKey), "⌃⌥⇧")] {
            let systemUsesKey = known?.contains {
                ($0[kHISymbolicHotKeyEnabled] as? NSNumber)?.boolValue == true &&
                ($0[kHISymbolicHotKeyCode] as? NSNumber)?.intValue == code &&
                ($0[kHISymbolicHotKeyModifiers] as? NSNumber)?.uint32Value == flags
            } ?? false
            if systemUsesKey { continue }
            var ref: EventHotKeyRef?
            if RegisterEventHotKey(UInt32(code), flags, EventHotKeyID(signature: signature, id: id),
                                   GetEventDispatcherTarget(), OptionBits(kEventHotKeyExclusive), &ref) == noErr,
               let ref {
                registrations.append(ref)
                localBindings[UInt16(code)] = (id, flags == base ? [.control, .option] : [.control, .option, .shift])
                return label + letter
            }
        }
        return "点按打开"
    }

    func stop() {
        if let localMonitor { NSEvent.removeMonitor(localMonitor); self.localMonitor = nil }
        registrations.forEach { UnregisterEventHotKey($0) }
        registrations.removeAll()
        if let handler { RemoveEventHandler(handler); self.handler = nil }
    }
}
