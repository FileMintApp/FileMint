import AppKit
import QuickLookUI

/// The drawer keeps list focus until the user enters this nonactivating child.
@MainActor
final class FileDrawerPreviewPanel: NSPanel {
    var dismissPreview: (() -> Void)?
    var showActions: (() -> Void)?
    var step: ((Int) -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    private let content = NSView()
    private let status = NSTextField(labelWithString: "")
    private let hints = NSTextField(labelWithString: "")
    private let previous = NSButton()
    private let next = NSButton()
    private var preview: QLPreviewView?
    private var displayedURL: URL?
    private var grant: FileDrawerGrant?

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 580, height: 620),
                   styleMask: [.titled, .closable, .resizable, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        identifier = .init("io.github.daigua.filemint.drawer.preview")
        isReleasedWhenClosed = false
        isRestorable = false
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = false
        hidesOnDeactivate = false
        animationBehavior = .none
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        level = .floating
        contentMinSize = NSSize(width: 240, height: 260)

        let root = NSView()
        contentView = root
        let buttons = NSStackView(views: [previous, next])
        buttons.spacing = 5
        for (button, symbol, action) in [(previous, "chevron.up", #selector(previousFile)),
                                         (next, "chevron.down", #selector(nextFile))] {
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            button.bezelStyle = .texturedRounded
            button.target = self
            button.action = action
        }
        status.textColor = .secondaryLabelColor
        status.alignment = .center
        status.setAccessibilityIdentifier("drawer.manualPreview.status")
        hints.font = .systemFont(ofSize: 11)
        hints.textColor = .secondaryLabelColor
        hints.lineBreakMode = .byTruncatingTail
        let footer = NSStackView(views: [hints, NSView(), buttons])
        footer.alignment = .centerY
        footer.spacing = 8
        hints.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        for view in [content, footer] {
            view.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(view)
        }
        status.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(status)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            content.topAnchor.constraint(equalTo: root.topAnchor),
            content.bottomAnchor.constraint(equalTo: footer.topAnchor),
            status.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            status.centerYAnchor.constraint(equalTo: content.centerYAnchor),
            footer.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 12),
            footer.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -12),
            footer.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            footer.heightAnchor.constraint(equalToConstant: 36)
        ])
    }

    func place(beside frame: NSRect, on screen: NSScreen) {
        let area = screen.visibleFrame.insetBy(dx: 6, dy: 6)
        let left = frame.minX - area.minX - 8
        let right = area.maxX - frame.maxX - 8
        let beside = max(left, right) >= 360
        let width = min(620, beside ? max(left, right) : area.width)
        let height = min(area.height, max(500, min(760, frame.height + 80)))
        let x = beside ? (left >= right ? frame.minX - width - 8 : frame.maxX + 8)
            : max(area.minX, min(area.maxX - width, frame.midX - width / 2))
        let y = max(area.minY, min(area.maxY - height, frame.midY - height / 2))
        setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
    }

    func display(_ value: FileDrawerManualPreview, grant: FileDrawerGrant?, model: FileDrawerModel) {
        title = "\(value.entry.name)   \(value.index + 1) / \(value.count)"
        previous.setAccessibilityLabel(model.text("Previous File", "上一项"))
        next.setAccessibilityLabel(model.text("Next File", "下一项"))
        previous.isEnabled = value.count > 1
        next.isEnabled = value.count > 1
        hints.stringValue = model.settings.committedPreferences.fileDrawer.showsShortcutHints
            ? (isKeyWindow ? model.text("Esc Close Preview", "Esc 收起预览")
              : model.text("↑↓ Change File   Tab Read Preview   Esc Close", "↑↓ 换文件   Tab 进入预览   Esc 收起"))
            : ""
        let url = value.status == .ready ? value.entry.url : nil
        if displayedURL != url {
            clearContent()
            if let url, let view = QLPreviewView(frame: content.bounds, style: .normal) {
                self.grant = grant
                displayedURL = url
                preview = view
                view.shouldCloseWithWindow = false
                view.autostarts = false
                view.autoresizingMask = [.width, .height]
                view.setAccessibilityIdentifier("drawer.manualPreview.content")
                content.addSubview(view)
                view.previewItem = url as NSURL
                view.nextKeyView = previous
                previous.nextKeyView = next
                next.nextKeyView = view
            }
        }
        status.isHidden = preview != nil
        status.stringValue = value.status == .loading
            ? model.text("Loading preview…", "正在加载预览…")
            : model.text("No preview available", "此项目暂无预览")
    }

    func focusContent() {
        makeKeyAndOrderFront(nil)
        if let preview, focusReader(in: preview) { return }
        makeFirstResponder(previous)
    }

    private func focusReader(in view: NSView) -> Bool {
        guard !view.isHiddenOrHasHiddenAncestor else { return false }
        if view.acceptsFirstResponder, makeFirstResponder(view) { return true }
        return view.subviews.contains { focusReader(in: $0) }
    }

    func clearContent() {
        preview?.close()
        preview?.removeFromSuperview()
        preview = nil
        displayedURL = nil
        grant = nil
    }

    @objc private func previousFile() { step?(-1) }
    @objc private func nextFile() { step?(1) }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 53, !event.isARepeat,
           (firstResponder as? NSTextView)?.hasMarkedText() != true {
            dismissPreview?()
        } else {
            super.sendEvent(event)
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard isKeyWindow, let command = FileDrawerCommand.match(event),
              (firstResponder as? NSTextView)?.hasMarkedText() != true else {
            return super.performKeyEquivalent(with: event)
        }
        switch command {
        case .actions: if !event.isARepeat { showActions?() }
        case .close: if !event.isARepeat { dismissPreview?() }
        default: return super.performKeyEquivalent(with: event)
        }
        return true
    }

    override func performClose(_ sender: Any?) { dismissPreview?() }
}
