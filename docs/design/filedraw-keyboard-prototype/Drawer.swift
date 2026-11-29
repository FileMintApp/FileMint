import AppKit

private final class PrototypeFileRow: NSTableRowView {
    var theme = PrototypeTheme.mint { didSet { needsDisplay = true } }
    override var interiorBackgroundStyle: NSView.BackgroundStyle { .normal }
    override func drawSelection(in dirtyRect: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 2, dy: 1), xRadius: 6, yRadius: 6)
        theme.selection.setFill()
        shape.fill()
        theme.accent.withAlphaComponent(0.5).setStroke()
        shape.stroke()
    }
}

@MainActor
final class PrototypeDrawer: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {
    let window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 460, height: 585),
                         styleMask: [.titled, .closable, .fullSizeContentView, .nonactivatingPanel], backing: .buffered, defer: false)
    var onDismiss: (() -> Void)?
    var isVisible: Bool { window.isVisible }
    var isKey: Bool { window.isKeyWindow || preview.windows.contains(where: { $0.isKeyWindow }) }
    var isRenaming: Bool { renaming != nil }

    private let browser: SampleBrowser
    private var visible: [SampleItem]
    private let preview = PrototypePreview()
    private var previewOpen = false
    private var actionOpen = false
    private var foldersFirst = false
    private var newestFirst = true
    private var updatingList = false
    private var actionIndex = 0
    private var eventMonitor: Any?
    private let files = NSTableView()
    private var prototypeTheme = PrototypeTheme.mint
    private let themePicker = NSPopUpButton(frame: .zero, pullsDown: false)
    private let folderIcon = NSImageView()
    private let clearSelectionButton = NSButton()
    private let filter = NSSearchField()
    private let actionField = NSSearchField()
    private let actionCard = NSVisualEffectView()
    private let actionScope = NSTextField(labelWithString: "")
    private let actionIcon = NSImageView()
    private let actionTitle = NSTextField(labelWithString: "")
    private let actionRows = NSStackView()
    private let actionGuide = NSTextField(labelWithString: "")
    private let folderForm = NSStackView()
    private let commandPage = NSStackView()
    private let movePage = NSStackView()
    private let moveTable = NSTableView()
    private let moveItems = NSTextField(labelWithString: "")
    private let moveError = NSTextField(wrappingLabelWithString: "")
    private let moveConfirm = NSButton()
    private var moveSelection: [SampleItem] = []
    private var destinations: [SampleItem] = []
    private var moveListHeight: NSLayoutConstraint!
    private var commandsBottom: NSLayoutConstraint!
    private var folderBottom: NSLayoutConstraint!
    private var moveBottom: NSLayoutConstraint!
    private let folderName = NSTextField(string: "")
    private let folderError = NSTextField(wrappingLabelWithString: "")
    var isCreatingFolder: Bool { actionOpen && !folderForm.isHidden }
    var isChoosingMoveDestination: Bool { actionOpen && !movePage.isHidden }
    private let status = NSTextField(labelWithString: "")
    private let countLabel = NSTextField(labelWithString: "")
    private let locationLabel = NSTextField(labelWithString: "")
    private let backButton = NSButton()
    private let sortButton = NSPopUpButton(frame: .zero, pullsDown: true)
    private let actionButton = NSButton(title: "操作  ⌘K", target: nil, action: nil)
    private var statusReset: DispatchWorkItem?
    private var renaming: SampleItem?
    private var renameField: NSTextField?
    private weak var originalLabel: NSTextField?

    init(items: [SampleItem]) {
        browser = SampleBrowser(items: items)
        visible = items
        super.init()
        buildWindow()
        buildActions()
        preview.onClose = { [weak self] in self?.endPreview() }
        preview.onPrevious = { [weak self] in self?.step(-1) }
        preview.onNext = { [weak self] in self?.step(1) }
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { [weak self] event in
            guard let self else { return event }
            if event.type == .leftMouseDown {
                if let field = renameField, event.window === window,
                   !field.bounds.contains(field.convert(event.locationInWindow, from: nil)) {
                    finishEditingName()
                    focusList()
                    refreshStatus()
                }
                if actionOpen, event.window === window,
                   !actionCard.bounds.contains(actionCard.convert(event.locationInWindow, from: nil)),
                   !actionButton.bounds.contains(actionButton.convert(event.locationInWindow, from: nil)) {
                    closeActions()
                }
                return event
            }
            return handle(event) ? nil : event
        }
        refreshList()
    }

    private var selectedEntries: [SampleItem] {
        files.selectedRowIndexes.compactMap { visible.indices.contains($0) ? visible[$0] : nil }
    }

    private var selected: SampleItem? {
        guard files.numberOfSelectedRows == 1, visible.indices.contains(files.selectedRow) else { return nil }
        return visible[files.selectedRow]
    }

    private func label(_ title: String, size: CGFloat, weight: NSFont.Weight, secondary: Bool = false) -> NSTextField {
        let field = NSTextField(labelWithString: title)
        field.font = .systemFont(ofSize: size, weight: weight)
        field.textColor = secondary ? .secondaryLabelColor : .labelColor
        field.lineBreakMode = .byTruncatingMiddle
        return field
    }

    private func buildWindow() {
        window.title = "FileDraw · 下载"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.isFloatingPanel = true
        window.becomesKeyOnlyIfNeeded = false
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.hidesOnDeactivate = false
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.standardWindowButton(.closeButton)?.target = self
        window.standardWindowButton(.closeButton)?.action = #selector(dismiss)
        window.setAccessibilityIdentifier("prototype.drawer")
        let surface = NSVisualEffectView()
        surface.material = .sidebar
        surface.blendingMode = .behindWindow
        surface.state = .active
        window.contentView = surface
        let body = NSStackView()
        body.orientation = .vertical
        body.alignment = .leading
        body.spacing = 12
        body.translatesAutoresizingMaskIntoConstraints = false
        surface.addSubview(body)
        NSLayoutConstraint.activate([
            body.topAnchor.constraint(equalTo: surface.topAnchor, constant: 34),
            body.bottomAnchor.constraint(equalTo: surface.bottomAnchor, constant: -14),
            body.leadingAnchor.constraint(equalTo: surface.leadingAnchor, constant: 18),
            body.trailingAnchor.constraint(equalTo: surface.trailingAnchor, constant: -18)
        ])
        let brand = label("FileDraw", size: 13, weight: .semibold, secondary: true)
        let themeLabel = label("主题", size: 12, weight: .regular, secondary: true)
        themePicker.controlSize = .small
        themePicker.toolTip = "切换 FileMint 主题色  ⌥⌘T"
        themePicker.setAccessibilityLabel("FileMint 主题色")
        themePicker.setAccessibilityIdentifier("drawer.theme")
        themePicker.target = self
        themePicker.action = #selector(changeTheme)
        for theme in PrototypeTheme.allCases {
            themePicker.addItem(withTitle: theme.title)
            themePicker.lastItem?.image = theme.swatchImage
        }
        themePicker.selectItem(withTitle: prototypeTheme.title)
        let top = NSStackView(views: [brand, NSView(), themeLabel, themePicker])
        top.spacing = 5
        body.addArrangedSubview(top)
        top.widthAnchor.constraint(equalTo: body.widthAnchor).isActive = true
        let heading = NSStackView()
        heading.spacing = 8
        backButton.image = NSImage(systemSymbolName: "chevron.backward", accessibilityDescription: "返回上一级")
        backButton.bezelStyle = .texturedRounded
        backButton.target = self
        backButton.action = #selector(goBack)
        backButton.toolTip = "返回上一级  ←"
        backButton.setAccessibilityIdentifier("drawer.parent")
        heading.addArrangedSubview(backButton)
        folderIcon.image = prototypeTheme.folderImage
        folderIcon.imageScaling = .scaleProportionallyUpOrDown
        folderIcon.widthAnchor.constraint(equalToConstant: 29).isActive = true
        folderIcon.heightAnchor.constraint(equalToConstant: 25).isActive = true
        folderIcon.setAccessibilityIdentifier("drawer.folderIcon")
        heading.addArrangedSubview(folderIcon)
        locationLabel.font = .systemFont(ofSize: 25, weight: .semibold)
        locationLabel.lineBreakMode = .byTruncatingMiddle
        locationLabel.setAccessibilityIdentifier("drawer.location")
        heading.addArrangedSubview(locationLabel)
        heading.addArrangedSubview(NSView())
        countLabel.font = .systemFont(ofSize: 12)
        countLabel.textColor = .secondaryLabelColor
        heading.addArrangedSubview(countLabel)
        clearSelectionButton.image = NSImage(systemSymbolName: "xmark.circle", accessibilityDescription: "取消选择")
        clearSelectionButton.isBordered = false
        clearSelectionButton.target = self
        clearSelectionButton.action = #selector(clearSelection)
        clearSelectionButton.toolTip = "取消选择  ⌥⌘A"
        clearSelectionButton.setAccessibilityIdentifier("drawer.clearSelection")
        heading.addArrangedSubview(clearSelectionButton)
        body.addArrangedSubview(heading)
        let controls = NSStackView()
        controls.spacing = 8
        filter.placeholderString = "筛选当前目录  ⌘F"
        filter.setAccessibilityIdentifier("drawer.filter")
        filter.setAccessibilityLabel("筛选当前目录")
        filter.delegate = self
        filter.sendsSearchStringImmediately = true
        controls.addArrangedSubview(filter)
        sortButton.addItems(withTitles: ["修改时间 ↓", "修改时间降序", "修改时间升序", "文件夹置顶"])
        sortButton.item(at: 1)?.state = .on
        sortButton.target = self
        sortButton.action = #selector(changeSorting)
        sortButton.setAccessibilityLabel("排序")
        sortButton.setAccessibilityIdentifier("drawer.sort")
        controls.addArrangedSubview(sortButton)
        body.addArrangedSubview(controls)

        files.headerView = nil
        let column = NSTableColumn(identifier: .init("name"))
        column.resizingMask = .autoresizingMask
        files.addTableColumn(column)
        files.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        files.style = .sourceList
        files.rowHeight = 37
        files.intercellSpacing = .init(width: 0, height: 3)
        files.backgroundColor = .clear
        files.allowsMultipleSelection = true
        files.allowsEmptySelection = true
        files.dataSource = self
        files.delegate = self
        files.target = self
        files.doubleAction = #selector(doubleClickFile)
        files.setAccessibilityIdentifier("drawer.files")
        files.setAccessibilityLabel("下载文件列表")
        let scroll = NSScrollView()
        scroll.documentView = files
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        body.addArrangedSubview(scroll)
        let footer = NSStackView()
        footer.spacing = 4
        status.font = .systemFont(ofSize: 11)
        status.textColor = .secondaryLabelColor
        status.lineBreakMode = .byTruncatingTail
        status.setAccessibilityIdentifier("drawer.status")
        footer.addArrangedSubview(status)
        footer.addArrangedSubview(NSView())
        actionButton.bezelStyle = .rounded
        actionButton.target = self
        actionButton.action = #selector(toggleActions)
        actionButton.setAccessibilityIdentifier("drawer.actions")
        footer.addArrangedSubview(actionButton)
        body.addArrangedSubview(footer)
        for view in [heading, controls, scroll, footer] {
            view.widthAnchor.constraint(equalTo: body.widthAnchor).isActive = true
        }
    }

    private func buildActions() {
        guard let surface = window.contentView else { return }
        actionCard.material = .popover
        actionCard.blendingMode = .withinWindow
        actionCard.state = .active
        actionCard.wantsLayer = true
        actionCard.layer?.cornerRadius = 12
        actionCard.layer?.borderWidth = 1
        actionCard.layer?.borderColor = NSColor.separatorColor.cgColor
        actionCard.translatesAutoresizingMaskIntoConstraints = false
        actionCard.setAccessibilityIdentifier("drawer.actionPalette")
        surface.addSubview(actionCard)
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.spacing = 9
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false
        actionCard.addSubview(stack)
        actionScope.font = .systemFont(ofSize: 11, weight: .medium)
        actionScope.textColor = .secondaryLabelColor
        actionScope.setAccessibilityIdentifier("drawer.actionScope")
        actionTitle.font = .systemFont(ofSize: 16, weight: .semibold)
        actionTitle.lineBreakMode = .byTruncatingMiddle
        actionTitle.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        actionTitle.setAccessibilityIdentifier("drawer.actionTarget")
        let identity = NSStackView(views: [actionScope, actionTitle])
        identity.orientation = .vertical
        identity.alignment = .leading
        identity.spacing = 2
        actionIcon.imageScaling = .scaleProportionallyUpOrDown
        actionIcon.setAccessibilityElement(false)
        let header = NSStackView(views: [actionIcon, identity])
        header.distribution = .fill
        header.spacing = 9
        header.alignment = .centerY
        actionIcon.widthAnchor.constraint(equalToConstant: 29).isActive = true
        actionIcon.heightAnchor.constraint(equalToConstant: 29).isActive = true
        actionField.placeholderString = "搜索操作"
        actionField.delegate = self
        actionField.setAccessibilityLabel("搜索操作")
        actionField.setAccessibilityIdentifier("drawer.actionQuery")
        actionRows.orientation = .vertical
        actionRows.spacing = 2
        actionRows.alignment = .leading
        folderForm.orientation = .vertical
        folderForm.alignment = .leading
        folderForm.spacing = 7
        folderForm.addArrangedSubview(label("新建文件夹", size: 13, weight: .semibold))
        folderName.usesSingleLineMode = true
        folderName.setAccessibilityLabel("文件夹名称")
        folderName.setAccessibilityIdentifier("drawer.newFolderName")
        folderError.font = .systemFont(ofSize: 11)
        folderError.textColor = .systemRed
        folderError.setAccessibilityIdentifier("drawer.newFolderError")
        let back = NSButton(title: "返回", target: self, action: #selector(backToActions))
        let create = NSButton(title: "创建", target: self, action: #selector(createFolder))
        back.setAccessibilityIdentifier("drawer.newFolderBack")
        create.setAccessibilityIdentifier("drawer.newFolderCreate")
        let buttons = NSStackView(views: [NSView(), back, create])
        for view in [folderName, folderError, buttons] as [NSView] {
            folderForm.addArrangedSubview(view)
            if view !== folderError { view.widthAnchor.constraint(equalTo: folderForm.widthAnchor).isActive = true }
        }
        folderError.preferredMaxLayoutWidth = 260
        commandPage.orientation = .vertical
        commandPage.alignment = .leading
        commandPage.spacing = 8
        for view in [actionField, actionRows] as [NSView] {
            commandPage.addArrangedSubview(view)
            view.widthAnchor.constraint(equalTo: commandPage.widthAnchor).isActive = true
        }
        buildMovePage()
        // Only the displayed page determines the height.
        let page = NSView()
        for view in [commandPage, folderForm, movePage] {
            view.translatesAutoresizingMaskIntoConstraints = false
            page.addSubview(view)
            NSLayoutConstraint.activate([
                view.topAnchor.constraint(equalTo: page.topAnchor),
                view.leadingAnchor.constraint(equalTo: page.leadingAnchor),
                view.trailingAnchor.constraint(equalTo: page.trailingAnchor)
            ])
        }
        commandsBottom = commandPage.bottomAnchor.constraint(equalTo: page.bottomAnchor)
        folderBottom = folderForm.bottomAnchor.constraint(equalTo: page.bottomAnchor)
        moveBottom = movePage.bottomAnchor.constraint(equalTo: page.bottomAnchor)
        showActionPage(commandPage)
        actionGuide.font = .systemFont(ofSize: 11)
        actionGuide.textColor = .secondaryLabelColor
        let separator = NSBox()
        separator.boxType = .separator
        for view in [header, page, separator, actionGuide] as [NSView] {
            stack.addArrangedSubview(view)
            view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            actionCard.trailingAnchor.constraint(equalTo: surface.trailingAnchor, constant: -16),
            actionCard.bottomAnchor.constraint(equalTo: surface.bottomAnchor, constant: -52),
            actionCard.leadingAnchor.constraint(greaterThanOrEqualTo: surface.leadingAnchor, constant: 12),
            stack.topAnchor.constraint(equalTo: actionCard.topAnchor, constant: 14),
            stack.bottomAnchor.constraint(equalTo: actionCard.bottomAnchor, constant: -14),
            stack.leadingAnchor.constraint(equalTo: actionCard.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: actionCard.trailingAnchor, constant: -14)
        ])
        let width = actionCard.widthAnchor.constraint(equalToConstant: 298)
        width.priority = .defaultHigh
        width.isActive = true
        actionCard.isHidden = true
    }

    private func buildMovePage() {
        movePage.orientation = .vertical
        movePage.alignment = .leading
        movePage.spacing = 8
        moveItems.font = .systemFont(ofSize: 12)
        moveItems.textColor = .secondaryLabelColor
        moveItems.lineBreakMode = .byTruncatingMiddle
        moveItems.setAccessibilityIdentifier("drawer.moveItems")
        movePage.addArrangedSubview(moveItems)
        moveItems.widthAnchor.constraint(equalTo: movePage.widthAnchor).isActive = true
        movePage.addArrangedSubview(label("目标文件夹", size: 12, weight: .semibold))
        moveTable.headerView = nil
        moveTable.addTableColumn(NSTableColumn(identifier: .init("destination")))
        moveTable.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        moveTable.style = .plain
        moveTable.rowHeight = 32
        moveTable.intercellSpacing = .init(width: 0, height: 0)
        moveTable.backgroundColor = .clear
        moveTable.allowsEmptySelection = false
        moveTable.delegate = self
        moveTable.dataSource = self
        moveTable.setAccessibilityLabel("目标文件夹")
        moveTable.setAccessibilityIdentifier("drawer.moveDestinations")
        let scroll = NSScrollView()
        scroll.documentView = moveTable
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        movePage.addArrangedSubview(scroll)
        scroll.widthAnchor.constraint(equalTo: movePage.widthAnchor).isActive = true
        moveListHeight = scroll.heightAnchor.constraint(equalToConstant: 32)
        moveListHeight.isActive = true
        moveError.font = .systemFont(ofSize: 11)
        moveError.preferredMaxLayoutWidth = 260
        moveError.textColor = .systemRed
        moveError.setAccessibilityIdentifier("drawer.moveError")
        movePage.addArrangedSubview(moveError)
        let cancel = NSButton(title: "取消", target: self, action: #selector(cancelMove))
        cancel.setAccessibilityIdentifier("drawer.moveCancel")
        moveConfirm.title = "移动"
        moveConfirm.bezelStyle = .rounded
        moveConfirm.target = self
        moveConfirm.action = #selector(confirmMove)
        moveConfirm.setAccessibilityIdentifier("drawer.moveConfirm")
        let buttons = NSStackView(views: [NSView(), cancel, moveConfirm])
        movePage.addArrangedSubview(buttons)
        buttons.widthAnchor.constraint(equalTo: movePage.widthAnchor).isActive = true
    }

    func show(reset: Bool, on screen: NSScreen) {
        if reset { resetLocation() }
        let area = screen.visibleFrame.insetBy(dx: 8, dy: 8)
        let width = min(460, area.width)
        let height = min(600, area.height)
        window.setFrame(NSRect(x: area.maxX - width, y: area.midY - height / 2, width: width, height: height),
                        display: true)
        window.makeKeyAndOrderFront(nil)
        focusList()
    }

    func hide() {
        statusReset?.cancel()
        finishEditingName()
        previewOpen = false
        preview.hide()
        actionOpen = false
        actionCard.isHidden = true
        window.orderOut(nil)
    }

    @objc private func dismiss() {
        hide()
        onDismiss?()
    }

    private func resetLocation() {
        do {
            try browser.goToDownloads()
            displayDirectory()
        } catch { reportError(error) }
    }

    private func enterSelected() {
        guard let item = selected, item.isFolder else { return }
        do {
            try browser.enter(item)
            displayDirectory()
        } catch { reportError(error) }
    }

    @objc private func doubleClickFile() {
        guard visible.indices.contains(files.clickedRow), files.clickedRow == files.selectedRow else { return }
        if selected?.isFolder == true { enterSelected() } else { beginPreview() }
    }

    @objc private func goBack() {
        guard !browser.isAtRoot else { return }
        do {
            let departed = try browser.goBack()
            displayDirectory(selecting: departed)
        } catch { reportError(error) }
    }

    private func displayDirectory(selecting url: URL? = nil) {
        finishEditingName()
        actionOpen = false
        actionCard.isHidden = true
        previewOpen = false
        preview.hide()
        filter.stringValue = ""
        refreshList(selecting: url)
        if selected == nil, !visible.isEmpty { files.scrollRowToVisible(0) }
        focusList()
    }

    private func reportError(_ error: Error) {
        showStatus(error.localizedDescription)
    }

    @objc private func changeSorting() {
        switch sortButton.indexOfSelectedItem {
        case 1: newestFirst = true
        case 2: newestFirst = false
        case 3: foldersFirst.toggle()
        default: return
        }
        sortButton.item(at: 0)?.title = newestFirst ? "修改时间 ↓" : "修改时间 ↑"
        sortButton.item(at: 1)?.state = newestFirst ? .on : .off
        sortButton.item(at: 2)?.state = newestFirst ? .off : .on
        sortButton.item(at: 3)?.state = foldersFirst ? .on : .off
        refreshList(selecting: Set(selectedEntries.map(\.url)))
        focusList()
    }

    private func focusList() { window.makeFirstResponder(files) }

    @objc private func changeTheme() {
        guard let title = themePicker.selectedItem?.title,
              let theme = PrototypeTheme.allCases.first(where: { $0.title == title }) else { return }
        prototypeTheme = theme
        folderIcon.image = theme.folderImage
        for (row, item) in visible.enumerated() {
            if item.isFolder, let cell = files.view(atColumn: 0, row: row, makeIfNecessary: false) as? NSTableCellView {
                cell.imageView?.image = theme.folderImage
            }
            if let view = files.rowView(atRow: row, makeIfNecessary: false) as? PrototypeFileRow {
                view.theme = theme
            }
        }
        refreshActionAppearance()
        if window.firstResponder === themePicker { focusList() }
    }

    @objc private func clearSelection() {
        files.deselectAll(nil)
        focusList()
    }

    private func refreshList(selecting url: URL?) {
        refreshList(selecting: Set(url.map { [$0] } ?? []))
    }

    private func refreshList(selecting urls: Set<URL> = []) {
        let terms = filter.stringValue.split(whereSeparator: \.isWhitespace)
        let matched = browser.items.filter { item in
            terms.allSatisfy { item.url.lastPathComponent.localizedStandardContains($0) }
        }
        updatingList = true
        visible = matched.sorted { lhs, rhs in
            if foldersFirst, lhs.isFolder != rhs.isFolder { return lhs.isFolder }
            if lhs.modified != rhs.modified {
                return newestFirst ? lhs.modified > rhs.modified : lhs.modified < rhs.modified
            }
            return lhs.url.lastPathComponent.localizedStandardCompare(rhs.url.lastPathComponent) == .orderedAscending
        }
        files.deselectAll(nil)
        files.reloadData()
        let rows = IndexSet(visible.indices.filter { urls.contains(visible[$0].url) })
        if let first = rows.first {
            files.selectRowIndexes(rows, byExtendingSelection: false)
            files.scrollRowToVisible(first)
        }
        updatingList = false
        if previewOpen { displaySelected() }
        countLabel.stringValue = "\(visible.count) 项"
        locationLabel.stringValue = browser.locationTitle
        window.title = "FileDraw · \(browser.locationTitle)"
        files.setAccessibilityLabel("\(browser.locationTitle)文件列表")
        backButton.isHidden = browser.isAtRoot
        refreshStatus()
    }

    private func refreshStatus() {
        statusReset?.cancel()
        status.toolTip = nil
        let count = files.numberOfSelectedRows
        clearSelectionButton.isHidden = count == 0
        countLabel.stringValue = count == 0 ? "\(visible.count) 项" : "已选 \(count) 项"
        if renaming != nil { status.stringValue = "↩ 保存名称   ·   Esc 取消" }
        else if browser.items.isEmpty { status.stringValue = "文件夹为空" }
        else if visible.isEmpty { status.stringValue = "没有匹配的项目" }
        else if previewOpen { status.stringValue = "↑↓ 换文件   Tab 进入内容   Esc 收起预览" }
        else if count > 1 {
            status.stringValue = selectedEntries.contains(where: \.isFolder) ? "⌘K 复制 \(count) 个路径" : "⌘K 复制路径或移动所选项"
        }
        else if selected?.isFolder == true { status.stringValue = "→ 进入文件夹   ·   ↩ 重命名" }
        else if selected != nil { status.stringValue = "空格 预览   ·   ↩ 改名   ·   ⇧↓ 多选" }
        else { status.stringValue = "↓ 选择第一项   ·   ⌘F 筛选" }
    }

    private func showStatus(_ message: String) {
        statusReset?.cancel()
        status.stringValue = message
        status.toolTip = message
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        tableView === moveTable ? destinations.count : visible.count
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        let view = PrototypeFileRow()
        view.theme = prototypeTheme
        return view
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let choosingDestination = tableView === moveTable
        let entries = choosingDestination ? destinations : visible
        guard entries.indices.contains(row) else { return nil }
        let item = entries[row]
        let cell = NSTableCellView()
        let icon = NSImageView()
        icon.image = item.isFolder ? prototypeTheme.folderImage : NSImage(systemSymbolName: "doc.richtext", accessibilityDescription: nil)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.contentTintColor = item.isFolder ? nil : .secondaryLabelColor
        icon.setAccessibilityIdentifier("drawer.entryIcon")
        let name = label(item.url.lastPathComponent, size: 14, weight: .medium)
        let date = label(item.time, size: 12, weight: .regular, secondary: true)
        date.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        if choosingDestination { date.stringValue = "" }
        cell.textField = name
        cell.imageView = icon
        for view in [icon, name, date] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(view)
            view.centerYAnchor.constraint(equalTo: cell.centerYAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
            icon.widthAnchor.constraint(equalToConstant: 23),
            icon.heightAnchor.constraint(equalToConstant: 21),
            name.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 9),
            name.trailingAnchor.constraint(lessThanOrEqualTo: date.leadingAnchor, constant: -8),
            date.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -6)
        ])
        cell.setAccessibilityLabel("\(item.url.lastPathComponent)，\(item.time)")
        let prefix = choosingDestination ? "drawer.destination." : "drawer.file."
        cell.setAccessibilityIdentifier(prefix + item.url.lastPathComponent)
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        if notification.object as? NSTableView === moveTable {
            if isChoosingMoveDestination { reflectMoveTarget() }
            return
        }
        guard !updatingList else { return }
        if let item = renaming, item.url != selected?.url { finishEditingName() }
        if actionOpen { closeActions() }
        if previewOpen { displaySelected() }
        refreshStatus()
    }

    private func select(_ index: Int) {
        guard visible.indices.contains(index) else { return }
        files.selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
        files.scrollRowToVisible(index)
    }

    private func step(_ offset: Int) {
        guard !visible.isEmpty else { return }
        let rows = files.selectedRowIndexes
        let start = offset > 0 ? (rows.last ?? -1) : (rows.first ?? 0)
        select((start + offset + visible.count) % visible.count)
    }

    private func beginRename() {
        guard let item = selected else { return }
        if previewOpen { endPreview() }
        files.scrollRowToVisible(files.selectedRow)
        guard let cell = files.view(atColumn: 0, row: files.selectedRow, makeIfNecessary: true) as? NSTableCellView,
              let label = cell.textField else { return }
        let field = NSTextField(string: item.url.lastPathComponent)
        field.font = label.font
        field.usesSingleLineMode = true
        field.setAccessibilityLabel("新名称")
        field.setAccessibilityIdentifier("drawer.rename")
        field.translatesAutoresizingMaskIntoConstraints = false
        originalLabel = label
        label.isHidden = true
        cell.addSubview(field)
        NSLayoutConstraint.activate([
            field.leadingAnchor.constraint(equalTo: label.leadingAnchor, constant: -3),
            field.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -3),
            field.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
        ])
        renameField = field
        renaming = item
        guard window.makeFirstResponder(field), let editor = field.currentEditor() as? NSTextView else {
            finishEditingName()
            focusList()
            return
        }
        let filename = item.url.lastPathComponent as NSString
        let stem = item.isFolder || filename.pathExtension.isEmpty ? filename : filename.deletingPathExtension as NSString
        editor.setSelectedRange(NSRange(location: 0, length: stem.length))
        refreshStatus()
    }

    private func finishEditingName() {
        guard let field = renameField else { return }
        renaming = nil
        renameField = nil
        field.removeFromSuperview()
        originalLabel?.isHidden = false
        originalLabel = nil
    }

    private func commitRename() {
        guard let item = renaming, let field = renameField else { return }
        let name = field.currentEditor()?.string ?? field.stringValue
        do {
            let updated = try browser.rename(item, to: name)
            finishEditingName()
            refreshList(selecting: updated.url)
            focusList()
            let result = selected == nil ? "已改名，新名称与当前筛选不匹配" : "已重命名"
            showStatus(result)
        } catch SampleBrowserError.changed {
            finishEditingName()
            refreshList()
            focusList()
            showStatus("原项目已变更，已取消重命名并清除选区")
        } catch {
            reportError(error)
        }
    }

    private func beginPreview() {
        guard selected != nil else { return }
        previewOpen = true
        displaySelected()
        focusList()
        refreshStatus()
    }

    private func displaySelected() {
        guard let item = selected else { endPreview(); return }
        preview.show(item: item, index: files.selectedRow, count: visible.count, relativeTo: window)
    }

    private func endPreview() {
        previewOpen = false
        preview.hide()
        if window.isVisible { window.makeKeyAndOrderFront(nil); focusList() }
        refreshStatus()
    }

    private enum Action: Int {
        case copyPath, preview, filter, rename, enter, copyDirectoryPath, parent, newFolder, moveTo

        func title(for items: [SampleItem]) -> String {
            switch self {
            case .copyPath:
                if items.count > 1 { "复制 \(items.count) 个路径" }
                else { items.first?.isFolder == true ? "复制文件夹路径" : "复制文件路径" }
            case .preview: "预览文件"
            case .filter: "筛选当前目录"
            case .rename: "重命名"
            case .enter: "进入文件夹"
            case .copyDirectoryPath: "复制当前目录路径"
            case .parent: "返回上一级"
            case .newFolder: "新建文件夹…"
            case .moveTo: "移动到…"
            }
        }

        func aliases(for items: [SampleItem]) -> String {
            switch self {
            case .copyPath:
                if items.count > 1 {
                    "复制路径 拷贝路径 批量复制 多个路径 copy selected paths"
                } else if items.first?.isFolder == true {
                    "复制路径 拷贝路径 拷贝文件夹路径 拷贝目录路径 复制目录路径 copy selected folder directory path"
                } else {
                    "复制路径 拷贝路径 拷贝文件路径 copy selected file path"
                }
            case .copyDirectoryPath: "复制路径 拷贝路径 拷贝目录路径 复制目录路径 copy current directory folder path"
            case .preview: "预览 查看 preview"
            case .filter: "查找 搜索 filter find search folder"
            case .rename: "改名 rename"
            case .enter: "进入 打开目录 open enter folder"
            case .parent: "上层 返回 父目录 parent back up"
            case .newFolder: "新建 创建文件夹 新建目录 创建目录 new folder create directory mkdir"
            case .moveTo: "移动 移至 归档 move archive"
            }
        }

        var symbol: String {
            switch self {
            case .copyPath, .copyDirectoryPath: "link"
            case .preview: "eye"
            case .filter: "magnifyingglass"
            case .rename: "pencil"
            case .enter: "arrow.right"
            case .parent: "arrow.turn.up.left"
            case .newFolder: "folder.badge.plus"
            case .moveTo: "folder.badge.arrow.forward"
            }
        }

        var shortcut: String {
            switch self {
            case .copyPath, .copyDirectoryPath: "⌥⌘C"
            case .filter: "⌘F"
            default: ""
            }
        }
    }

    private var matchingActions: [Action] {
        let items = selectedEntries
        let actions: [Action]
        if items.count > 1 {
            actions = items.allSatisfy { !$0.isFolder } ? [.copyPath, .moveTo] : [.copyPath]
        } else if let selected = items.first {
            actions = selected.isFolder ? [.enter, .copyPath, .rename] : [.copyPath, .rename, .preview]
        } else {
            actions = browser.isAtRoot ? [.newFolder, .copyDirectoryPath, .filter] : [.newFolder, .copyDirectoryPath, .filter, .parent]
        }
        let terms = actionField.stringValue.split(whereSeparator: \.isWhitespace)
        return actions.filter { action in
            let text = action.title(for: items) + " " + action.aliases(for: items)
            return terms.allSatisfy { text.localizedStandardContains($0) }
        }
    }

    @objc private func toggleActions() {
        guard renaming == nil else { return }
        if actionOpen { closeActions(); return }
        if previewOpen { endPreview() }
        actionOpen = true
        let items = selectedEntries
        if items.count > 1 {
            actionScope.stringValue = "多项选择"
            actionTitle.stringValue = "已选 \(items.count) 项"
        } else if let selected = items.first {
            actionScope.stringValue = selected.isFolder ? "已选文件夹" : "已选文件"
            actionTitle.stringValue = selected.url.lastPathComponent
        } else {
            actionScope.stringValue = "当前目录"
            actionTitle.stringValue = browser.locationTitle
        }
        actionTitle.toolTip = actionTitle.stringValue
        showActionPage(commandPage)
        actionField.stringValue = ""
        actionIndex = 0
        refreshActionAppearance()
        actionCard.isHidden = false
        window.makeFirstResponder(actionField)
    }

    private func closeActions() {
        actionOpen = false
        actionCard.isHidden = true
        moveSelection.removeAll()
        destinations.removeAll()
        focusList()
    }

    private func showActionPage(_ activePage: NSStackView) {
        let pages = [(commandPage, commandsBottom!), (folderForm, folderBottom!), (movePage, moveBottom!)]
        for (page, bottom) in pages {
            bottom.isActive = false
            page.isHidden = page !== activePage
        }
        for (page, bottom) in pages where page === activePage { bottom.isActive = true }
    }

    private func editFolderName() {
        folderName.stringValue = "未命名文件夹"
        folderError.stringValue = ""
        folderError.isHidden = true
        showActionPage(folderForm)
        actionGuide.stringValue = "↩ 创建　　Esc 返回操作"
        window.makeFirstResponder(folderName)
        folderName.selectText(nil)
    }

    @objc private func backToActions() {
        showActionPage(commandPage)
        updateActions()
        window.makeFirstResponder(actionField)
        if let editor = actionField.currentEditor() as? NSTextView {
            editor.setSelectedRange(NSRange(location: (editor.string as NSString).length, length: 0))
        }
    }

    @objc private func createFolder() {
        guard isCreatingFolder else { return }
        let name = folderName.currentEditor()?.string ?? folderName.stringValue
        do {
            let item = try browser.createFolder(named: name)
            closeActions()
            refreshList(selecting: item.url)
            focusList()
            showStatus(selected == nil ? "已创建文件夹，名称与当前筛选不匹配" : "已创建文件夹")
        } catch {
            folderError.stringValue = error.localizedDescription
            folderError.isHidden = false
            window.makeFirstResponder(folderName)
        }
    }

    private func chooseMoveDestination(for items: [SampleItem]) {
        moveSelection = items
        destinations = browser.moveDestinations(for: items)
        let names = items.map { $0.url.lastPathComponent }.joined(separator: "、")
        moveItems.stringValue = names
        moveItems.toolTip = names
        moveTable.reloadData()
        if !destinations.isEmpty {
            moveTable.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
            moveTable.scrollRowToVisible(0)
        }
        moveListHeight.constant = CGFloat(max(1, min(destinations.count, 4))) * moveTable.rowHeight
        showActionPage(movePage)
        actionScope.stringValue = "移动 \(items.count) 项"
        reflectMoveTarget()
        window.makeFirstResponder(moveTable)
    }

    private func reflectMoveTarget() {
        let valid = destinations.indices.contains(moveTable.selectedRow)
        let name = valid ? destinations[moveTable.selectedRow].url.lastPathComponent : "选择目标"
        actionTitle.stringValue = "\(browser.locationTitle) → \(name)"
        actionTitle.toolTip = actionTitle.stringValue
        moveConfirm.isEnabled = valid
        moveError.stringValue = valid ? "" : "当前目录没有可用的目标文件夹"
        moveError.isHidden = valid
        actionGuide.stringValue = valid ? "↑↓ 选目录　　↩ 移动　　Esc 取消" : "Esc 取消并返回文件列表"
    }

    @objc private func cancelMove() { closeActions() }

    @objc private func confirmMove() {
        guard isChoosingMoveDestination, destinations.indices.contains(moveTable.selectedRow) else { return }
        let target = destinations[moveTable.selectedRow]
        let originals = moveSelection
        do {
            let moved = try browser.move(originals, into: target)
            closeActions()
            refreshList()
            showStatus("已将 \(moved.count) 项移到「\(target.url.lastPathComponent)」")
        } catch let error as SampleMoveError {
            if case .partial = error {
                let remaining = originals.filter { item in
                    browser.items.contains { item.isSameItem(as: $0) } && (try? item.validate()) != nil
                }
                closeActions()
                refreshList(selecting: Set(remaining.map(\.url)))
                reportError(error)
            } else {
                showMoveError(error)
            }
        } catch {
            showMoveError(error)
        }
    }

    private func showMoveError(_ error: Error) {
        moveError.stringValue = error.localizedDescription
        moveError.isHidden = false
        window.makeFirstResponder(moveTable)
    }

    func refreshActionAppearance() {
        guard actionOpen else { return }
        let items = selectedEntries
        if items.count <= 1, items.first?.isFolder != false {
            actionIcon.symbolConfiguration = nil
            actionIcon.image = prototypeTheme.folderImage
            actionIcon.contentTintColor = nil
        } else {
            actionIcon.image = NSImage(systemSymbolName: items.count > 1 ? "square.stack" : "doc.text", accessibilityDescription: nil)
            actionIcon.symbolConfiguration = .init(pointSize: 21, weight: .regular)
            actionIcon.contentTintColor = prototypeTheme.strong
        }
        if !isCreatingFolder && !isChoosingMoveDestination { updateActions() }
    }

    private func updateActions() {
        for view in actionRows.arrangedSubviews { view.removeFromSuperview() }
        let matches = matchingActions
        actionGuide.stringValue = matches.isEmpty ? "Esc 返回文件列表" : "↑↓ 选择　　↩ 执行　　Esc 返回"
        if matches.isEmpty {
            let empty = label("没有匹配的操作", size: 13, weight: .regular, secondary: true)
            empty.setAccessibilityIdentifier("drawer.actionEmpty")
            empty.heightAnchor.constraint(equalToConstant: 32).isActive = true
            actionRows.addArrangedSubview(empty)
        }
        for (index, action) in matches.enumerated() {
            let title = action.title(for: selectedEntries)
            let button = ActionRowButton(title: title, symbol: action.symbol, shortcut: action.shortcut,
                                         highlighted: index == actionIndex, theme: prototypeTheme)
            button.target = self
            button.action = #selector(actionClicked(_:))
            button.tag = index
            button.setAccessibilityIdentifier("drawer.action.\(action.rawValue)")
            actionRows.addArrangedSubview(button)
            button.widthAnchor.constraint(equalTo: actionRows.widthAnchor).isActive = true
        }
    }

    @objc private func actionClicked(_ sender: NSButton) {
        actionIndex = sender.tag
        runAction()
    }

    private func runAction() {
        let matches = matchingActions
        guard matches.indices.contains(actionIndex) else { return }
        perform(matches[actionIndex])
    }

    private func perform(_ action: Action) {
        let items = selectedEntries
        if actionOpen && action != .newFolder && action != .moveTo { closeActions() }
        switch action {
        case .copyPath, .copyDirectoryPath:
            let text: String
            let success: String
            do {
                if action == .copyDirectoryPath {
                    guard items.isEmpty else { return }
                    text = try browser.currentDirectoryURL().path
                    success = "已复制当前目录路径"
                } else {
                    guard !items.isEmpty else { return }
                    text = try browser.pathsForCopying(items)
                    success = items.count > 1 ? "已复制 \(items.count) 个路径" : "已复制路径"
                }
            } catch {
                refreshList()
                reportError(error)
                return
            }
            let board = NSPasteboard.general
            board.clearContents()
            showStatus(board.setString(text, forType: .string) ? success : "复制失败")
            let reset = DispatchWorkItem { [weak self] in self?.refreshStatus() }
            statusReset = reset
            DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: reset)
        case .preview: beginPreview()
        case .filter: window.makeFirstResponder(filter); filter.selectText(nil)
        case .rename: beginRename()
        case .enter: enterSelected()
        case .parent: goBack()
        case .newFolder: editFolderName()
        case .moveTo: chooseMoveDestination(for: items)
        }
    }

    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField,
              (field.currentEditor() as? NSTextView)?.hasMarkedText() != true else { return }
        if field === filter { refreshList() }
        if field === actionField { actionIndex = 0; updateActions() }
    }

    private func handle(_ event: NSEvent) -> Bool {
        guard let origin = event.window, window.isVisible,
              origin === window || preview.windows.contains(where: { $0 === origin }) else { return false }
        if (origin.firstResponder as? NSTextView)?.hasMarkedText() == true { return false }
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        let key = event.charactersIgnoringModifiers?.lowercased()
        if renaming != nil {
            guard modifiers.isEmpty else { return false }
            switch event.keyCode {
            case 36, 76: commitRename()
            case 53: finishEditingName(); focusList(); refreshStatus()
            case 48: finishEditingName(); focusList(); refreshStatus()
            default: return false
            }
            return true
        }
        let editingFilter = filter.currentEditor() != nil && window.firstResponder === filter.currentEditor()
        if isChoosingMoveDestination {
            if modifiers == .command, key == "k" { cancelMove(); return true }
            guard modifiers.isEmpty else { return false }
            switch event.keyCode {
            case 53: cancelMove()
            case 36, 76: if !event.isARepeat { confirmMove() }
            case 125, 126:
                if !destinations.isEmpty {
                    let delta = event.keyCode == 125 ? 1 : -1
                    let row = (max(0, moveTable.selectedRow) + delta + destinations.count) % destinations.count
                    moveTable.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
                    moveTable.scrollRowToVisible(row)
                }
            default: return false
            }
            return true
        }
        if isCreatingFolder {
            if modifiers == .command && key == "k" {
                backToActions()
                return true
            }
            guard modifiers.isEmpty else { return false }
            switch event.keyCode {
            case 53: backToActions()
            case 36, 76: createFolder()
            default: return false
            }
            return true
        }
        if modifiers == [.option, .command], origin === window, !actionOpen, window.firstResponder === files {
            if key == "a" { clearSelection(); return true }
            if key == "t" { themePicker.performClick(nil); return true }
        }
        if modifiers == [.option, .command], key == "c", origin === window,
           (actionOpen || window.firstResponder === files) {
            let copy: Action = selectedEntries.isEmpty ? .copyDirectoryPath : .copyPath
            if actionOpen && !matchingActions.contains(copy) { return false }
            perform(copy)
            return true
        }
        if modifiers == .command {
            if key == "k" { toggleActions(); return true }
            if key == "f", actionOpen, matchingActions.contains(.filter) {
                perform(.filter)
                return true
            }
            guard !actionOpen, origin === window else { return false }
            if key == "1" { resetLocation(); return true }
            if key == "f" {
                if previewOpen { endPreview() }
                window.makeFirstResponder(filter)
                filter.selectText(nil)
                return true
            }
            return false
        }
        guard modifiers.isEmpty else { return false }
        if actionOpen {
            let matches = matchingActions
            switch event.keyCode {
            case 53: closeActions()
            case 36, 76: runAction()
            case 125, 126:
                if !matches.isEmpty {
                    actionIndex = (actionIndex + (event.keyCode == 125 ? 1 : -1) + matches.count) % matches.count
                    updateActions()
                }
            default: return false
            }
            return true
        }
        if event.keyCode == 53 {
            if previewOpen { endPreview() }
            else if editingFilter { focusList() }
            else { dismiss() }
            return true
        }
        if origin !== window { return false }
        if editingFilter {
            if [36, 76].contains(event.keyCode) {
                if !visible.isEmpty { select(0); focusList() }
                return true
            }
            return false
        }
        guard window.firstResponder === files else { return false }
        switch event.keyCode {
        case 123: goBack()
        case 124: enterSelected()
        case 36, 76: beginRename()
        case 125: step(1)
        case 126: step(-1)
        case 49:
            if previewOpen { endPreview() } else { beginPreview() }
        case 48 where previewOpen: preview.focusContent()
        default: return false
        }
        return true
    }
}

/// Keeps native button activation and accessibility while drawing a compact command row.
@MainActor
private final class ActionRowButton: NSButton {
    private let icon: NSImage?
    private let shortcut: String
    private let active: Bool
    private let theme: PrototypeTheme

    init(title: String, symbol: String, shortcut: String, highlighted: Bool, theme: PrototypeTheme) {
        self.shortcut = shortcut
        self.active = highlighted
        self.theme = theme
        icon = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        super.init(frame: .zero)
        self.title = title
        isBordered = false
        setAccessibilityLabel(title)
        setAccessibilitySelected(highlighted)
        if !shortcut.isEmpty { setAccessibilityHelp(shortcut) }
    }

    required init?(coder: NSCoder) { nil }
    override var intrinsicContentSize: NSSize { .init(width: 140, height: 32) }

    override func draw(_ dirtyRect: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 6, yRadius: 6)
        if active || isHighlighted {
            theme.selection.setFill()
            shape.fill()
            theme.accent.withAlphaComponent(0.42).setStroke()
            shape.lineWidth = 1
            shape.stroke()
        }
        let tint = active ? theme.strong : NSColor.secondaryLabelColor
        let configuration = NSImage.SymbolConfiguration(pointSize: 12, weight: .medium)
            .applying(.init(paletteColors: [tint]))
        icon?.withSymbolConfiguration(configuration)?.draw(in: NSRect(x: 10, y: (bounds.height - 15) / 2, width: 15, height: 15))
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        let text = NSAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: active ? .semibold : .regular),
            .foregroundColor: NSColor.labelColor, .paragraphStyle: paragraph
        ])
        let hint = NSAttributedString(string: shortcut, attributes: [
            .font: NSFont.systemFont(ofSize: 11, weight: .medium),
            .foregroundColor: tint
        ])
        let hintSize = hint.size()
        hint.draw(at: NSPoint(x: bounds.width - 9 - hintSize.width, y: (bounds.height - hintSize.height) / 2))
        let textHeight = ceil(text.size().height)
        text.draw(in: NSRect(x: 33, y: (bounds.height - textHeight) / 2,
                             width: max(0, bounds.width - 53 - hintSize.width), height: textHeight))
    }
}
