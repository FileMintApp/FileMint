import AppKit
import FileMintCore

/// The host supplies a disposable store with both shortcuts disabled. No
/// controller, window, picker, system clipboard or registered key is needed.
@MainActor
func checkBackgroundDrawer(settings: PreferencesModel, favorites: FavoriteLocationsModel, root: URL) async throws {
    func failure(_ detail: String) -> NSError {
        NSError(domain: "BackgroundDrawerQA", code: 1, userInfo: [NSLocalizedDescriptionKey: detail])
    }
    func require(_ condition: Bool, _ detail: String) throws {
        if !condition { throw failure(detail) }
    }
    func wait(_ detail: String, until condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while !condition() {
            if ContinuousClock.now >= deadline { throw failure(detail) }
            try await Task.sleep(for: .milliseconds(15))
        }
    }

    let preferences = settings.committedPreferences
    let options = preferences.fileDrawer
    try require(NSApp.activationPolicy() == .prohibited && options.enabled && !options.shortcut.isEnabled &&
                !preferences.globalShortcut.isEnabled && options.defaultDirectoryPath == nil &&
                !options.remembersLastLocation && !options.autoPreview && preferences.monitoredFolderURLs == [root],
                "Background drawer needs isolated settings and disabled shortcuts, restoration and preview")

    let files = FileManager.default
    let home = root.appendingPathComponent("Drawer-\(UUID())", isDirectory: true)
    try files.createDirectory(at: home, withIntermediateDirectories: false)
    defer { try? files.removeItem(at: home) }
    let report2 = home.appendingPathComponent("Report 2.PDF")
    let report10 = home.appendingPathComponent("Report 10.pdf")
    let text = home.appendingPathComponent("Report.pdf.txt")
    let folder = home.appendingPathComponent("Report.pdf", isDirectory: true)
    let inbox = home.appendingPathComponent("Inbox", isDirectory: true)
    let delivery = home.appendingPathComponent("Delivery", isDirectory: true)
    for directory in [folder, inbox, delivery] {
        try files.createDirectory(at: directory, withIntermediateDirectories: false)
    }
    let alpha = inbox.appendingPathComponent("Alpha.txt")
    let zulu = inbox.appendingPathComponent("Zulu.csv")
    let occupied = delivery.appendingPathComponent("Zulu.csv")
    let originals = [report2, report10, text, alpha, zulu, occupied]
    for (index, file) in originals.enumerated() {
        try Data([UInt8(index)]).write(to: file, options: .withoutOverwriting)
    }

    let board = NSPasteboard.withUniqueName()
    let drawer = FileDrawerModel(settings: settings, favorites: favorites, placeHome: home,
                                 lastLocationKey: "drawer.qa.\(UUID())", pasteboard: board)
    defer { drawer.end(); board.releaseGlobally() }
    func ready(in directory: URL) -> Bool {
        drawer.directory == directory && !drawer.busy && !drawer.isSearching
    }
    func collect(_ count: Int) async throws {
        guard let session = drawer.captureActionSession() else { throw failure("Missing collection session") }
        drawer.performContextAction(.collect, session: session, find: nil)
        try await wait("Validated selection did not reach the collection") { drawer.collection.items.count == count }
    }
    drawer.start()
    drawer.openFolder(home)
    try await wait("The isolated folder did not open") { ready(in: home) }
    try require(drawer.rootURL == home && drawer.suggestedExtensions == ["pdf", "txt"],
                "Extension suggestions included subfolders or a folder with a file suffix")
    drawer.selection = [report10, text, folder, report2]
    drawer.query = "Report kind:file"
    try await wait("File filter did not complete") { !drawer.isSearching }
    try require(drawer.selection == [report2, report10, text], "File filtering kept a folder selection")
    guard let previous = drawer.captureActionSession() else { throw failure("Missing previous selection") }
    drawer.query = FileDrawerSearchQuery(drawer.query).replacingFilters(with: .folder, chinese: true)
    try await wait("Folder filter did not complete") { !drawer.isSearching }
    try require(drawer.visibleEntries.map(\.url) == [folder] && drawer.selection.isEmpty,
                "Kind replacement lost the name query or retained a hidden selection")
    drawer.performContextAction(.collect, session: previous, find: nil)
    drawer.query = "Report 类型：文件 扩展名：．ＰＤＦ"
    drawer.selectFirstSearchResult()
    try await wait("Extension filter did not complete") { !drawer.isSearching }
    try require(drawer.visibleEntries.map(\.url) == [report2, report10] && drawer.selection == [report2] &&
                drawer.collection.items.isEmpty, "Filtered Return, natural order or stale action rejection failed")
    drawer.selection = [report10, report2]
    let query = drawer.query
    drawer.toggleActionPalette()
    guard let actions = drawer.actionPalette else { throw failure("No actions for filtered files") }
    drawer.performPaletteAction(.moveTo, session: actions.id)
    try await wait("A filtered-out destination did not appear in Move") {
        drawer.moveDestinationList?.folders.contains { $0.url == delivery } == true
    }
    drawer.closeActionPalette()
    try require(drawer.actionPalette == nil && drawer.moveDestinationList == nil &&
                drawer.query == query && drawer.selection == [report10, report2],
                "Cancelling Move changed the filter or selection")
    drawer.copyPaths()
    try require(board.string(forType: .string) == report2.path + "\n" + report10.path,
                "Private path copy did not follow visible order")
    let boardVersion = board.changeCount
    drawer.copySelection(move: false)
    try await collect(2)
    drawer.collectionSort = .kind
    drawer.query = ""
    drawer.navigate(inbox)
    try await wait("Second source did not open") { ready(in: inbox) }
    drawer.selection = [zulu, alpha]
    try await collect(4)
    try require(drawer.collection.items.map(\.id) == [zulu, report2, report10, alpha],
                "New entries ignored the chosen kind order")
    drawer.collectionSort = .added
    try require(drawer.collection.items.map(\.id) == [report2, report10, alpha, zulu],
                "Restoring collection order changed captures")
    drawer.collectionSort = .name
    let byName = [alpha, report2, report10, zulu]
    guard let drag = await drawer.prepareCollectionDrag() else { throw failure("Collection validation failed") }
    drawer.collectionSort = .added
    try require(drag.items.map(\.id) == byName && drawer.collection.items.map(\.id) == byName &&
                drawer.collection.sort == .name && drawer.transfer?.items.map(\.url) == [report2, report10],
                "Collection handoff changed order or the independent paste batch")
    drawer.dragging = false
    drawer.navigateAncestor(home)
    try await wait("Could not return to the fixture root") { ready(in: home) }
    drawer.navigate(delivery)
    try await wait("Copy destination did not open") { ready(in: delivery) }
    guard let target = drawer.location, let batch = drawer.currentCollection(forCopyTo: target) else {
        throw failure("Missing authorized collection destination")
    }
    do {
        try await Task.detached { try batch.validate(forCopyTo: target.folder) }.value
        throw failure("A collision on the last item escaped whole-batch validation")
    } catch FileMoveError.destinationExists {}
    try require(try files.contentsOfDirectory(atPath: delivery.path) == ["Zulu.csv"] &&
                drawer.collection.items.map(\.id) == byName, "Rejected copy changed the destination or collection")
    drawer.removeCollected(zulu)
    guard let remaining = drawer.currentCollection(forCopyTo: target), let first = remaining.items.first else {
        throw failure("Missing remaining collection")
    }
    // Exercise one real publication and the partial-success model without
    // resolving the UI write coordinator's production singleton preferences.
    try await Task.detached {
        try remaining.validate(forCopyTo: target.folder)
        try first.directory.transfer(first.entry, to: target.folder, move: false)
    }.value
    drawer.finishCollectionCopy([first.id])
    drawer.refresh()
    try await wait("Copy did not refresh the destination") { ready(in: delivery) && drawer.entries.count == 2 }
    try require(try Data(contentsOf: delivery.appendingPathComponent("Alpha.txt")) == Data([3]) &&
                drawer.collection.items.map(\.id) == [report2, report10] && drawer.collection.sort == .name,
                "Partial copy did not publish the first displayed item and retain unfinished entries")
    for (index, file) in originals.enumerated() {
        try require(try Data(contentsOf: file) == Data([UInt8(index)]), "A source or occupied target changed")
    }
    drawer.clearCollection()
    try require(drawer.collection.items.isEmpty && drawer.collection.sort == .added &&
                drawer.sort == options.sort && board.changeCount == boardVersion &&
                settings.committedPreferences == preferences, "Collection sorting leaked into unrelated state")
    print("PASS background drawer filters, capture order, private pasteboard, collision and partial copy")
}
