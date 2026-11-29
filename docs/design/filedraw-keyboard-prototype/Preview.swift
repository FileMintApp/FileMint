import AppKit
import PDFKit

func makeSamples(in directory: URL) throws -> [SampleItem] {
    let downloads = directory.resolvingSymlinksInPath().appendingPathComponent("下载", isDirectory: true)
    let fm = FileManager.default
    guard mkdir(downloads.path, 0o700) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    func openFolder(_ url: URL) throws -> FileHandle {
        let fd = open(url.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        return FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    }
    let downloadHandle = try openFolder(downloads)
    let definitions = [
        ("报价-C.pdf", "10:42", "不含运费", "本报价不含运费。运输费用按实际承运单据另行结算。"),
        ("报价归档", "10:38", "", ""),
        ("报价-B.pdf", "10:31", "含运费", "本报价含运费。送货至约定收货地址，无需另付运输费用。"),
        ("报价-A.pdf", "09:15", "旧报价", "本版为旧报价，供核对历史条款使用。")
    ]
    return try definitions.map { name, time, clause, detail in
        let folder = clause.isEmpty
        let url = downloads.appendingPathComponent(name, isDirectory: folder)
        var children: [SampleItem] = []
        if folder {
            try fm.createDirectory(at: url, withIntermediateDirectories: false)
            let child = url.appendingPathComponent("历史报价.pdf")
            try writeSampleQuotation(to: child, clause: "归档报价", detail: "本份报价已归档，留作历史采购记录。")
            let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
            if let date = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: yesterday) {
                try fm.setAttributes([.modificationDate: date], ofItemAtPath: child.path)
            }
            children = [try SampleItem(url: child, isFolder: false, parent: openFolder(url))]
        } else {
            try writeSampleQuotation(to: url, clause: clause, detail: detail)
        }
        let parts = time.split(separator: ":").compactMap { Int($0) }
        if let date = Calendar.current.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: Date()) {
            try fm.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
        }
        return try SampleItem(url: url, isFolder: folder, parent: downloadHandle, children: children)
    }
}

private func writeSampleQuotation(to url: URL, clause: String, detail: String) throws {
    var page = CGRect(x: 0, y: 0, width: 480, height: 610)
    guard let context = CGContext(url as CFURL, mediaBox: &page, nil) else { throw CocoaError(.fileWriteUnknown) }
    let ink = NSColor(srgbRed: 0.10, green: 0.18, blue: 0.17, alpha: 1)
    let muted = NSColor(srgbRed: 0.33, green: 0.40, blue: 0.38, alpha: 1)
    let mint = NSColor(srgbRed: 0.15, green: 0.38, blue: 0.30, alpha: 1)
    let wash = NSColor(srgbRed: 0.91, green: 0.95, blue: 0.92, alpha: 1)
    let hairline = NSColor(srgbRed: 0.81, green: 0.85, blue: 0.83, alpha: 1)
    func line(_ string: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat,
              _ weight: NSFont.Weight = .regular, _ color: NSColor? = nil) {
        let font = NSFont.systemFont(ofSize: size, weight: weight)
        (string as NSString).draw(at: NSPoint(x: x, y: y), withAttributes: [.font: font, .foregroundColor: color ?? ink])
    }
    func fill(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ color: NSColor) {
        context.setFillColor(color.cgColor)
        context.fill(CGRect(x: x, y: y, width: width, height: height))
    }
    for number in 1...2 {
        context.beginPDFPage(nil)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        fill(0, 0, 480, 610, .white)
        line("杉野纸业", 35, 554, 15, .semibold, mint)
        line("供应商报价", 376, 556, 12, .regular, muted)
        fill(35, 535, 410, 1, hairline)
        if number == 1 {
            line("办公耗材采购报价", 35, 470, 30, .semibold)
            line("采购项目　A4 办公用纸 · 80 g/m²", 36, 438, 14, .regular, muted)
            fill(35, 272, 410, 124, wash)
            fill(35, 272, 3, 124, mint)
            line("配送条款", 53, 365, 13, .semibold, mint)
            line(clause, 51, 314, 31, .semibold)
            line(detail, 35, 236, 13)
            line("供货数量", 35, 174, 12, .regular, muted)
            line("20 箱", 35, 144, 19, .medium)
            line("商品小计", 253, 174, 12, .regular, muted)
            line("¥ 2,400.00", 253, 144, 19, .medium)
        } else {
            line("交付明细", 35, 470, 30, .semibold)
            line("下单前核对数量、包装及送达要求。", 36, 438, 14, .regular, muted)
            let rows = [("产品", "A4 办公用纸 · 80 g/m²"), ("数量", "20 箱，每箱 5 包"), ("单价", "¥ 120.00 / 箱"),
                        ("配送", clause), ("交期", "确认订单后 3 个工作日内")]
            for (offset, row) in rows.enumerated() {
                let y = CGFloat(376 - offset * 45)
                line(row.0, 35, y, 14, .regular, muted)
                line(row.1, 145, y, 15, .medium)
                fill(35, y - 11, 410, 1, hairline)
            }
        }
        fill(35, 61, 410, 1, hairline)
        line(url.lastPathComponent, 35, 34, 11, .regular, muted)
        line("\(number) / 2", 415, 34, 11, .regular, muted)
        NSGraphicsContext.restoreGraphicsState()
        context.endPDFPage()
    }
    context.closePDF()
}

private final class PreviewPanel: NSPanel {
    var onEscape: (() -> Void)?
    var focusChanged: ((Bool) -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func becomeKey() {
        super.becomeKey()
        focusChanged?(true)
    }
    override func resignKey() {
        super.resignKey()
        focusChanged?(false)
    }
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 53 {
            onEscape?()
        } else {
            super.sendEvent(event)
        }
    }
}

@MainActor
final class PrototypePreview: NSObject {
    private let panel = PreviewPanel(contentRect: .zero, styleMask: [.titled, .nonactivatingPanel],
                                     backing: .buffered, defer: false)
    private let pdf = PDFView()
    private let name = NSTextField(labelWithString: "")
    private let position = NSTextField(labelWithString: "")
    private let status = NSTextField(wrappingLabelWithString: "")
    private let hint = NSTextField(labelWithString: "")
    private var displayedItem: SampleItem?
    var onClose: (() -> Void)?
    var onPrevious: (() -> Void)?
    var onNext: (() -> Void)?
    var windows: [NSWindow] { panel.isVisible ? [panel] : [] }

    override init() {
        super.init()
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.title = "文件预览"
        panel.onEscape = { [weak self] in self?.onClose?() }
        let root = NSView()
        panel.contentView = root
        pdf.autoScales = true
        pdf.displayMode = .singlePageContinuous
        pdf.displaysPageBreaks = true
        pdf.backgroundColor = NSColor(calibratedWhite: 0.93, alpha: 1)
        pdf.setAccessibilityLabel("PDF 正文")
        name.font = .systemFont(ofSize: 16, weight: .semibold)
        name.lineBreakMode = .byTruncatingMiddle
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        position.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        position.textColor = .secondaryLabelColor
        let previous = NSButton(image: NSImage(systemSymbolName: "chevron.up", accessibilityDescription: "上一项")!,
                                target: self, action: #selector(goPrevious))
        let next = NSButton(image: NSImage(systemSymbolName: "chevron.down", accessibilityDescription: "下一项")!,
                            target: self, action: #selector(goNext))
        for button in [previous, next] {
            button.bezelStyle = .texturedRounded
            button.setAccessibilityRole(.button)
        }
        previous.toolTip = "上一项"
        next.toolTip = "下一项"
        let header = NSStackView(views: [name, position, previous, next])
        header.spacing = 9
        header.alignment = .centerY
        name.setContentHuggingPriority(.defaultLow, for: .horizontal)
        status.font = .systemFont(ofSize: 16, weight: .medium)
        status.alignment = .center
        status.textColor = .secondaryLabelColor
        hint.stringValue = "↑ ↓  换文件       Tab  进入正文       Esc  收起预览"
        hint.font = .systemFont(ofSize: 12)
        hint.textColor = .secondaryLabelColor
        panel.focusChanged = { [weak hint] focused in
            hint?.stringValue = focused ? "方向键  阅读正文       Tab  切换控件       Esc  返回列表"
                : "↑ ↓  换文件       Tab  进入正文       Esc  收起预览"
        }
        for view in [header, pdf, status, hint] {
            view.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(view)
        }
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            header.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),
            header.topAnchor.constraint(equalTo: root.topAnchor), header.heightAnchor.constraint(equalToConstant: 44),
            pdf.leadingAnchor.constraint(equalTo: root.leadingAnchor), pdf.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            pdf.topAnchor.constraint(equalTo: header.bottomAnchor), pdf.bottomAnchor.constraint(equalTo: hint.topAnchor, constant: -8),
            hint.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 15),
            hint.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -8),
            status.centerXAnchor.constraint(equalTo: pdf.centerXAnchor), status.centerYAnchor.constraint(equalTo: pdf.centerYAnchor)
        ])
        panel.initialFirstResponder = pdf
        pdf.nextKeyView = previous
        previous.nextKeyView = next
        next.nextKeyView = pdf
    }

    func show(item: SampleItem, index: Int, count: Int, relativeTo drawer: NSWindow) {
        name.stringValue = item.url.lastPathComponent
        position.stringValue = "\(index + 1) / \(count)"
        // The caller navigates synthetic fixtures only; never look up a provider or enumerate siblings.
        let keepPage = displayedItem?.isSameItem(as: item) == true && pdf.document != nil && (try? item.validate()) != nil
        if !keepPage {
            let document = item.isFolder ? nil : (try? item.previewData()).flatMap(PDFDocument.init(data:))
            pdf.document = document
            if let first = document?.page(at: 0) { pdf.go(to: first) }
            displayedItem = item
        }
        pdf.isHidden = pdf.document == nil
        status.isHidden = pdf.document != nil
        status.stringValue = item.isFolder ? "文件夹没有可预览的正文" : "此文件暂时无法预览"
        if panel.parent !== drawer {
            panel.parent?.removeChildWindow(panel)
            drawer.addChildWindow(panel, ordered: .above)
        }
        if let screen = drawer.screen ?? NSScreen.main {
            let area = screen.visibleFrame.insetBy(dx: 10, dy: 10)
            let space = drawer.frame.minX - area.minX - 8
            let width = min(space >= 400 ? space : area.width, 560)
            let height = min(area.height, max(540, min(drawer.frame.height + 90, 810)))
            let x = space >= 400 ? drawer.frame.minX - width - 8 : area.minX
            let y = max(area.minY, min(area.maxY - height, drawer.frame.midY - height / 2))
            let frame = NSRect(x: x, y: y, width: width, height: height)
            if panel.frame != frame { panel.setFrame(frame, display: true) }
        }
        panel.orderFront(nil)
    }

    func focusContent() {
        guard panel.isVisible, pdf.document != nil else { return }
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(pdf)
    }

    func hide() {
        panel.orderOut(nil)
        panel.parent?.removeChildWindow(panel)
        pdf.document = nil
        displayedItem = nil
    }

    @objc private func goPrevious() { onPrevious?() }
    @objc private func goNext() { onNext?() }
}
