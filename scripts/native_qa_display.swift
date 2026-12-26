#if FILEMINT_NATIVE_QA
import AppKit

/// Foreground fixtures only. Placement does not isolate keyboard focus.
@MainActor
enum NativeQADisplay {
    struct Display {
        let id: UInt32
        let frame: CGRect
        let visibleFrame: CGRect
    }

    private static var targetID: UInt32?
    private static var observers: [NSObjectProtocol] = []
    private static let placed = NSHashTable<NSWindow>.weakObjects()

    static func preferredID(in displays: [Display], keyDisplay: UInt32?, pointer: CGPoint?) -> UInt32? {
        let active = displays.first { $0.id == keyDisplay }
            ?? pointer.flatMap { point in displays.first { $0.frame.contains(point) } }
        guard let active else { return nil }
        // Mirrored displays do not provide a separate workspace.
        return displays.filter {
            $0.id != active.id && !$0.visibleFrame.isEmpty && $0.frame.intersection(active.frame).isEmpty
        }.max {
            $0.visibleFrame.width * $0.visibleFrame.height < $1.visibleFrame.width * $1.visibleFrame.height
        }?.id
    }

    static func origin(for size: CGSize, in visible: CGRect) -> CGPoint {
        // Keep the tested size and title bar, including on a shorter display.
        CGPoint(x: max(visible.minX, visible.midX - size.width / 2),
                y: min(visible.maxY - size.height, visible.midY - size.height / 2))
    }

    private static func id(_ screen: NSScreen) -> UInt32? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    static var screen: NSScreen? {
        guard let targetID else { return nil }
        let screens = NSScreen.screens
        guard screens.count > 1 else { return nil }
        return screens.first { id($0) == targetID && !$0.visibleFrame.isEmpty }
    }

    /// Call before showing or activating any fixture windows. Keep only the
    /// chosen display ID so taking focus cannot flip subsequent windows back.
    static func install() {
        guard observers.isEmpty, NSScreen.screens.count > 1 else { return }
        let keyDisplay = NSScreen.main.flatMap(id)
        let displays = NSScreen.screens.compactMap { display in
            id(display).map { Display(id: $0, frame: display.frame, visibleFrame: display.visibleFrame) }
        }
        targetID = preferredID(in: displays, keyDisplay: keyDisplay,
                              pointer: keyDisplay == nil ? NSEvent.mouseLocation : nil)
        guard targetID != nil else { return }
        for event in [NSWindow.didBecomeKeyNotification, NSWindow.didChangeOcclusionStateNotification] {
            let token = NotificationCenter.default.addObserver(forName: event, object: nil, queue: .main) { note in
                guard let window = note.object as? NSWindow else { return }
                MainActor.assumeIsolated { placeOnce(window) }
            }
            observers.append(token)
        }
    }

    private static func placeOnce(_ window: NSWindow) {
        // The drawer, its preview and Quick Search manage their own geometry.
        guard window.isVisible, window.styleMask.contains(.titled),
              !window.styleMask.contains(.nonactivatingPanel), !window.styleMask.contains(.fullScreen),
              window.parent == nil, !window.isSheet, window.sheetParent == nil, window.attachedSheet == nil,
              !(window is NSSavePanel), !placed.contains(window), let screen else { return }
        placed.add(window)
        guard window.screen != screen else { return }
        window.setFrameOrigin(origin(for: window.frame.size, in: screen.visibleFrame))
    }
}
#endif
