import AppKit

private final class LauncherPanel: NSPanel {
    var dismissLauncher: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) {
        guard (firstResponder as? NSTextView)?.hasMarkedText() != true else { return }
        dismissLauncher?()
    }
}

@MainActor
final class PrototypeLauncher: NSObject, NSSearchFieldDelegate {
    var onOpenDrawer: (() -> Void)?
    var onDismiss: (() -> Void)?
    var isVisible: Bool { window.isVisible }
    var window: NSWindow { panel }

    private let panel = LauncherPanel(
        contentRect: NSRect(x: 0, y: 0, width: 540, height: 218),
        styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
        backing: .buffered,
        defer: false
    )
    private let search = NSSearchField()
    private let result = NSButton()
    private let empty = NSTextField(labelWithString: "没有匹配的命令")
    private let hint = NSTextField(labelWithString: "")
    private let aliases = ["filedraw", "filedrawer", "drawer", "打开filedraw", "文件抽屉", "打开文件抽屉", "openfiledraw"]

    override init() {
        super.init()
        panel.title = "FileMint 快速启动器"
        panel.dismissLauncher = { [weak self] in self?.dismiss() }
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = true
        panel.becomesKeyOnlyIfNeeded = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]

        let content = NSVisualEffectView()
        content.material = .popover
        content.state = .active
        panel.contentView = content

        let title = NSTextField(labelWithString: "FileMint 快速启动器")
        title.font = .systemFont(ofSize: 14, weight: .semibold)

        search.font = .systemFont(ofSize: 19)
        search.controlSize = .large
        search.placeholderString = "搜索 FileMint 命令"
        search.setAccessibilityLabel("搜索 FileMint 命令")
        search.delegate = self

        result.title = "打开 FileDraw"
        result.image = NSImage(systemSymbolName: "sidebar.left", accessibilityDescription: nil)
        result.imagePosition = .imageLeading
        result.imageHugsTitle = true
        result.alignment = .left
        result.font = .systemFont(ofSize: 15, weight: .medium)
        result.bezelStyle = .rounded
        result.controlSize = .large
        result.target = self
        result.action = #selector(openDrawer)
        empty.font = .systemFont(ofSize: 14)
        empty.textColor = .secondaryLabelColor
        hint.font = .systemFont(ofSize: 12)
        hint.textColor = .secondaryLabelColor

        for view in [title, search, result, empty, hint] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }
        let inset: CGFloat = 22
        NSLayoutConstraint.activate([
            title.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: inset),
            title.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            search.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 14),
            search.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            search.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -inset),
            search.heightAnchor.constraint(equalToConstant: 40),
            result.topAnchor.constraint(equalTo: search.bottomAnchor, constant: 16),
            result.leadingAnchor.constraint(equalTo: search.leadingAnchor),
            result.trailingAnchor.constraint(equalTo: search.trailingAnchor),
            result.heightAnchor.constraint(equalToConstant: 40),
            empty.leadingAnchor.constraint(equalTo: result.leadingAnchor, constant: 7),
            empty.centerYAnchor.constraint(equalTo: result.centerYAnchor),
            hint.leadingAnchor.constraint(equalTo: search.leadingAnchor),
            hint.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20)
        ])
        panel.initialFirstResponder = search
        updateResults()
    }

    func show(on screen: NSScreen) {
        updateResults()
        let frame = screen.visibleFrame
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2))
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(search)
        if let editor = search.currentEditor() as? NSTextView, !editor.hasMarkedText() {
            editor.selectAll(nil)
        }
    }

    func hide() {
        panel.orderOut(nil)
    }

    private func dismiss() {
        hide()
        onDismiss?()
    }

    private func updateResults() {
        let term = search.stringValue.folding(options: [.caseInsensitive, .widthInsensitive], locale: .current)
            .split(whereSeparator: { $0.isWhitespace }).joined()
        let matches = term.isEmpty || aliases.contains { $0.contains(term) }
        result.isHidden = !matches
        empty.isHidden = matches
        hint.stringValue = matches ? "↩ 打开 FileDraw     esc 收起" : "esc 收起"
    }

    func controlTextDidChange(_ notification: Notification) {
        updateResults()
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        guard !textView.hasMarkedText() else { return false }
        switch commandSelector {
        case #selector(NSResponder.insertNewline(_:)):
            if !result.isHidden { openDrawer() }
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            dismiss()
            return true
        default:
            return false
        }
    }

    @objc private func openDrawer() {
        guard !result.isHidden else { return }
        search.stringValue = ""
        updateResults()
        hide()
        onOpenDrawer?()
    }
}
