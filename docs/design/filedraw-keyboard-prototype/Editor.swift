import AppKit

private final class DraftWindow: NSWindow {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // The editor can receive a targeted key while the nonactivating panel's
        // previous menu bar is still active. Paste into the current text selection.
        if event.modifierFlags.intersection([.command, .option, .control, .shift]) == .command,
           event.charactersIgnoringModifiers?.lowercased() == "v",
           let text = firstResponder as? NSTextView, !text.hasMarkedText() {
            text.paste(nil)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
final class PrototypeEditor {
    let window: NSWindow = DraftWindow(contentRect: NSRect(x: 0, y: 0, width: 730, height: 510),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
    let textView = NSTextView()
    var onDrawer: (() -> Void)?
    var onLauncher: (() -> Void)?

    init(drawerKey: String, launcherKey: String) {
        window.title = "采购说明 · FileDraw 键盘原型"
        window.setAccessibilityIdentifier("prototype.editorWindow")
        window.minSize = NSSize(width: 560, height: 440)
        window.isReleasedWhenClosed = false
        let root = NSView()
        window.contentView = root

        let heading = NSTextField(labelWithString: "采购说明")
        heading.font = .systemFont(ofSize: 34, weight: .semibold)
        let task = NSTextField(wrappingLabelWithString: "找出正文写着「含运费」的那份报价，把文件路径贴到附件位置。")
        task.font = .systemFont(ofSize: 14)
        task.textColor = .secondaryLabelColor

        textView.isRichText = false
        textView.allowsUndo = true
        textView.font = .systemFont(ofSize: 17)
        textView.textContainerInset = NSSize(width: 16, height: 16)
        textView.string = "请按含运费的版本核对本次采购价格。\n\n附件位置　"
        textView.setAccessibilityIdentifier("prototype.editorText")
        textView.setAccessibilityLabel("采购说明正文")
        textView.setSelectedRange(NSRange(location: (textView.string as NSString).length, length: 0))
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        let scroll = NSScrollView()
        scroll.documentView = textView
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder

        let actions = NSStackView(views: [
            entry("FileDraw", drawerKey, #selector(openDrawer)),
            entry("Quick Search", launcherKey, #selector(openLauncher))
        ])
        actions.orientation = .horizontal
        actions.spacing = 10
        let hint = NSTextField(wrappingLabelWithString: "在抽屉按 ⌘F 搜「pdf」。空格预览，↑↓ 比对，Esc 回列表，↩ 改名。")
        hint.textColor = .secondaryLabelColor
        hint.font = .systemFont(ofSize: 12)
        for view in [heading, task, scroll, actions, hint] {
            root.addSubview(view)
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        NSLayoutConstraint.activate([
            heading.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 28),
            heading.topAnchor.constraint(equalTo: root.topAnchor, constant: 25),
            task.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            task.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -28),
            task.topAnchor.constraint(equalTo: heading.bottomAnchor, constant: 7),
            scroll.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: task.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: task.bottomAnchor, constant: 22),
            scroll.bottomAnchor.constraint(equalTo: actions.topAnchor, constant: -18),
            actions.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            hint.topAnchor.constraint(equalTo: actions.bottomAnchor, constant: 12),
            hint.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            hint.trailingAnchor.constraint(equalTo: task.trailingAnchor),
            hint.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -21)
        ])
        window.initialFirstResponder = textView
        window.center()
    }

    private func entry(_ name: String, _ key: String, _ action: Selector) -> NSButton {
        let button = NSButton(title: "\(name)   \(key)", target: self, action: action)
        button.controlSize = .large
        button.bezelStyle = .rounded
        button.setAccessibilityLabel(name + " " + key)
        return button
    }

    @objc private func openDrawer() { onDrawer?() }
    @objc private func openLauncher() { onLauncher?() }
}
