import AppKit
import FileMintCore
import SwiftUI

@MainActor
final class FileDrawerBrowserFocus {
    weak var collection: NSCollectionView?
    weak var searchField: NSTextField?
    weak var searchOutline: FileDrawerSearchOutlineView?

    func focusSearch(in model: FileDrawerModel) {
        guard model.presented, model.pathMenu == nil, model.actionPalette == nil, !model.interacting,
              let searchField, let window = searchField.window, window === model.window,
              window.isKeyWindow, window.attachedSheet == nil else { return }
        window.makeFirstResponder(searchField)
    }

    func applySearchFilter(_ filter: FileDrawerSearchQuery.Filter?, in model: FileDrawerModel) {
        guard !model.busy, !model.writing, !model.dragging, model.renamingEntry == nil,
              (model.window?.firstResponder as? NSTextView)?.hasMarkedText() != true else { return }
        focusSearch(in: model)
        guard let editor = searchField?.currentEditor() as? NSTextView,
              editor === model.window?.firstResponder, !editor.hasMarkedText() else { return }
        let chinese = model.settings.preferences.language.resolved() == .chinese
        let query = FileDrawerSearchQuery(editor.string).replacingFilters(with: filter, chinese: chinese)
        // Use the field editor so Undo and the next typed word keep working.
        editor.insertText(filter == nil ? query : query + " ",
                          replacementRange: NSRange(location: 0, length: editor.string.utf16.count))
    }

    func restore(_ model: FileDrawerModel, search: Bool = false) {
        DispatchQueue.main.async { [weak self, weak model] in
            guard let model else { return }
            if search { self?.focusSearch(in: model) }
            else { self?.focusFiles(in: model) }
        }
    }

    func stepFiles(by delta: Int) {
        guard let collection = collection as? DrawerCollection else { return }
        collection.owner?.handleArrow(delta < 0 ? 126 : 125, in: collection)
    }

    func focusFiles(in model: FileDrawerModel) {
        guard model.presented, model.pathMenu == nil, model.actionPalette == nil, !model.interacting,
              !model.writing, !model.dragging, let collection, !collection.isHiddenOrHasHiddenAncestor,
              let window = collection.window, window === model.window, window.isKeyWindow, window.attachedSheet == nil,
              (window.firstResponder as? NSTextView)?.hasMarkedText() != true else { return }
        window.makeFirstResponder(collection)
    }
}

struct FileDrawerSearchField: NSViewRepresentable {
    @Environment(\.isEnabled) private var isEnabled
    @ObservedObject var model: FileDrawerModel
    let focus: FileDrawerBrowserFocus
    let placeholder: String

    func makeCoordinator() -> Coordinator { Coordinator(model: model, focus: focus) }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField(string: model.query)
        field.isBezeled = false
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 13)
        field.textColor = FileMintStyle.inkNS
        field.usesSingleLineMode = true
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setAccessibilityIdentifier("drawer.filter")
        field.delegate = context.coordinator
        focus.searchField = field
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        if (field.currentEditor() as? NSTextView)?.hasMarkedText() != true, field.stringValue != model.query {
            field.stringValue = model.query
        }
        field.isEnabled = isEnabled
        field.placeholderString = placeholder
        field.setAccessibilityLabel(model.text("Search filenames in this folder", "在当前文件夹搜索文件名"))
        field.toolTip = model.text("Combine name words with ext:pdf, kind:file or kind:folder.",
                                   "多个关键词可与扩展名:pdf、类型:文件或类型:文件夹组合使用。")
    }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        private let model: FileDrawerModel
        private let focus: FileDrawerBrowserFocus

        init(model: FileDrawerModel, focus: FileDrawerBrowserFocus) {
            self.model = model
            self.focus = focus
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField,
                  (field.currentEditor() as? NSTextView)?.hasMarkedText() != true else { return }
            model.query = field.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
            guard !textView.hasMarkedText() else { return false }
            switch command {
            case #selector(NSResponder.insertNewline(_:)): model.selectFirstSearchResult()
            case #selector(NSResponder.cancelOperation(_:)): break
            default: return false
            }
            focus.restore(model)
            return true
        }
    }
}

/// Draw over the complete search bar while AppKit continues to own its text editor.
struct FileDrawerSearchOutline: NSViewRepresentable {
    @Environment(\.fileMintPalette) private var palette
    let focus: FileDrawerBrowserFocus

    func makeNSView(context: Context) -> FileDrawerSearchOutlineView {
        let view = FileDrawerSearchOutlineView(focus: focus)
        focus.searchOutline = view
        return view
    }

    func updateNSView(_ view: FileDrawerSearchOutlineView, context: Context) {
        view.accentColor = palette.accentNS
    }
}

final class FileDrawerSearchOutlineView: NSView {
    private let focus: FileDrawerBrowserFocus
    var accentColor = FileMintPalette.mint.accentNS {
        didSet { if oldValue != accentColor { needsDisplay = true } }
    }

    init(focus: FileDrawerBrowserFocus) {
        self.focus = focus
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { nil }

    var isSearchFocused: Bool {
        guard let window, window.isKeyWindow, let field = focus.searchField,
              field.window === window, let editor = field.currentEditor() else { return false }
        return window.firstResponder === editor
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        FileMintStyle.drawFieldOutline(in: bounds, radius: FileMintStyle.searchRadius, accent: isSearchFocused ? accentColor : nil)
    }
}

/// One native collection owns keyboard selection and drag sessions in every layout.
struct FileDrawerBrowser: NSViewRepresentable {
    @Environment(\.fileMintPalette) private var palette
    @ObservedObject var model: FileDrawerModel
    let entries: [FileDrawerEntry]
    let resultsVersion: Int
    let mode: FileDrawerViewMode
    let chinese: Bool
    let focus: FileDrawerBrowserFocus
    let find: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(model: model, palette: palette) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        let collection = DrawerCollection(frame: scroll.contentView.bounds)
        let layout = NSCollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 4
        layout.minimumLineSpacing = 2
        collection.collectionViewLayout = layout
        collection.autoresizingMask = [.width]
        collection.backgroundColors = [.clear]
        collection.isSelectable = true
        collection.allowsEmptySelection = true
        collection.allowsMultipleSelection = true
        collection.register(DrawerFileCell.self, forItemWithIdentifier: DrawerFileCell.identifier)
        collection.registerForDraggedTypes([.fileURL, FileDrawerDrag.localType])
        collection.setAccessibilityIdentifier("drawer.collection")
        collection.owner = context.coordinator
        collection.dataSource = context.coordinator
        collection.delegate = context.coordinator
        scroll.documentView = collection
        focus.collection = collection
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let collection = scroll.documentView as? DrawerCollection else { return }
        collection.find = find
        context.coordinator.applyPalette(palette, to: collection)
        context.coordinator.update(collection: collection, entries: entries, version: resultsVersion,
                                   mode: mode, dateFirst: model.sort == .date, chinese: chinese)
    }

    static func dismantleNSView(_ scroll: NSScrollView, coordinator: Coordinator) {
        coordinator.clearRenameEditor()
        coordinator.cancelPreparation()
    }

    @MainActor
    final class Coordinator: NSObject, NSCollectionViewDataSource, NSCollectionViewDelegateFlowLayout,
                             NSDraggingSource {
        let model: FileDrawerModel
        private(set) var entries: [FileDrawerEntry] = []
        private(set) var chinese = false
        private var mode: FileDrawerViewMode = .list
        private var dateFirst = false
        private var version: Int?
        private var palette: FileMintPalette
        private var revealVersion: Int
        private var updating = false
        private var preparation: Task<Void, Never>?
        private(set) var drag: FileDrawerActionSession?
        private var exportable = false
        var dragDidBegin: ((Int) -> Void)?
        var dragDidEnd: ((Int, NSDragOperation, NSPoint) -> Void)?
        private weak var editingCell: DrawerFileCell?

        init(model: FileDrawerModel, palette: FileMintPalette) {
            self.model = model
            self.palette = palette
            revealVersion = model.pathSelectionVersion
        }

        func applyPalette(_ palette: FileMintPalette, to collection: NSCollectionView) {
            guard palette.accentNS != self.palette.accentNS else { return }
            self.palette = palette
            // Repaint the existing rows without resetting selection or an inline edit.
            for case let cell as DrawerFileCell in collection.visibleItems() { cell.applyPalette(palette) }
        }

        func update(collection: NSCollectionView, entries next: [FileDrawerEntry], version: Int, mode: FileDrawerViewMode,
                    dateFirst: Bool, chinese: Bool) {
            guard version == model.resultsVersion else { return }
            updating = true
            defer { updating = false }
            if self.version != version || self.mode != mode || self.dateFirst != dateFirst || self.chinese != chinese {
                // Remove obsolete native indices while the old data is still installed.
                if next.count < entries.count, collection.selectionIndexPaths.contains(where: { $0.item >= next.count }) {
                    collection.selectionIndexPaths = []
                }
                entries = next
                self.version = version
                self.mode = mode
                self.dateFirst = dateFirst
                self.chinese = chinese
                collection.collectionViewLayout?.invalidateLayout()
                collection.reloadData()
            }
            let paths = Set(model.selection.compactMap { url in
                model.visibleIndex(for: url).map { IndexPath(item: $0, section: 0) }
            })
            if collection.selectionIndexPaths != paths { collection.selectionIndexPaths = paths }
            if revealVersion != model.pathSelectionVersion {
                revealVersion = model.pathSelectionVersion
                if paths.count == 1 {
                    collection.layoutSubtreeIfNeeded()
                    collection.scrollToItems(at: paths, scrollPosition: .centeredVertically)
                }
            }
            if let entry = model.renamingEntry, let index = model.visibleIndex(for: entry.url) {
                let path = IndexPath(item: index, section: 0)
                if collection.item(at: path) == nil {
                    collection.scrollToItems(at: [path], scrollPosition: .centeredVertically)
                    collection.layoutSubtreeIfNeeded()
                }
                if let cell = collection.item(at: path) as? DrawerFileCell {
                    if editingCell !== cell { clearRenameEditor(); editingCell = cell }
                    cell.editName(of: entry, model: model, chinese: chinese)
                }
            } else { clearRenameEditor() }
        }

        func clearRenameEditor() {
            editingCell?.endRename()
            editingCell = nil
        }

        private func items(at paths: Set<IndexPath>) -> [FileDrawerEntry] {
            paths.sorted().compactMap { entries.indices.contains($0.item) ? entries[$0.item] : nil }
        }

        func syncSelection(_ collection: NSCollectionView) {
            guard !updating, !model.isSearching, version == model.resultsVersion else { return }
            let urls = Set(items(at: collection.selectionIndexPaths).map(\.url))
            if model.selection != urls { model.selection = urls }
        }

        func handleArrow(_ key: UInt16, in collection: NSCollectionView) {
            guard !model.busy, !model.isSearching, version == model.resultsVersion else { return }
            switch key {
            case 123:
                model.up()
            case 124:
                guard model.selection.count == 1, let item = model.selectedEntries.first, item.canEnterDirectory else { return }
                model.navigate(item.url)
            case 125, 126:
                guard !entries.isEmpty else { return }
                let indices = model.selection.compactMap { model.visibleIndex(for: $0) }
                let last = entries.count - 1
                let next: Int
                if key == 125 {
                    let current = indices.max() ?? last
                    next = current == last ? 0 : current + 1
                } else {
                    let current = indices.min() ?? 0
                    next = current == 0 ? last : current - 1
                }
                let path = IndexPath(item: next, section: 0)
                collection.selectionIndexPaths = [path]
                syncSelection(collection)
                collection.scrollToItems(at: [path], scrollPosition: .nearestHorizontalEdge)
            default: break
            }
        }

        func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int { entries.count }

        func collectionView(_ collectionView: NSCollectionView, itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
            let item = collectionView.makeItem(withIdentifier: DrawerFileCell.identifier, for: indexPath)
            if let cell = item as? DrawerFileCell, entries.indices.contains(indexPath.item) {
                (cell.view as? DrawerCellBackground)?.list = collectionView
                cell.configure(entries[indexPath.item], mode: mode, dateFirst: dateFirst, chinese: chinese)
                cell.applyPalette(palette)
            }
            return item
        }

        func collectionView(_ collectionView: NSCollectionView, layout collectionViewLayout: NSCollectionViewLayout,
                            sizeForItemAt indexPath: IndexPath) -> NSSize {
            let width = max(1, collectionView.bounds.width)
            if mode != .icons { return NSSize(width: floor(width), height: mode == .compact ? 28 : 39) }
            let columns = max(1, Int(width / 120))
            return NSSize(width: floor((width - CGFloat(columns - 1) * 4) / CGFloat(columns)), height: 100)
        }

        func collectionView(_ collectionView: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) {
            syncSelection(collectionView)
        }
        func collectionView(_ collectionView: NSCollectionView, didDeselectItemsAt indexPaths: Set<IndexPath>) {
            syncSelection(collectionView)
        }

        // AppKit asks for collection writers synchronously. Start the session
        // ourselves so a worker can validate the entire batch before the first URL.
        func beginDrag(at path: IndexPath, in collection: NSCollectionView, event: NSEvent) {
            guard canPickUp(path), collection.selectionIndexPaths.contains(path),
                  let snapshot = model.captureActionSession(), !snapshot.items.isEmpty,
                  items(at: collection.selectionIndexPaths) == snapshot.items else { return }
            drag = snapshot
            model.dragging = true
            let worker = Task.detached(priority: .userInitiated) {
                try snapshot.location.folder.canExportDrag(snapshot.items)
            }
            preparation = Task {
                let result = await withTaskCancellationHandler { await worker.result } onCancel: { worker.cancel() }
                guard !Task.isCancelled, drag?.id == snapshot.id else { return }
                guard let window = collection.window, window === model.window, window.isVisible,
                      model.isCurrentDrag(snapshot) else { finishDrag(); return }
                switch result {
                case .failure(let error):
                    finishDrag()
                    model.refresh()
                    model.report(error)
                case .success(let allowed):
                    preparation = nil
                    exportable = allowed
                    let point = collection.convert(event.locationInWindow, from: nil)
                    let items = FileDrawerDrag.items(snapshot.items, at: point, exportable: allowed)
                    let session = collection.beginDraggingSession(with: items, event: event, source: self)
                    session.draggingFormation = .pile
                }
            }
        }

        func canPickUp(_ path: IndexPath) -> Bool {
            model.collectionAvailable && !model.isSearching && model.renamingEntry == nil &&
                version == model.resultsVersion && entries.indices.contains(path.item)
        }

        func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
            context == .outsideApplication ? (exportable ? .copy : []) : .move
        }

        func draggingSession(_ session: NSDraggingSession, willBeginAt screenPoint: NSPoint) {
            dragDidBegin?(session.draggingSequenceNumber)
        }

        func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
            dragDidEnd?(session.draggingSequenceNumber, operation, screenPoint)
            finishDrag()
        }

        func cancelPreparation() {
            if preparation != nil { finishDrag() }
        }

        private func finishDrag() {
            guard drag != nil else { return }
            preparation?.cancel()
            preparation = nil
            drag = nil
            exportable = false
            model.dragging = false
        }

        private func destination(_ info: NSDraggingInfo, in collection: NSCollectionView) -> IndexPath? {
            guard (info.draggingSource as? Coordinator) === self, let drag, model.isCurrentDrag(drag) else { return nil }
            let point = collection.convert(info.draggingLocation, from: nil)
            guard let path = collection.indexPathForItem(at: point), entries.indices.contains(path.item),
                  entries[path.item].canEnterDirectory, !model.selection.contains(entries[path.item].url),
                  items(at: collection.selectionIndexPaths) == drag.items else { return nil }
            return path
        }

        func collectionView(_ collectionView: NSCollectionView, validateDrop draggingInfo: NSDraggingInfo,
                            proposedIndexPath proposedDropIndexPath: AutoreleasingUnsafeMutablePointer<NSIndexPath>,
                            dropOperation proposedDropOperation: UnsafeMutablePointer<NSCollectionView.DropOperation>) -> NSDragOperation {
            guard let path = destination(draggingInfo, in: collectionView) else { return [] }
            proposedDropIndexPath.pointee = path as NSIndexPath
            proposedDropOperation.pointee = .on
            return .move
        }

        func collectionView(_ collectionView: NSCollectionView, acceptDrop draggingInfo: NSDraggingInfo,
                            indexPath: IndexPath, dropOperation: NSCollectionView.DropOperation) -> Bool {
            guard dropOperation == .on, destination(draggingInfo, in: collectionView) == indexPath else { return false }
            model.moveSelection(to: entries[indexPath.item].url)
            return true
        }
    }
}

@MainActor
private final class DrawerCollection: NSCollectionView {
    weak var owner: FileDrawerBrowser.Coordinator?
    var find: (() -> Void)?
    private var needsInitialFocus = true
    private var pickup: (path: IndexPath, point: NSPoint, version: Int)?

    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func setFrameSize(_ size: NSSize) {
        let previousWidth = bounds.width
        super.setFrameSize(size)
        // Recompute the delegate's cell widths after the collection itself resizes.
        if bounds.width != previousWidth { collectionViewLayout?.invalidateLayout() }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self, name: NSWindow.didBecomeKeyNotification, object: nil)
        guard let window else { return }
        NotificationCenter.default.addObserver(self, selector: #selector(tryInitialFocus),
                                               name: NSWindow.didBecomeKeyNotification, object: window)
        tryInitialFocus()
    }

    @objc private func tryInitialFocus() {
        guard needsInitialFocus else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.needsInitialFocus, let model = self.owner?.model,
                  model.presented, model.pathMenu == nil, model.actionPalette == nil, !model.interacting,
                  let window = self.window, window === model.window, window.isKeyWindow,
                  window.attachedSheet == nil else { return }
            self.needsInitialFocus = false
            if !(window.firstResponder is NSTextView) { window.makeFirstResponder(self) }
        }
    }

    override func mouseDown(with event: NSEvent) {
        pickup = nil
        owner?.cancelPreparation()
        let hit = indexPathForItem(at: convert(event.locationInWindow, from: nil))
        // Let the collection handle range/toggle selection, the marquee and
        // double-clicks. A plain press on a selected row keeps the whole batch
        // until mouse-up distinguishes a click from a drag.
        if event.clickCount <= 1, event.modifierFlags.intersection([.command, .control, .shift]).isEmpty,
           let hit, let owner, owner.canPickUp(hit) {
            window?.makeFirstResponder(self)
            if !selectionIndexPaths.contains(hit) { selectionIndexPaths = [hit] }
            owner.syncSelection(self)
            pickup = (hit, event.locationInWindow, owner.model.resultsVersion)
            return
        }
        super.mouseDown(with: event)
        if event.clickCount == 2, let hit, selectionIndexPaths.contains(hit), let owner {
            owner.syncSelection(self)
            FileDrawerAction.open.run(owner.model)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let owner, let pickup else {
            if owner?.model.dragging != true { super.mouseDragged(with: event) }
            return
        }
        let point = event.locationInWindow
        guard hypot(point.x - pickup.point.x, point.y - pickup.point.y) >= 3 else { return }
        self.pickup = nil
        guard pickup.version == owner.model.resultsVersion else { return }
        owner.beginDrag(at: pickup.path, in: self, event: event)
    }

    override func mouseUp(with event: NSEvent) {
        if let pickup, let owner {
            self.pickup = nil
            if pickup.version == owner.model.resultsVersion, owner.canPickUp(pickup.path) {
                selectionIndexPaths = [pickup.path]
                owner.syncSelection(self)
            }
        } else if owner?.model.dragging == true {
            owner?.cancelPreparation()
        } else { super.mouseUp(with: event) }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard let owner else { return nil }
        if let path = indexPathForItem(at: convert(event.locationInWindow, from: nil)) {
            if !selectionIndexPaths.contains(path) { selectionIndexPaths = [path] }
        } else {
            selectionIndexPaths = []
        }
        owner.syncSelection(self)
        guard let session = owner.model.captureActionSession() else { return nil }
        let menu = NSMenu()
        menu.autoenablesItems = false
        func add(_ action: FileDrawerAction) {
            let title = action == .newFileInFolder
                ? owner.model.text("New File from Template in Selected Folder…", "在所选文件夹从模板新建…")
                : action.title(owner.chinese, selectionCount: session.items.count, isFolder: session.items.first?.isDirectory == true)
            let item = NSMenuItem(title: title, action: #selector(performAction(_:)), keyEquivalent: "")
            item.target = self
            item.tag = action.rawValue
            item.representedObject = session
            item.isEnabled = action.enabled(owner.model)
            menu.addItem(item)
        }
        for action in FileDrawerAction.allCases where !action.targetsCurrentDirectory {
            if [.copyPaths, .copy, .trash].contains(action) { menu.addItem(.separator()) }
            add(action)
        }
        menu.addItem(.separator())
        let heading = owner.model.text("Current Folder", "当前目录")
        if #available(macOS 14, *) {
            menu.addItem(.sectionHeader(title: heading))
        } else {
            menu.addItem(withTitle: heading, action: nil, keyEquivalent: "").isEnabled = false
        }
        for action in FileDrawerAction.currentDirectoryActions { add(action) }
        return menu
    }

    @objc private func performAction(_ sender: NSMenuItem) {
        guard let owner, let action = FileDrawerAction(rawValue: sender.tag),
              let session = sender.representedObject as? FileDrawerActionSession else { return }
        owner.model.performContextAction(action, session: session, find: find)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if window?.firstResponder === self, handleCommand(event) { return true }
        return super.performKeyEquivalent(with: event)
    }

    private func handleCommand(_ event: NSEvent) -> Bool {
        guard let owner, owner.model.pathMenu == nil, owner.model.actionPalette == nil, !owner.model.interacting,
              window?.attachedSheet == nil, let command = FileDrawerCommand.match(event) else { return false }
        let model = owner.model
        switch command {
        case .find: find?()
        case .selectAll:
            guard !model.isSearching else { return true }
            selectionIndexPaths = Set(owner.entries.indices.map { IndexPath(item: $0, section: 0) })
            owner.syncSelection(self)
        case .deselectAll:
            guard !model.isSearching else { return true }
            selectionIndexPaths = []
            owner.syncSelection(self)
        case .newFolder, .newFile, .close, .pin, .togglePlaces, .goToPlaceMenu, .actions, .place:
            return command.runWindowCommand(in: model)
        case .chooseFolder: model.chooseFolder()
        case .refresh: if !model.busy { model.refresh() }
        case .back: if !model.busy { model.back() }
        case .forward: if !model.busy { model.forward() }
        case .iconView: model.setViewMode(.icons)
        case .listView: model.setViewMode(.list)
        case .compactView: model.setViewMode(.compact)
        case .togglePreview:
            if !event.isARepeat {
                if model.manualPreview != nil { model.closePreview() } else { FileDrawerAction.preview.run(model) }
            }
        case .escape:
            if !event.isARepeat {
                if model.hasPreview { model.closePreview() } else { model.close() }
            }
        case .file(.collect):
            if let session = model.captureActionSession() {
                model.performContextAction(.collect, session: session, find: nil)
            }
        case .file(.copyPaths) where model.selection.isEmpty: FileDrawerAction.copyDirectoryPath.run(model)
        case let .file(action): action.run(model)
        }
        return true
    }

    override func keyDown(with event: NSEvent) {
        guard let model = owner?.model else { return super.keyDown(with: event) }
        if model.dragging || pickup != nil {
            pickup = nil
            if event.keyCode == 53 { owner?.cancelPreparation() }
            return
        }
        if let menu = model.pathMenu {
            if event.keyCode == 53 { model.closePathMenu(menu.id) }
            return
        }
        if event.keyCode == 48, event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty,
           window?.firstResponder === self, model.manualPreview != nil {
            model.focusPreviewContent?()
            return
        }
        if (123...126).contains(event.keyCode),
           event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty,
           window?.firstResponder === self {
            if model.presented, !model.interacting, !model.dragging, model.actionPalette == nil, window?.attachedSheet == nil {
                owner?.handleArrow(event.keyCode, in: self)
            }
            return
        }
        if !handleCommand(event) { super.keyDown(with: event) }
    }
}

private final class DrawerCellBackground: NSView {
    weak var list: NSCollectionView?

    // NSCollectionView locates items through hit-testing. Keep this cell as
    // the hit for its passive labels and image, leaving the rename editor alone.
    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        if hit is NSImageView || (hit as? NSTextField)?.isEditable == false { return self }
        return hit
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func mouseDown(with event: NSEvent) { list?.mouseDown(with: event) }
    override func mouseDragged(with event: NSEvent) { list?.mouseDragged(with: event) }
    override func mouseUp(with event: NSEvent) { list?.mouseUp(with: event) }

    var accentColor = FileMintPalette.mint.accentNS {
        didSet { if oldValue != accentColor { needsDisplay = true } }
    }
    var selectionColor = FileMintPalette.mint.selectionNS {
        didSet { if oldValue != selectionColor { needsDisplay = true } }
    }
    var highlighted = false {
        didSet { if oldValue != highlighted { needsDisplay = true } }
    }
    private var tracking: NSTrackingArea?
    private var hovering = false { didSet { if oldValue != hovering { needsDisplay = true } } }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .inVisibleRect, .activeInKeyWindow], owner: self)
        addTrackingArea(area)
        tracking = area
        hovering = window.map { visibleRect.contains(convert($0.mouseLocationOutsideOfEventStream, from: nil)) } ?? false
    }

    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let highContrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
            layer?.backgroundColor = (highlighted ? selectionColor : hovering ? FileMintStyle.hoverNS : .clear).cgColor
            layer?.borderWidth = highlighted ? (highContrast ? 2 : 1) : 0
            layer?.borderColor = accentColor.withAlphaComponent(highContrast ? 1 : 0.45).cgColor
        }
    }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}

private final class DrawerFileCell: NSCollectionViewItem, NSTextFieldDelegate {
    static let identifier = NSUserInterfaceItemIdentifier("io.github.daigua.filemint.drawer.entry")
    private let symbol = NSImageView()
    private let name = NSTextField(labelWithString: "")
    private let size = NSTextField(labelWithString: "")
    private let date = NSTextField(labelWithString: "")
    private var mode: FileDrawerViewMode = .list
    private var dateFirst = false
    private var renameField: NSTextField?
    private var entry: FileDrawerEntry?
    private weak var renameModel: FileDrawerModel?

    override func loadView() {
        view = DrawerCellBackground()
        view.wantsLayer = true
        view.layer?.cornerRadius = FileMintStyle.rowRadius
        view.layer?.cornerCurve = .continuous
        for field in [name, size, date] {
            field.lineBreakMode = .byTruncatingMiddle
            field.maximumNumberOfLines = 1
            view.addSubview(field)
        }
        name.font = .systemFont(ofSize: 13, weight: .medium)
        name.textColor = FileMintStyle.inkNS
        size.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        date.font = size.font
        size.textColor = FileMintStyle.mutedNS
        date.textColor = FileMintStyle.mutedNS
        symbol.imageScaling = .scaleProportionallyUpOrDown
        view.addSubview(symbol)
        view.setAccessibilityElement(true)
        view.setAccessibilityRole(.cell)
    }

    override var isSelected: Bool { didSet { paintSelection() } }
    override var highlightState: NSCollectionViewItem.HighlightState { didSet { paintSelection() } }

    func applyPalette(_ palette: FileMintPalette) {
        if let entry, entry.isDirectory && !entry.isOffline && !entry.isLink {
            symbol.image = palette.folderGlyph
        }
        symbol.contentTintColor = entry?.isOffline == true || entry?.isLink == true ? palette.accentNS : nil
        (view as? DrawerCellBackground)?.selectionColor = palette.selectionNS
        (view as? DrawerCellBackground)?.accentColor = palette.accentNS
    }

    private func paintSelection() {
        guard isViewLoaded else { return }
        (view as? DrawerCellBackground)?.highlighted = isSelected || highlightState == .asDropTarget
        view.setAccessibilitySelected(isSelected)
    }

    func configure(_ entry: FileDrawerEntry, mode: FileDrawerViewMode, dateFirst: Bool, chinese: Bool) {
        if self.entry?.isSameItem(as: entry) != true { endRename() }
        self.entry = entry
        self.mode = mode
        self.dateFirst = dateFirst
        name.stringValue = entry.name
        size.stringValue = entry.isOffline ? (chinese ? "未下载" : "Offline")
            : entry.isDirectory ? (chinese ? "文件夹" : "Folder")
            : entry.size.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) } ?? "—"
        date.stringValue = entry.modified.map {
            Calendar.current.isDateInToday($0) ? $0.formatted(date: .omitted, time: .shortened)
                : $0.formatted(date: .numeric, time: .omitted)
        } ?? "—"
        if entry.isOffline || entry.isLink {
            symbol.image = NSImage(systemSymbolName: entry.isOffline ? "icloud.slash" : "link", accessibilityDescription: nil)
        } else if !entry.isDirectory {
            symbol.image = FileMintStyle.documentGlyph(entry.url.pathExtension)
        }
        let kind = entry.isDirectory ? (chinese ? "文件夹" : "Folder") : (chinese ? "文件" : "File")
        let fullDate = entry.modified?.formatted(date: .abbreviated, time: .shortened) ?? "—"
        view.setAccessibilityLabel([entry.name, kind, size.stringValue, fullDate].joined(separator: ", "))
        view.toolTip = entry.name
        paintSelection()
        view.needsLayout = true
    }

    func editName(of item: FileDrawerEntry, model: FileDrawerModel, chinese: Bool) {
        guard entry?.isSameItem(as: item) == true else { return }
        if let renameField {
            renameField.currentEditor()?.isEditable = !model.writing
            return
        }
        let input = NSTextField(string: model.renameDraft)
        MintFocusOutline.install(on: input)
        input.font = name.font
        input.alignment = name.alignment
        input.usesSingleLineMode = true
        input.delegate = self
        input.setAccessibilityIdentifier("drawer.renameField")
        input.setAccessibilityLabel(chinese ? "文件名称" : "File name")
        renameField = input
        renameModel = model
        name.isHidden = true
        view.setAccessibilityElement(false)
        view.addSubview(input)
        view.needsLayout = true
        DispatchQueue.main.async { [weak self, weak input, weak model] in
            guard let self, let input, self.renameField === input, let model,
                  model.renamingEntry?.isSameItem(as: item) == true,
                  let window = input.window, window === model.window, window.makeFirstResponder(input),
                  let editor = input.currentEditor() as? NSTextView else { return }
            let original = item.name as NSString
            let selected = item.isDirectory || original.pathExtension.isEmpty ? item.name : original.deletingPathExtension
            let length = input.stringValue == item.name ? (selected as NSString).length : (input.stringValue as NSString).length
            editor.setSelectedRange(NSRange(location: 0, length: length))
        }
    }

    func endRename() {
        guard let input = renameField else { return }
        renameField = nil
        renameModel = nil
        input.delegate = nil
        if let editor = input.currentEditor() {
            editor.isEditable = true
            if input.window?.firstResponder === editor { input.window?.makeFirstResponder(collectionView) }
        }
        input.removeFromSuperview()
        name.isHidden = false
        view.setAccessibilityElement(true)
        view.needsLayout = true
    }

    func controlTextDidChange(_ notification: Notification) {
        guard let input = notification.object as? NSTextField, input === renameField else { return }
        renameModel?.renameDraft = input.stringValue
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        guard control === renameField, let model = renameModel, let entry, !textView.hasMarkedText() else { return false }
        switch command {
        case #selector(NSResponder.insertNewline(_:)):
            if !model.busy { model.commitRename(textView.string, of: entry) }
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            if !model.writing { model.cancelRename() }
            return true
        default:
            return false
        }
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        guard let input = notification.object as? NSTextField, input === renameField else { return }
        DispatchQueue.main.async { [weak self, weak input] in
            guard let self, let input, self.renameField === input, let model = self.renameModel,
                  !model.writing, input.window?.isKeyWindow == true, input.currentEditor() == nil else { return }
            model.cancelRename()
        }
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        let width = view.bounds.width
        let height = view.bounds.height
        size.isHidden = mode == .compact
        if mode == .icons {
            symbol.frame = NSRect(x: (width - 38) / 2, y: height - 44, width: 38, height: 38)
            name.frame = NSRect(x: 5, y: height - 69, width: max(0, width - 10), height: 20)
            size.frame = NSRect(x: 5, y: height - 88, width: max(0, width - 10), height: 17)
            name.alignment = .center
            size.alignment = .center
            date.isHidden = true
        } else {
            // The overlay scroller sits on top of the trailing size or date.
            let trailing: CGFloat = view.enclosingScrollView?.scrollerStyle == .overlay ? 16 : 6
            let showDate = dateFirst ? width >= 160 : mode == .list && width >= 420
            let dateWidth: CGFloat = showDate ? min(96, width * 0.36) : 0
            let sizeWidth: CGFloat = mode == .compact || width < (dateFirst ? 365 : 200) ? 0 : min(75, width / 4)
            size.isHidden = sizeWidth == 0
            let iconSize: CGFloat = mode == .compact ? 18 : 27
            symbol.frame = NSRect(x: 7, y: (height - iconSize) / 2, width: iconSize, height: iconSize)
            let start = symbol.frame.maxX + 10
            let metadataStart = width - trailing - dateWidth - sizeWidth
            name.frame = NSRect(x: start, y: (height - 20) / 2, width: max(0, metadataStart - start - 6), height: 20)
            size.frame = NSRect(x: metadataStart, y: (height - 17) / 2, width: sizeWidth, height: 17)
            date.frame = NSRect(x: width - trailing - dateWidth, y: (height - 17) / 2, width: dateWidth, height: 17)
            name.alignment = .left
            size.alignment = .right
            date.alignment = .right
            date.isHidden = !showDate
        }
        if let renameField {
            var frame = name.frame.insetBy(dx: -2, dy: -2)
            if mode != .icons {
                frame.size.width = max(0, width - frame.minX - 3)
                date.isHidden = true
                size.isHidden = true
            }
            renameField.frame = frame
        }
    }
}
