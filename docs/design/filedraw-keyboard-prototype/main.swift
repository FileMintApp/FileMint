import AppKit

@MainActor
final class PrototypeSession: NSObject, NSApplicationDelegate {
    private var shortcuts: PrototypeShortcuts!
    private var drawer: PrototypeDrawer!
    private let launcher = PrototypeLauncher()
    private var editor: PrototypeEditor!
    private var source: NSRunningApplication?
    private var editorWasSource = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            let directory = FileManager.default.temporaryDirectory
                .appendingPathComponent("FileDraw-" + UUID().uuidString.prefix(8), isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            drawer = PrototypeDrawer(items: try makeSamples(in: directory))
        } catch {
            let alert = NSAlert(error: error)
            alert.runModal()
            NSApp.terminate(nil)
            return
        }
        shortcuts = PrototypeShortcuts { [weak self] id in
            if id == 1 { self?.toggleDrawer() } else { self?.toggleLauncher() }
        }
        editor = PrototypeEditor(drawerKey: shortcuts.drawerTitle, launcherKey: shortcuts.launcherTitle)
        editor.onDrawer = { [weak self] in self?.toggleDrawer() }
        editor.onLauncher = { [weak self] in self?.toggleLauncher() }
        drawer.onDismiss = { [weak self] in self?.finish() }
        launcher.onDismiss = { [weak self] in self?.finish() }
        // The launcher dispatches an app-level open command. FileDraw owns its location and selection.
        launcher.onOpenDrawer = { [weak self] in self?.showDrawer() }
        installMenus()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(activated(_:)),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(editorBecameKey),
            name: NSWindow.didBecomeKeyNotification, object: editor.window)
        editor.window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        editor.window.makeFirstResponder(editor.textView)
    }

    private var screen: NSScreen {
        NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }
            ?? editor.window.screen ?? NSScreen.screens[0]
    }

    private func captureSource() {
        guard source == nil else { return }
        source = NSWorkspace.shared.frontmostApplication
        editorWasSource = source?.processIdentifier == ProcessInfo.processInfo.processIdentifier
    }

    private func toggleDrawer() {
        guard !composing, !drawer.isRenaming, !drawer.isCreatingFolder, !drawer.isChoosingMoveDestination else { return }
        if drawer.isKey { finish(); return }
        captureSource()
        launcher.hide()
        showDrawer()
    }

    private func showDrawer() { drawer.show(reset: !drawer.isVisible, on: screen) }

    private func toggleLauncher() {
        guard !composing, !drawer.isRenaming, !drawer.isCreatingFolder, !drawer.isChoosingMoveDestination else { return }
        if launcher.isVisible { finish(); return }
        captureSource()
        drawer.hide()
        launcher.show(on: screen)
    }

    private var composing: Bool {
        (NSApp.keyWindow?.firstResponder as? NSTextInputClient)?.hasMarkedText() == true
    }

    /// A nonactivating panel can naturally yield typing to another app. Never bring a
    /// former source back to the front after the user has deliberately switched away.
    private func finish() {
        let returnToEditor = editorWasSource
        let previous = source
        source = nil
        editorWasSource = false
        drawer.hide()
        launcher.hide()
        let front = NSWorkspace.shared.frontmostApplication
        if returnToEditor, NSApp.isActive, editor.window.isVisible {
            editor.window.makeKeyAndOrderFront(nil)
            editor.window.makeFirstResponder(editor.textView)
        } else if !returnToEditor, let previous, !previous.isTerminated,
                  previous.processIdentifier != front?.processIdentifier,
                  front?.processIdentifier == ProcessInfo.processInfo.processIdentifier {
            previous.activate(options: [])
        }
    }

    @objc private func activated(_ notification: Notification) {
        guard let source, let active = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              active.processIdentifier != source.processIdentifier,
              active.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        abandon()
    }

    @objc private func editorBecameKey() {
        // Child panels can transiently yield key status while switching from the launcher.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.source != nil, self.editor.window.isKeyWindow else { return }
            self.abandon()
        }
    }

    private func abandon() {
        source = nil
        editorWasSource = false
        drawer.hide()
        launcher.hide()
    }

    private func installMenus() {
        let bar = NSMenu()
        let appItem = bar.addItem(withTitle: "", action: nil, keyEquivalent: "")
        let appMenu = NSMenu()
        appItem.submenu = appMenu
        appMenu.addItem(withTitle: "退出键盘原型", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let editItem = bar.addItem(withTitle: "编辑", action: nil, keyEquivalent: "")
        let edit = NSMenu(title: "编辑")
        editItem.submenu = edit
        for (title, action, key) in [("撤销", "undo:", "z"), ("剪切", "cut:", "x"), ("复制", "copy:", "c"),
                                     ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a")] {
            edit.addItem(withTitle: title, action: NSSelectorFromString(action), keyEquivalent: key)
        }
        NSApp.mainMenu = bar
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification: Notification) { shortcuts?.stop() }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let session = PrototypeSession()
    app.setActivationPolicy(.regular)
    app.delegate = session
    withExtendedLifetime(session) { app.run() }
}
