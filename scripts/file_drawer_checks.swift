import AppKit
import CoreMedia
import FileMintCore
import MetalKit
import os
import QuartzCore
import QuickLookUI
import ScreenCaptureKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
func checkFileDrawerCadence(settings: PreferencesModel, favorites: FavoriteLocationsModel, root: URL) async throws {
    func refreshRate(_ screen: NSScreen) -> Double {
        let number = NSDeviceDescriptionKey("NSScreenNumber")
        guard let id = screen.deviceDescription[number] as? NSNumber else { return 0 }
        return CGDisplayCopyDisplayMode(id.uint32Value)?.refreshRate ?? 0
    }
    func failure(_ detail: String) -> NSError {
        NSError(domain: "FileDrawerCadenceQA", code: 1, userInfo: [NSLocalizedDescriptionKey: detail])
    }
    func wait(_ detail: String, until condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(4))
        while !condition() {
            guard ContinuousClock.now < deadline else { throw failure(detail) }
            try await Task.sleep(for: .milliseconds(12))
        }
    }
    func percentile(_ values: [TimeInterval], _ fraction: Double) -> String {
        let sorted = values.sorted()
        guard !sorted.isEmpty else { return "missing" }
        let index = Int((Double(sorted.count - 1) * fraction).rounded(.up))
        return String(format: "%.2f", sorted[index] * 1_000)
    }

    guard let screen = NSScreen.screens.first(where: { (59...61).contains(refreshRate($0)) }) ?? NSScreen.main else {
        throw failure("The drawer cadence check needs a display")
    }
    let modeHz = refreshRate(screen)
    let fixed60Hz = (59...61).contains(modeHz)
    print("DRAWER DISPLAY modeHz=\(modeHz) maximumFPS=\(screen.maximumFramesPerSecond) backingScale=\(screen.backingScaleFactor)")

    let folder = root.appendingPathComponent("DrawerCadence", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    for index in 1...20 { try Data("Fixture".utf8).write(to: folder.appendingPathComponent("Notes \(index).txt")) }
    try settings.rememberedFileAccess.rememberWriteDirectory(folder, expected: folder)
    var options = FileDrawerPreferences()
    options.enabled = true
    options.shortcut.isEnabled = false
    options.defaultDirectoryPath = folder.resolvingSymlinksInPath().path
    let controller = FileDrawerController(settings: settings, favorites: favorites,
                                          lastLocationKey: UUID().uuidString, reduceMotion: { false })
    defer { controller.panel?.close() }

    func sample(_ label: String, opening: Bool, glass: Bool) async throws {
        guard let clip = controller.panel?.contentView,
              let transition = clip.subviews.compactMap({ $0 as? FileDrawerGenieTransition }).first,
              let surface = clip.subviews.first,
              let backdrop = surface.subviews.first?.layer,
              let liveContent = glass ? surface.subviews.last?.layer : surface.layer else {
            throw failure("Missing Genie transition for \(label)")
        }
        let timestamps = OSAllocatedUnfairLock(initialState: [TimeInterval]())
        transition.framePresented = { timestamp in timestamps.withLock { $0.append(timestamp) } }
        defer { transition.framePresented = nil }
        if !opening {
            guard liveContent.opacity == 1, backdrop.mask == nil else {
                throw failure("Genie hid live content or masked its backdrop before the first frame for \(label)")
            }
            try await wait("Genie did not present its first closing frame for \(label)") {
                timestamps.withLock { $0.contains { $0 > 0 } }
            }
            guard liveContent.opacity == 0, !glass || backdrop.mask != nil else {
                throw failure("Genie did not take over the live drawer on the first frame for \(label)")
            }
        }
        try await wait("Genie did not finish \(label)") { transition.superview == nil }
        let delivered = timestamps.withLock { $0 }
        let presented = delivered.filter { $0 > 0 }.sorted()
        guard presented.count > 2, transition.progress == (opening ? 0 : 1) else {
            throw failure("Genie did not present motion and its endpoint for \(label)")
        }
        let intervals = zip(presented, presented.dropFirst()).map { $1 - $0 }
        let unpresented = delivered.count - presented.count
        print("GENIE \(label) \(Int(transition.bounds.width))x\(Int(transition.bounds.height))pt frames=\(presented.count) unpresented=\(unpresented) intervalP50/P95/max=\(percentile(intervals, 0.5))/\(percentile(intervals, 0.95))/\(percentile(intervals, 1))ms")
        if fixed60Hz {
            // Allow occasional scheduling delays, but catch sustained half-rate presentation.
            let missed = intervals.filter { $0 > 1.5 / modeHz }.count
            guard presented.count >= 23, Double(missed) <= Double(intervals.count) * 0.15 else {
                throw failure("Genie missed the 60 Hz cadence for \(label) (\(presented.count) presented, \(unpresented) unpresented, \(missed) long intervals)")
            }
        }
    }

    let supportsGlass = !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
    let positions: [FileDrawerPreferences.Position] = [.right, .top, .topRight]
    for position in positions {
        options.position = position
        for glass in supportsGlass ? [true, false] : [false] {
            options.glass = glass
            guard settings.setFileDrawer(options) else { throw failure("Could not set isolated drawer preferences") }
            for cycle in 1...3 {
                let label = "\(position.rawValue)-\(glass ? "glass" : "solid")"
                controller.show(on: screen)
                controller.model.pinned = true
                try await sample("\(label)-open-\(cycle)", opening: true, glass: glass)
                try await wait("Fixture files did not load") {
                    !controller.model.busy && controller.model.entries.contains { $0.name == "Notes 20.txt" }
                }
                controller.model.close()
                try await sample("\(label)-close-\(cycle)", opening: false, glass: glass)
            }
        }
    }
}

@available(macOS 15, *)
@MainActor
private final class DrawerMovie: NSObject, SCRecordingOutputDelegate {
    var started = false
    var finished = false
    var error: Error?

    nonisolated func recordingOutputDidStartRecording(_ output: SCRecordingOutput) {
        Task { @MainActor in started = true }
    }
    nonisolated func recordingOutputDidFinishRecording(_ output: SCRecordingOutput) {
        Task { @MainActor in finished = true }
    }
    nonisolated func recordingOutput(_ output: SCRecordingOutput, didFailWithError error: Error) {
        Task { @MainActor in self.error = error }
    }
}

@MainActor
private final class DrawerLocationsMenuProbe: NSObject {
    let title: String
    private(set) var tracked = false
    var onBegin: (() -> Void)?

    init(title: String) { self.title = title }

    @objc func began(_ notification: Notification) {
        guard let menu = notification.object as? NSMenu, menu.title == title else { return }
        tracked = true
        onBegin?()
        // Dismiss in the menu's own event loop, including on hosts that consume the
        // preposted Escape before AppKit starts tracking the popup.
        let dismiss = Timer(timeInterval: 0.05, target: menu,
                            selector: #selector(NSMenu.cancelTrackingWithoutAnimation), userInfo: nil, repeats: false)
        RunLoop.main.add(dismiss, forMode: .eventTracking)
        RunLoop.main.add(dismiss, forMode: .common)
    }
}

@MainActor
private func checkFileDrawerRootAccess(settings: PreferencesModel, folder: URL) async throws {
    func require(_ condition: Bool, _ detail: String) throws {
        guard condition else { throw NSError(domain: "FileDrawerRootQA", code: 1, userInfo: [NSLocalizedDescriptionKey: detail]) }
    }
    let originalFinderScope = settings.committedPreferences.monitoredFolderURLs
    let originalGrants = try settings.rememberedFileAccess.directoryWritePaths()
    let picker = settings.fileDrawerDefaultLocationPanel()
    let defaultTitle = settings.preferences.language.resolved() == .chinese ? "默认抽屉激活位置" : "Default Drawer Location"
    try require(picker.directoryURL?.path == DefaultFolders.resolvedUserHomeDirectory(fileManager: .default).path
                && picker.title == defaultTitle
                && picker.canChooseDirectories && !picker.canChooseFiles && !picker.allowsMultipleSelection,
                "The default-location picker did not start at the home folder")
    let rootSelection = FolderAccess.DiskRootPicker(language: settings.preferences.language)
    let rootPicker = rootSelection.panel
    try require(rootPicker.directoryURL?.path == "/" && rootPicker.title != picker.title
                && rootPicker.canChooseDirectories && !rootPicker.canChooseFiles && !rootPicker.allowsMultipleSelection,
                "Root authorization did not use a separate native folder picker at /")
    try rootSelection.panel(rootPicker, validate: URL(fileURLWithPath: "/", isDirectory: true))
    do {
        try rootSelection.panel(rootPicker, validate: folder)
        try require(false, "The picker let a subfolder through as the disk root")
    } catch {
        try require(error.localizedDescription == settings.text(.diskRootSelectionRequired),
                    "Wrong-selection feedback did not identify the disk root in the picker")
    }
    try require(settings.setFileDrawerDefaultLocation(folder), "Could not choose the display location")
    let root = folder.resolvingSymlinksInPath().standardizedFileURL.path
    try require(settings.committedPreferences.fileDrawer.defaultDirectoryPath == root &&
                (try settings.rememberedFileAccess.directoryWritePaths()) == originalGrants,
                "Choosing the default display location saved a permission")
    let previousError = settings.lastError
    do {
        try settings.authorizeDiskRoot(folder)
        try require(false, "The save path accepted a fixture subfolder in place of /")
    } catch FileInfoError.invalidSelection {}
    try require(settings.lastError == previousError && (try settings.rememberedFileAccess.directoryWritePaths()) == originalGrants,
                "Rejecting a root selection changed the grants or the global error")
    try settings.rememberedFileAccess.rememberWriteDirectory(folder, expected: folder)
    try require(settings.committedPreferences.fileDrawer.defaultDirectoryPath == root &&
                settings.committedPreferences.monitoredFolderURLs == originalFinderScope,
                "Authorizing a folder changed the default or Finder scope")
    let hasDiskRoot = await settings.hasSavedDirectoryWriteAccess()
    try require(!hasDiskRoot, "A subfolder grant was represented as disk root access")
}

@MainActor
func checkFileDrawer(settings: PreferencesModel, favorites: FavoriteLocationsModel, root: URL, layoutOnly: Bool = false) async throws {
    func failure(_ detail: String) -> NSError {
        let responder = NSApp.keyWindow?.firstResponder.map { String(describing: type(of: $0)) } ?? "none"
        let focus = "active=\(NSApp.isActive) key=\(NSApp.keyWindow != nil) responder=\(responder)"
        return NSError(domain: "FileDrawerQA", code: 1, userInfo: [NSLocalizedDescriptionKey: "\(detail) (\(focus))"])
    }
    func require(_ value: Bool, _ detail: String) throws {
        if !value { throw failure(detail) }
    }
    func wait(_ detail: String, until condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while !condition() {
            if ContinuousClock.now >= deadline { throw failure(detail) }
            try await Task.sleep(for: .milliseconds(30))
        }
    }
    func views<T: NSView>(of type: T.Type, in view: NSView) -> [T] {
        if let match = view as? T { return [match] }
        return view.subviews.flatMap { views(of: type, in: $0) }
    }
    func widthGrip(in view: NSView) -> NSView? {
        if view.accessibilityIdentifier() == "drawer.widthGrip" { return view }
        return view.subviews.lazy.compactMap { widthGrip(in: $0) }.first
    }
    func docked(_ window: NSWindow, at position: FileDrawerPreferences.Position) -> Bool {
        guard let display = window.screen else { return false }
        let bounds = display.visibleFrame.insetBy(dx: 6, dy: 6)
        let frame = window.frame
        let x: CGFloat
        let y: CGFloat
        switch position {
        case .topLeft, .left, .bottomLeft: x = frame.minX - bounds.minX
        case .top, .bottom: x = frame.midX - bounds.midX
        case .topRight, .right, .bottomRight: x = frame.maxX - bounds.maxX
        }
        switch position {
        case .topLeft, .top, .topRight: y = frame.maxY - bounds.maxY
        case .left, .right: y = frame.midY - bounds.midY
        case .bottomLeft, .bottom, .bottomRight: y = frame.minY - bounds.minY
        }
        return abs(x) <= 1 && abs(y) <= 1 && bounds.insetBy(dx: -1, dy: -1).contains(frame)
    }

    let folder = root.appendingPathComponent("DrawerFixtures", isDirectory: true)
    let nested = folder.appendingPathComponent("Nested", isDirectory: true)
    try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
    let small = folder.appendingPathComponent("Notes.txt")
    let large = folder.appendingPathComponent("Large.txt")
    try Data("Native drawer fixture".utf8).write(to: small)
    try Data().write(to: large)
    let output = try FileHandle(forWritingTo: large)
    do {
        defer { try? output.close() }
        try output.truncate(atOffset: 50_000_001)
    }
    let fixtureHome = root.appendingPathComponent("DrawerHome", isDirectory: true)
    try FileManager.default.createDirectory(at: fixtureHome, withIntermediateDirectories: true)
    let home = fixtureHome.standardizedFileURL
    let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
    let project = downloads.appendingPathComponent("Project", isDirectory: true)
    try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
    let lastLocationKey = "fileDrawer.qa.lastLocation." + UUID().uuidString
    defer { UserDefaults.standard.removeObject(forKey: lastLocationKey) }
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    var reduceMotionOverride: Bool?
    let controller = FileDrawerController(settings: settings, favorites: favorites, placeHome: home, lastLocationKey: lastLocationKey,
                                          pasteboard: pasteboard,
                                          reduceMotion: { reduceMotionOverride ?? NSWorkspace.shared.accessibilityDisplayShouldReduceMotion })
    let model = controller.model
    controller.toggleFromShortcut()
    try require(!model.presented, "Disabled drawer was shown")
    if !layoutOnly { try await checkDrawerSettingsControls() }
    var prefs = settings.committedPreferences.fileDrawer
    if layoutOnly {
        try settings.rememberedFileAccess.rememberWriteDirectory(folder, expected: folder)
        prefs.enabled = true
        prefs.shortcut.isEnabled = false
        prefs.defaultDirectoryPath = folder.path
        if CommandLine.arguments.contains("--direct-drag") { prefs.position = .left }
        model.placesVisible = false
    }
    prefs.animation = .slide
    prefs.width = 1_000
    prefs.fitsDisplayWidth = false
    prefs.minimumWidth = 340
    prefs.maximumWidth = 590
    guard settings.setFileDrawer(prefs) else { throw failure(settings.lastError ?? "Could not persist fixture preferences") }
    controller.toggleFromShortcut()
    try await wait("Drawer did not appear") { model.window?.isVisible == true }
    guard let window = model.window, let screen = window.screen else { throw failure("No drawer screen") }
    func drawerKeyEvent(_ key: String, _ code: UInt16, _ flags: NSEvent.ModifierFlags = [.command],
                        in target: NSWindow? = nil, isARepeat: Bool = false) throws -> NSEvent {
        guard let target = target ?? model.window,
              let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
                  timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: target.windowNumber, context: nil,
                  characters: key, charactersIgnoringModifiers: key, isARepeat: isARepeat, keyCode: code) else {
            throw failure("Could not create drawer key event: " + key)
        }
        return event
    }
    func sendWindowKey(_ key: String, _ code: UInt16, _ flags: NSEvent.ModifierFlags = [.command], line: Int = #line) throws {
        guard let target = model.window else { throw failure("Missing drawer window for " + key) }
        let event = try drawerKeyEvent(key, code, flags)
        try require(target.performKeyEquivalent(with: event),
                    "Drawer did not handle \(key) at line \(line) (key window: \(target.isKeyWindow), presented: \(model.presented))")
    }
    func captureDrawer(_ mode: String) throws {
        guard let view = window.contentView else { throw failure("Drawer has no content") }
        view.layoutSubtreeIfNeeded()
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { throw failure("Drawer has no layout") }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        guard let data = bitmap.representation(using: .png, properties: [:]) else { throw failure("Could not encode drawer view") }
        try data.write(to: root.appendingPathComponent("drawer-" + mode + ".png"))
    }
    model.pinned = true
    if layoutOnly {
        defer { controller.panel?.close() }
        try await wait("Could not mount the isolated file list and search field") {
            guard let host = window.contentView, window.isKeyWindow, model.visibleEntries.count == 3, !model.busy,
                  let list = views(of: NSCollectionView.self, in: host).first, list.numberOfItems(inSection: 0) == 3,
                  window.firstResponder === list, !views(of: FileDrawerSearchOutlineView.self, in: host).isEmpty else { return false }
            return views(of: NSTextField.self, in: host).contains { $0.accessibilityIdentifier() == "drawer.filter" }
        }
        if CommandLine.arguments.contains("--row-drag-checks") {
            try await checkFileArrows()
            return
        }
        guard let host = window.contentView,
              let list = views(of: NSCollectionView.self, in: host).first,
              let field = views(of: NSTextField.self, in: host).first(where: { $0.accessibilityIdentifier() == "drawer.filter" }),
              let outline = views(of: FileDrawerSearchOutlineView.self, in: host).first,
              let movie = model.entries.first(where: { $0.name == "Large.txt" }) else { throw failure("Missing layout controls") }
        if CommandLine.arguments.contains("--direct-drag") {
            // Opt-in physical check. Use only this run's synthetic files.
            let delivery = root.appendingPathComponent("FileMint-Drop-Here", isDirectory: true)
            let image = folder.appendingPathComponent("Mountain.png")
            try FileManager.default.createDirectory(at: delivery, withIntermediateDirectories: false)
            try FileManager.default.copyItem(at: root.appendingPathComponent("Mountain.png"), to: image)
            try await wait("Direct drag rows unavailable") { list.numberOfItems(inSection: 0) == 4 && !model.busy }
            let original = try FileMoveItem.capture(small)
            let copy = delivery.appendingPathComponent(small.lastPathComponent)
            let moved = nested.appendingPathComponent(image.lastPathComponent)
            guard let owner = list.delegate as? FileDrawerBrowser.Coordinator else { throw failure("Missing drag source") }
            var active: (sequence: Int, names: [String])?
            var copied = false
            var movedInside = false
            var tracking = false
            let monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) { event in
                if event.window === window, event.type != .leftMouseDragged || !tracking {
                    tracking = event.type == .leftMouseDragged
                    let hit = host.hitTest(event.locationInWindow)?.isDescendant(of: list) == true
                    print("QA direct drag: \(event.type) list=\(hit) key=\(window.isKeyWindow) preparing=\(model.dragging)")
                    fflush(nil)
                }
                return event
            }
            defer { if let monitor { NSEvent.removeMonitor(monitor) } }
            owner.dragDidBegin = { sequence in
                active = (sequence, model.selectedEntries.map(\.name))
                print("QA direct drag began: count=\(model.selection.count) key=\(window.isKeyWindow)")
                fflush(nil)
            }
            owner.dragDidEnd = { sequence, operation, point in
                let outside = !window.frame.contains(point)
                print("QA direct drag ended: outside=\(outside) operation=\(operation.rawValue)")
                fflush(nil)
                guard active?.sequence == sequence else { return }
                if outside && operation == .copy && active?.names == ["Notes.txt"] { copied = true }
                if !outside && operation == .move && active?.names == ["Mountain.png"] { movedInside = true }
                active = nil
            }
            defer { owner.dragDidBegin = nil; owner.dragDidEnd = nil }
            print("READY direct drag: Notes.txt to Finder, Mountain.png to Nested")
            fflush(nil)
            for _ in 0..<900 where model.presented {
                if copied && movedInside && !model.dragging && !model.busy && FileManager.default.fileExists(atPath: copy.path) &&
                    FileManager.default.fileExists(atPath: moved.path) {
                    let delivered = try FileMoveItem.capture(copy)
                    try require(try FileMoveItem.capture(small) == original && delivered.inode != original.inode &&
                                Data(contentsOf: small) == Data(contentsOf: copy) &&
                                !FileManager.default.fileExists(atPath: image.path) &&
                                Data(contentsOf: moved) == Data(contentsOf: root.appendingPathComponent("Mountain.png")) &&
                                model.collection.items.isEmpty, "Direct drop changed the source or collection")
                    print("PASS direct drag: external copy and internal move")
                    return
                }
                try await Task.sleep(for: .milliseconds(200))
            }
            throw failure("Did not observe both direct drops")
        }
        model.selection = [movie.url]
        field.selectText(nil)
        guard let editor = field.currentEditor() as? NSTextView else { throw failure("No filter editor") }
        editor.insertText("Large", replacementRange: editor.selectedRange())
        try await wait("Typing did not narrow the listing") { model.visibleEntries.map(\.url) == [movie.url] }
        try await checkMinimumWidthAndFilter(field, outline, list, movie)
        return
    }
    try require(model.directory == nil && window.attachedSheet == nil &&
                settings.committedPreferences.fileDrawer.defaultDirectoryPath == nil,
                "Enabling an unconfigured drawer opened a directory or requested broad access")
    try await wait("Right edge was not docked at the constrained width") {
        abs(window.frame.width - min(screen.visibleFrame.width - 12, 590)) < 1 &&
        abs(window.frame.maxX - screen.visibleFrame.maxX) < 20 &&
        abs(window.frame.midY - screen.visibleFrame.midY) <= 1 &&
        window.frame.height < screen.visibleFrame.height
    }
    guard let container = window.contentView,
          let backdrop = views(of: NSVisualEffectView.self, in: container).first(where: {
              $0.blendingMode == .behindWindow && $0.material == .popover
          }) else {
        throw failure("Floating panel has no system backdrop")
    }
    let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
    try require(backdrop.isHidden == reduced && backdrop.alphaValue == 1, "Default panel material or transparency is incorrect")
    prefs = settings.committedPreferences.fileDrawer
    prefs.position = .left
    prefs.width = 0
    prefs.fitsDisplayHeight = false
    prefs.height = 511
    prefs.glass = false
    try require(settings.setFileDrawer(prefs), "Could not save left edge")
    try await wait("Left drawer did not apply its centered fixed height and minimum width") {
        abs(window.frame.width - min(screen.visibleFrame.width - 12, 340)) < 1 &&
        abs(window.frame.height - min(screen.visibleFrame.height - 12, 511)) <= 1 &&
        abs(window.frame.midY - screen.visibleFrame.midY) <= 1 &&
        abs(window.frame.minX - screen.visibleFrame.minX) < 20 && backdrop.isHidden
    }
    prefs = settings.committedPreferences.fileDrawer
    prefs.fitsDisplayHeight = true
    try require(settings.setFileDrawer(prefs), "Could not restore adaptive height")
    try await wait("Adaptive height did not restore independently of width") {
        let height = min(screen.visibleFrame.height - 12, min(1_100, max(480, (screen.visibleFrame.height * 0.72).rounded())))
        return abs(window.frame.height - height) <= 1 && abs(window.frame.midY - screen.visibleFrame.midY) <= 1 &&
            settings.committedPreferences.fileDrawer.height == 511 && !settings.committedPreferences.fileDrawer.fitsDisplayWidth
    }

    try await press("drawer.place.downloads")
    try await wait("First click did not request access to Downloads") { window.attachedSheet is NSOpenPanel }
    guard let firstPicker = window.attachedSheet as? NSOpenPanel else { throw failure("No Downloads picker") }
    try require(firstPicker.directoryURL?.standardizedFileURL.path == downloads.path, "Place picker targeted a different directory")
    firstPicker.cancel(nil)
    try await wait("Cancelling Downloads changed the listing") { !model.interacting && model.directory == nil }
    try settings.rememberedFileAccess.rememberWriteDirectory(downloads, expected: downloads)
    try sendWindowKey("1", 18)
    try await wait("Saved place access did not open Downloads itself") { model.directory?.path == downloads.path && model.activePlace == .downloads }

    let pendingDownload = downloads.appendingPathComponent("Unconfirmed 123.crdownload")
    let finishedDownload = downloads.appendingPathComponent("Download.txt")
    let downloadNotes = downloads.appendingPathComponent("Download Notes.txt")
    model.query = "download"
    try Data("Downloaded file".utf8).write(to: pendingDownload)
    try Data("Notes".utf8).write(to: downloadNotes)
    try await wait("Open Downloads did not discover the new temporary file") {
        !model.isSearching && Set(model.visibleEntries.map(\.url)) == [pendingDownload, downloadNotes]
    }
    model.selection = [downloadNotes]
    model.rename()
    try require(model.renamingEntry?.url == downloadNotes, "Could not start the inline rename during the download fixture")
    try await wait("Filter menu could interrupt an inline rename") {
        guard let menu = axElement("drawer.searchFilters"),
              menu.responds(to: NSSelectorFromString("isAccessibilityEnabled")) else { return false }
        return menu.value(forKey: "accessibilityEnabled") as? Bool == false
    }
    try FileManager.default.moveItem(at: pendingDownload, to: finishedDownload)
    try await Task.sleep(for: .milliseconds(300))
    try require(model.renamingEntry?.url == downloadNotes && model.visibleIndex(for: pendingDownload) != nil,
                "Automatic refresh interrupted an inline rename")
    model.cancelRename()
    try await wait("Open Downloads did not replace the temporary row with the finished file") {
        guard !model.isSearching, model.query == "download", model.selection == [downloadNotes],
              Set(model.visibleEntries.map(\.url)) == [finishedDownload, downloadNotes],
              let collection = views(of: NSCollectionView.self, in: container).first else { return false }
        return Set(collection.visibleItems().compactMap { $0.view.toolTip }) == ["Download.txt", "Download Notes.txt"]
    }
    func rowMenu(in list: NSCollectionView, at index: Int) throws -> (menu: NSMenu, point: NSPoint) {
        guard let window = list.window,
              let cell = list.item(at: IndexPath(item: index, section: 0)) else { throw failure("Missing context menu row") }
        let point = cell.view.convert(NSPoint(x: cell.view.bounds.midX, y: cell.view.bounds.midY), to: nil)
        guard let event = NSEvent.mouseEvent(with: .rightMouseDown, location: point, modifierFlags: [], timestamp: 0,
                                            windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1),
              let menu = list.menu(for: event) else { throw failure("Right-clicking a row did not show a menu") }
        let commands: [FileDrawerAction] = [.newFolderHere, .copyDirectoryPath, .findInFolder, .newFileHere]
        let section = menu.items.suffix(commands.count)
        try require(menu.items.dropLast(commands.count).last?.title == model.text("Current Folder", "当前目录")
                    && section.map(\.tag) == commands.map(\.rawValue) && section.allSatisfy(\.isEnabled),
                    "Right-clicking a row did not offer the current folder commands")
        try require(menu.item(withTag: FileDrawerAction.restore.rawValue)?.isEnabled == false,
                    "Put Back was offered without a Trash receipt")
        return (menu, point)
    }
    func checkNativeSelectionMenu() async throws {
        guard let list = views(of: NSCollectionView.self, in: container).first,
              let index = model.visibleIndex(for: downloadNotes) else { throw failure("Missing filtered download row") }
        let (menu, point) = try rowMenu(in: list, at: index)
        guard let add = menu.items.firstIndex(where: { $0.tag == FileDrawerAction.favorite.rawValue && $0.isEnabled }),
              let session = menu.items[add].representedObject as? FileDrawerActionSession,
              session.items.map(\.url) == [downloadNotes] else { throw failure("Menu did not capture the selected file") }
        let originalFavorites = favorites.catalog
        let probe = DrawerLocationsMenuProbe(title: menu.title)
        var writeFailure: Error?
        probe.onBegin = {
            do { try Data("replacement".utf8).write(to: downloadNotes, options: .atomic) }
            catch { writeFailure = error }
        }
        NotificationCenter.default.addObserver(probe, selector: #selector(DrawerLocationsMenuProbe.began(_:)),
                                               name: NSMenu.didBeginTrackingNotification, object: menu)
        defer { NotificationCenter.default.removeObserver(probe) }
        menu.popUp(positioning: nil, at: list.convert(point, from: nil), in: list)
        if let writeFailure { throw writeFailure }
        try require(probe.tracked && model.selection == [downloadNotes], "Context menu lost its captured selection during tracking")
        menu.performActionForItem(at: add)
        try await wait("Stale native menu action did not retire the replaced row") {
            model.selection.isEmpty && !model.busy && !model.isSearching
        }
        // Dispatch after the refresh too. An empty selection would otherwise favorite Downloads.
        menu.performActionForItem(at: add)
        let changes = pasteboard.changeCount
        menu.performActionForItem(at: menu.indexOfItem(withTag: FileDrawerAction.copyDirectoryPath.rawValue))
        try await Task.sleep(for: .milliseconds(250))
        try require(pasteboard.changeCount == changes, "A stale menu copied a directory path")
        try require(favorites.catalog == originalFavorites && !favorites.isBusy, "A stale menu added a different favorite")
    }
    try await checkNativeSelectionMenu()
    try FileManager.default.removeItem(at: finishedDownload)
    try FileManager.default.removeItem(at: downloadNotes)
    try await wait("Automatic refresh kept deleted download rows or their selection") {
        !model.isSearching && model.visibleEntries.isEmpty && model.selection.isEmpty
    }
    print("PASS drawer live directory refresh: temporary download renamed with filter and selection retained after inline editing")

    window.makeKeyAndOrderFront(nil)
    try await wait("Drawer did not regain keyboard focus after the download fixture") { window.isKeyWindow }
    func checkCollection() async throws {
        let folders = (1...3).map { downloads.appendingPathComponent("Source-\($0)", isDirectory: true) }
        let destination = downloads.appendingPathComponent("Delivery", isDirectory: true)
        let sources = zip(folders, ["Zulu.csv", "Alpha.txt", "Echo.md"]).map { $0.appendingPathComponent($1) }
        let changeCount = pasteboard.changeCount
        for folder in folders + [destination] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        }
        for (index, file) in sources.enumerated() { try Data([UInt8(index)]).write(to: file) }
        model.query = ""
        model.refresh()
        try await wait("New collection folders were not visible") {
            !model.busy && !model.isSearching && model.visibleIndex(for: destination) != nil
        }
        for (index, folder) in folders.enumerated() {
            model.navigate(folder)
            try await wait("Collection source did not open") {
                model.directory == folder && !model.busy && !model.isSearching && model.visibleEntries.count == 1
            }
            model.selection = [sources[index]]
            if index == 0 {
                model.copySelection(move: false)
                guard let list = views(of: NSCollectionView.self, in: container).first,
                      window.makeFirstResponder(list) else { throw failure("Missing collection keyboard target") }
                try await wait("Selection did not reach the native list") { list.selectionIndexPaths.count == 1 }
                try require(list.performKeyEquivalent(with: drawerKeyEvent("S", 1, [.command, .shift])),
                            "Collect shortcut did not reach the file list")
            } else {
                model.toggleActionPalette()
                guard let id = model.actionPalette?.id else { throw failure("No collection action session") }
                model.performPaletteAction(.collect, session: id)
            }
            try await wait("Could not collect an item across folders") {
                model.actionPalette == nil && model.collection.items.count == index + 1
            }
            model.up()
            try await wait("Could not return to Downloads with collection") {
                model.directory == downloads && !model.busy && !model.isSearching
            }
        }
        model.navigate(destination)
        try await wait("Collection controls missing at narrow width") {
            model.directory == destination && !model.busy && !model.isSearching &&
                axElement("drawer.collection.copy") != nil && axElement("drawer.collection.sort") != nil
        }
        try require(model.collection.items.map(\.id) == sources && model.transfer?.items.map(\.url) == [sources[0]],
                    "Collection replaced the separate paste batch or changed order")
        try await press("drawer.collection.toggle")
        try await wait("Collapsing the collection lost the batch") {
            !model.collectionExpanded && model.collection.items.count == 3
        }
        try await press("drawer.collection.toggle")
        try await wait("The collection did not expand again") { model.collectionExpanded }
        let directorySort = model.sort
        model.collectionSort = .kind
        try require(model.collection.items.map(\.id) == [sources[0], sources[2], sources[1]],
                    "Kind order did not use the captured extensions")
        model.collectionSort = .added
        try require(model.collection.items.map(\.id) == sources, "Could not restore collection addition order")
        let byName = [sources[1], sources[2], sources[0]]
        model.collectionSort = .name
        try require(model.collection.items.map(\.id) == byName && model.sort == directorySort &&
                    model.transfer?.items.map(\.url) == [sources[0]], "Collection sort changed the file list or paste batch")
        try captureDrawer("collection")
        guard let handle = views(of: FileDrawerCollectionSource.self, in: container).first,
              handle.bounds.width >= 20, handle.bounds.height >= 20, !handle.isHiddenOrHasHiddenAncestor,
              handle.acceptsFirstMouse(for: nil), !handle.mouseDownCanMoveWindow else {
            throw failure("Missing native collection drag handle")
        }
        guard let snapshot = await model.prepareCollectionDrag() else { throw failure("Could not authorize collection drag") }
        model.collectionSort = .added
        let writers = FileDrawerCollectionSource.dragItems(for: snapshot, at: .zero)
        try require(model.dragging && model.collection.items.map(\.id) == byName &&
                    writers.compactMap { $0.item as? URL } == byName,
                    "External copy drag lost the displayed order or allowed sorting mid-drag")
        model.dragging = false
        let last = sources[2]
        try Data([42]).write(to: last, options: .atomic)
        let stale = await model.prepareCollectionDrag()
        try require(stale == nil && !model.dragging && model.collection.items.count == 3,
                    "A replaced source was offered for export")
        model.copyCollectionHere()
        try await wait("Stale collection copy did not finish") { !model.busy && !model.writing && !model.isSearching }
        try require(try FileManager.default.contentsOfDirectory(atPath: destination.path).isEmpty &&
                    model.collection.items.map(\.id) == byName, "Failed preflight copied a subset or changed collection order")
        model.removeCollected(last)
        try await wait("Collection copy button did not re-enable after rejecting the stale batch") {
            guard model.collectionAvailable, model.collection.items.count == 2,
                  let button = axElement("drawer.collection.copy"),
                  button.responds(to: NSSelectorFromString("isAccessibilityEnabled")) else { return false }
            return button.value(forKey: "accessibilityEnabled") as? Bool == true
        }
        try await press("drawer.collection.copy")
        try await wait("Copy Here did not publish both valid entries") {
            !model.writing && !model.busy && model.collection.items.isEmpty && model.collection.sort == .added &&
                model.entries.count == 2
        }
        for (index, file) in sources.prefix(2).enumerated() {
            let copy = destination.appendingPathComponent(file.lastPathComponent)
            try require(try Data(contentsOf: copy) == Data([UInt8(index)]) && Data(contentsOf: file) == Data([UInt8(index)]),
                        "Collection copy did not preserve both versions")
        }
        try require(try Data(contentsOf: last) == Data([42]) && pasteboard.changeCount == changeCount,
                    "Collection changed a replacement or the clipboard")
        model.transfer = nil
        model.clipboardAvailable = false
        model.up()
        try await wait("Did not return from collection folder") { model.directory == downloads && !model.busy && !model.isSearching }
        print("PASS collection: three sources, native shortcut, kind/name/addition order, ordered drag writers, stale entry rejection and copy")
    }
    try await checkCollection()
    func checkCollectionDestinationGrants() async throws {
        let fm = FileManager.default
        let source = root.appendingPathComponent("Collected", isDirectory: true)
        let old = root.appendingPathComponent("Delivery-A", isDirectory: true)
        let replacement = root.appendingPathComponent("Delivery-B", isDirectory: true)
        for folder in [source, old, replacement] { try fm.createDirectory(at: folder, withIntermediateDirectories: false) }
        let original = source.appendingPathComponent("Document.txt")
        try Data([7, 9]).write(to: original, options: .withoutOverwriting)
        model.openFolder(source)
        try await wait("The independent collection source did not open") {
            !model.busy && !model.isSearching && model.visibleEntries.map(\.name) == ["Document.txt"]
        }
        let sourceID = model.visibleEntries[0].url
        model.selection = [sourceID]
        guard let session = model.captureActionSession() else { throw failure("Missing independent selection") }
        model.performContextAction(.collect, session: session, find: nil)
        try await wait("The independently picked source was not collected") { model.collection.items.map(\.id) == [sourceID] }

        func favorite(_ folder: URL) async throws -> FavoriteLocation {
            try await favorites.add([folder])
            guard let item = favorites.catalog.items.first(where: { $0.url.standardizedFileURL == folder.standardizedFileURL }) else {
                throw failure("Missing fixture favorite")
            }
            return item
        }
        func openFavorite(_ id: UUID, at folder: URL) async throws {
            model.goFavorite(id)
            try await wait("Could not open a destination using its favorite") {
                guard case .favorite(id, _) = model.location?.grant.source else { return false }
                return !model.busy && !model.isSearching && model.directory?.standardizedFileURL == folder.standardizedFileURL
            }
        }
        func checkRetired() async throws {
            model.copyCollectionHere()
            try await wait("The retired destination was retained") { !model.busy && !model.writing && model.location == nil }
            try require(try fm.contentsOfDirectory(atPath: old.path).isEmpty &&
                        fm.contentsOfDirectory(atPath: replacement.path).isEmpty &&
                        model.collection.items.map(\.id) == [sourceID], "An obsolete favorite accepted a copy or lost its source")
        }
        let item = try await favorite(old)
        try await openFavorite(item.id, at: old)
        try await favorites.relink(item, to: replacement)
        try await checkRetired()
        try await openFavorite(item.id, at: replacement)
        try await favorites.remove([item.id])
        try await checkRetired()

        // A separate picker grant to the same directory remains usable.
        let again = try await favorite(old)
        try await openFavorite(again.id, at: old)
        model.openFolder(old)
        try await wait("The picker grant did not supersede the favorite") {
            guard case .picked = model.location?.grant.source else { return false }
            return model.canBack && !model.busy && !model.isSearching
        }
        try await favorites.remove([again.id])
        try await wait("The obsolete favorite remained in navigation history") {
            !model.canBack && model.directory?.standardizedFileURL == old.standardizedFileURL && model.collectionAvailable
        }
        model.copyCollectionHere()
        try await wait("Retiring a favorite also retired the picker grant") {
            !model.busy && !model.writing && model.collection.items.isEmpty
        }
        try require(try Data(contentsOf: original) == Data([7, 9]) &&
                    Data(contentsOf: old.appendingPathComponent("Document.txt")) == Data([7, 9]),
                    "The independently authorized copy did not preserve the source")
        model.openPlace(.downloads)
        try await wait("Could not return after the favorite scenarios") {
            model.directory == downloads && !model.busy && !model.isSearching
        }
        print("PASS collection grants: relink, removal, history retirement and independent picker access")
    }
    try await checkCollectionDestinationGrants()
    model.navigate(project)
    try await wait("Could not open a child of Downloads") {
        model.directory?.path == project.path && model.activePlace == .downloads && !model.busy && !model.isSearching
    }
    window.makeKeyAndOrderFront(nil)
    try await wait("The drawer must be key before exercising Find in Folder") { window.isKeyWindow }
    try await press("drawer.find")
    try await wait("Search did not take focus before the location shortcut") { window.firstResponder is NSTextView }
    model.query = "previous query"
    try sendWindowKey("1", 18)
    try await wait("Command-1 from search did not return to Downloads and clear the filter") {
        model.directory?.path == downloads.path && model.query.isEmpty
    }
    try await wait("Narrow drawer did not return to the file browser") {
        !model.placesVisible && axElement("drawer.place.downloads") == nil && axElement("drawer.path.copy") != nil
    }
    try sendWindowKey("l", 37)
    try await wait("Command-L did not expand the narrow locations list") {
        model.placesVisible && axElement("drawer.place.downloads") != nil && axElement("drawer.path.copy") != nil
    }
    try require(axElement("drawer.places.switch") == nil && axElement("drawer.placeChooser.search") == nil,
                "Locations still displays a search command")
    try await press("drawer.places.add")
    try await wait("Add Folder did not offer a folder picker") { window.attachedSheet is NSOpenPanel }
    guard let addPicker = window.attachedSheet as? NSOpenPanel, addPicker.canChooseDirectories, !addPicker.canChooseFiles else {
        throw failure("Sidebar add did not restrict its picker to folders")
    }
    addPicker.cancel(nil)
    try await wait("Cancelling Add Folder did not leave the drawer ready") { !model.interacting }
    await model.addSidebarFolder(project)
    guard let favoriteID = favorites.catalog.items.first(where: { $0.url.path == project.path && $0.kind == .folder })?.id else {
        throw failure("Adding a sidebar folder did not persist it in Favorite Locations")
    }
    try await press("drawer.place.favorite." + favoriteID.uuidString)
    try await wait("Clicking a saved sidebar folder did not open it") { model.directory?.path == project.path && !model.busy }
    window.makeKeyAndOrderFront(nil)
    try await wait("Drawer did not regain keyboard focus after the Add Folder interaction") { window.isKeyWindow }
    try sendWindowKey("1", 18)
    try await wait("Window shortcut did not return to Downloads") { model.directory?.path == downloads.path && !model.busy }
    try require(!model.placesVisible, "Direct location shortcut expanded the collapsed sidebar")
    let locationsMenu = model.makePlacesMenu()
    let chinese = settings.preferences.language.resolved() == .chinese
    try require(Array(locationsMenu.items.prefix(12).map(\.title)) == FileDrawerPlace.allCases.map { $0.title(chinese) },
                "Go to Location menu omitted or reordered standard destinations")
    let probe = DrawerLocationsMenuProbe(title: locationsMenu.title)
    NotificationCenter.default.addObserver(probe, selector: #selector(DrawerLocationsMenuProbe.began(_:)),
                                           name: NSMenu.didBeginTrackingNotification, object: nil)
    defer { NotificationCenter.default.removeObserver(probe) }
    NSApp.postEvent(try drawerKeyEvent("\u{1b}", 53, []), atStart: true)
    try sendWindowKey("0", 29)
    try require(probe.tracked && !model.placesVisible && model.directory?.path == downloads.path,
                "Command-0 failed to track a native menu or changed the directory on cancellation")
    guard let favoriteIndex = locationsMenu.items.firstIndex(where: { $0.toolTip == project.path }) else {
        throw failure("Go to Location menu omitted the saved custom folder")
    }
    locationsMenu.performActionForItem(at: favoriteIndex)
    try await wait("Native menu could not navigate to the custom folder") { model.directory?.path == project.path && !model.busy }
    try FileManager.default.createDirectory(at: model.placeURL(.library), withIntermediateDirectories: true)
    guard let libraryIndex = locationsMenu.items.firstIndex(where: { $0.toolTip == model.placeURL(.library).path }) else {
        throw failure("Library entry missing from Go to Location")
    }
    locationsMenu.performActionForItem(at: libraryIndex)
    try await wait("Library menu action did not check its own folder grant") { window.attachedSheet is NSOpenPanel }
    guard let libraryPicker = window.attachedSheet as? NSOpenPanel else { throw failure("Library picker missing") }
    try require(libraryPicker.directoryURL?.standardizedFileURL.path == model.placeURL(.library).path,
                "Library menu action requested a different folder")
    libraryPicker.cancel(nil)
    try await wait("Cancelling location access did not preserve the current folder") { !model.interacting && model.directory?.path == project.path }
    try sendWindowKey("1", 18)
    try await wait("Could not return from location menu scenarios") { model.directory?.path == downloads.path && !model.busy }
    model.up()
    try await wait("Leaving a grant boundary did not request the parent") { window.attachedSheet is NSOpenPanel }
    guard let parentPicker = window.attachedSheet as? NSOpenPanel else { throw failure("No parent picker") }
    try require(parentPicker.directoryURL?.standardizedFileURL.path == home.path, "Parent picker targeted the wrong directory")
    parentPicker.cancel(nil)
    try await wait("Cancelling Parent Folder lost the current location") { !model.interacting && model.directory?.path == downloads.path }
    try settings.rememberedFileAccess.rememberWriteDirectory(home, expected: home)
    model.up()
    try await wait("Parent Folder did not open the separately authorized parent") { model.directory?.path == home.path && model.activePlace == .home }
    try await wait("Home did not list the synthetic Downloads folder") { model.visibleIndex(for: downloads) != nil }
    model.selection = [downloads]
    model.toggleActionPalette()
    guard let collecting = model.actionPalette else { throw failure("Missing folder collection action") }
    model.performPaletteAction(.collect, session: collecting.id)
    try await wait("Folder was not collected before grant removal") { model.collection.items.count == 1 }
    try require(settings.forgetDirectoryWriteAccess(path: home.path, legacy: false), "Could not forget the synthetic home grant")
    try await wait("Revoked place access still allowed browsing or collection use") {
        model.directory == nil && !model.canBack && model.collection.items.isEmpty
    }
    try require(settings.forgetDirectoryWriteAccess(path: downloads.path, legacy: false), "Could not forget the Downloads grant")
    try await checkFileDrawerRootAccess(settings: settings, folder: folder)
    try await wait("Saved drawer root did not show the expected listing") {
        Set(model.entries.map(\.name)) == ["Notes.txt", "Large.txt", "Nested"]
    }
    try captureDrawer("compact")
    var wide = settings.committedPreferences.fileDrawer
    let narrow = wide
    wide.width = 550
    try require(settings.setFileDrawer(wide), "Could not show the named sidebar")
    try await wait("Wide size change lost the user's collapsed sidebar state") {
        window.frame.width >= 500 && !model.placesVisible && axElement("drawer.place.downloads") == nil
    }
    try await press("drawer.places.toggle")
    try await wait("Named sidebar did not appear at normal width") {
        guard model.placesVisible, axElement("drawer.path.full") != nil, axElement("drawer.place.downloads") != nil,
              let list = views(of: NSCollectionView.self, in: container).first,
              list.numberOfItems(inSection: 0) > 0,
              let width = list.enclosingScrollView?.contentSize.width,
              let first = list.collectionViewLayout?.layoutAttributesForItem(at: IndexPath(item: 0, section: 0)) else { return false }
        return abs(first.size.width - width) <= 1
    }
    try captureDrawer("labeled")

    let accent = settings.preferenceBinding(\.accentColor)
    let originalAccent = accent.wrappedValue
    if let first = model.visibleEntries.first(where: \.isDirectory), let rowIndex = model.visibleIndex(for: first.url),
       let collection = views(of: NSCollectionView.self, in: container).first {
        let index = IndexPath(item: rowIndex, section: 0)
        model.selection = [first.url]
        try await wait("Drawer did not display the selected row") { collection.selectionIndexPaths == [index] }
        guard let row = collection.item(at: index), let icon = views(of: NSImageView.self, in: row.view).first,
              let originalGlyph = icon.image, let originalFill = row.view.layer?.backgroundColor else {
            throw failure("Selected drawer row has no folder glyph or fill")
        }
        accent.wrappedValue = originalAccent == .blue ? .purple : .blue
        try await wait("Changing the accent did not repaint the open drawer") {
            icon.image !== originalGlyph && row.view.layer?.backgroundColor != originalFill
        }
        try require(collection.item(at: index) === row && collection.selectionIndexPaths == [index] && model.selection == [first.url],
                    "Changing the accent replaced or deselected the active row")
        guard let changedGlyph = icon.image else { throw failure("Missing themed folder glyph") }
        func pixels(_ image: NSImage, appearance: NSAppearance.Name) -> [NSColor] {
            let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 36, pixelsHigh: 28, bitsPerSample: 8,
                samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            NSGraphicsContext.saveGraphicsState()
            defer { NSGraphicsContext.restoreGraphicsState() }
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
            NSAppearance(named: appearance)?.performAsCurrentDrawingAppearance {
                image.draw(in: NSRect(origin: .zero, size: image.size))
            }
            return [3, 24].compactMap { bitmap.colorAt(x: 8, y: $0) }
        }
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            let before = pixels(originalGlyph, appearance: appearance)
            let after = pixels(changedGlyph, appearance: appearance)
            try require(before.count == 2 && after.count == 2 && zip(before, after).allSatisfy {
                $0.0.alphaComponent > 0.5 && $0.1.alphaComponent > 0.5 && $0.0 != $0.1
            },
                        "The two folder layers did not repaint in \(appearance)")
        }
        accent.wrappedValue = originalAccent
    } else { throw failure("Missing drawer row for accent repaint") }

    // A pinned nonactivating panel can lose key status while test setup changes
    // settings. Establish the initial focus only at a new keyboard scenario.
    // Do not intervene in the responder transitions being exercised.
    func beginDrawerKeyboardScenario() async throws {
        guard !window.isKeyWindow else { return }
        guard window.isVisible, window.attachedSheet == nil, model.actionPalette == nil else {
            throw failure("Drawer cannot start an independent keyboard scenario")
        }
        window.makeKeyAndOrderFront(nil)
        try await wait("Could not make the fixture drawer key") { window.isKeyWindow }
    }
    // Activate actions through the drawer and through the actual Command-K menu fallback.
    func actionSearch() async throws -> (NSSearchField, NSTextView) {
        func input() -> NSSearchField? {
            views(of: NSSearchField.self, in: container).first { $0.accessibilityIdentifier() == "drawer.actionSearch" }
        }
        try await wait("Selection actions did not focus their search field") {
            model.actionPalette != nil && input()?.currentEditor() != nil
        }
        guard let field = input(), let editor = field.currentEditor() as? NSTextView, window.firstResponder === editor else {
            throw failure("Action search does not own the field editor")
        }
        return (field, editor)
    }
    func filterActions(_ input: NSSearchField, _ text: String) {
        input.stringValue = text
        input.delegate?.controlTextDidChange?(Notification(name: NSControl.textDidChangeNotification, object: input))
    }
    func actionKey(_ command: Selector, _ input: NSSearchField, _ editor: NSTextView) throws {
        try require(input.delegate?.control?(input, textView: editor, doCommandBy: command) == true,
                    "Action search did not handle its editing command")
    }
    model.selection = []
    try await beginDrawerKeyboardScenario()
    try sendWindowKey("k", 40)
    let (directoryField, directoryEditor) = try await actionSearch()
    try require(model.actionPalette?.items.isEmpty == true && axElement("drawer.action.newFolderHere") != nil
                && axElement("drawer.action.copyDirectoryPath") != nil, "Command-K did not show current-directory actions")
    filterActions(directoryField, "拷贝当前目录路径")
    try actionKey(#selector(NSResponder.insertNewline(_:)), directoryField, directoryEditor)
    try await wait("Directory action did not copy the current folder and restore focus") {
        model.actionPalette == nil && model.selection.isEmpty && window.firstResponder is NSCollectionView
            && pasteboard.string(forType: .string) == model.directory?.path
    }
    try sendWindowKey("k", 40)
    let (findField, findEditor) = try await actionSearch()
    filterActions(findField, "筛选当前目录")
    try await wait("Find action did not become the only directory match") {
        axElement("drawer.action.findInFolder") != nil && axElement("drawer.action.newFolderHere") == nil
    }
    try actionKey(#selector(NSResponder.insertNewline(_:)), findField, findEditor)
    do {
        try await wait("Find from the directory actions did not focus the folder filter") {
            model.actionPalette == nil && views(of: NSTextField.self, in: container).contains {
                $0.accessibilityIdentifier() == "drawer.filter" && $0.currentEditor() != nil && $0.currentEditor() === window.firstResponder
            }
        }
    } catch {
        let field = views(of: NSTextField.self, in: container).first { $0.accessibilityIdentifier() == "drawer.filter" }
        let responder = window.firstResponder.map { String(describing: type(of: $0)) } ?? "none"
        throw failure("Find focus: key=\(window.isKeyWindow) active=\(NSApp.isActive) responder=\(responder) "
                      + "palette=\(model.actionPalette != nil) returnToSearch=\(model.actionReturnsToSearch) "
                      + "enabled=\(field?.isEnabled == true) busy=\(model.busy) sheet=\(window.attachedSheet != nil)")
    }
    window.sendEvent(try drawerKeyEvent("\u{1b}", 53, []))
    try await wait("Escape from the directory filter did not return to the files") { window.firstResponder is NSCollectionView }
    guard let targetFolder = model.entries.first(where: { $0.name == "Nested" }),
          let targetFile = model.entries.first(where: { $0.name == "Notes.txt" }),
          let secondFile = model.entries.first(where: { $0.name == "Large.txt" }),
          let key = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [.command], timestamp: 0,
                                     windowNumber: window.windowNumber, context: nil, characters: "k",
                                     charactersIgnoringModifiers: "k", isARepeat: false, keyCode: 40) else {
        throw failure("Missing action fixtures")
    }
    model.selection = [targetFolder.url]
    try require(FileDrawerController.handleFavoriteMenuKey(key), "File menu did not dispatch its key to the active drawer")
    var (actionField, actionEditor) = try await actionSearch()
    try require(axElement("drawer.action.newFileHere") == nil && axElement("drawer.action.copyDirectoryPath") == nil,
                "The selected-folder palette mixed in current-folder actions")
    try captureDrawer("actions")
    filterActions(actionField, "no-such-action")
    try await wait("Missing empty action state") { axElement("drawer.noMatchingActions") != nil }
    try actionKey(#selector(NSResponder.insertNewline(_:)), actionField, actionEditor)
    try require(model.actionPalette != nil, "Return activated a hidden action")
    filterActions(actionField, "模板")
    try await wait("Action search did not filter to template creation") {
        axElement("drawer.action.newFileInFolder") != nil && axElement("drawer.action.open") == nil
    }
    filterActions(actionField, "")
    try actionKey(#selector(NSResponder.moveDown(_:)), actionField, actionEditor)
    try actionKey(#selector(NSResponder.moveDown(_:)), actionField, actionEditor)
    try actionKey(#selector(NSResponder.insertNewline(_:)), actionField, actionEditor)
    let creationController = CustomFileSavePanelController.shared
    try await wait("Folder action did not open a template draft targeting the selected child") {
        guard let draft = creationController.externalWindow, draft.isVisible, let view = draft.contentView else { return false }
        return model.actionPalette == nil && views(of: NSPopUpButton.self, in: view).contains { $0.toolTip == targetFolder.url.path }
    }
    creationController.externalWindow?.close()
    try await wait("Cancelling the folder draft lost the original drawer") {
        model.directory == targetFolder.url.deletingLastPathComponent() && !model.busy && model.draftWindow == nil
    }
    try require(try FileManager.default.contentsOfDirectory(atPath: targetFolder.url.path).isEmpty,
                "Opening a folder's creation action wrote a file")
    guard let folderList = views(of: NSCollectionView.self, in: container).first,
          let folderIndex = model.visibleIndex(for: targetFolder.url) else { throw failure("Missing folder for New File") }
    let folderMenu = try rowMenu(in: folderList, at: folderIndex).menu
    try require(folderMenu.item(withTag: FileDrawerAction.newFileInFolder.rawValue)?.isEnabled == true,
                "The selected folder lost its template creation command")
    folderMenu.performActionForItem(at: folderMenu.indexOfItem(withTag: FileDrawerAction.newFileHere.rawValue))
    try await wait("New File targeted the clicked folder instead of its displayed parent") {
        guard let draft = creationController.externalWindow, draft.isVisible, let view = draft.contentView else { return false }
        return model.selection == [targetFolder.url] && views(of: NSPopUpButton.self, in: view).contains {
            $0.toolTip == targetFolder.url.deletingLastPathComponent().path
        }
    }
    creationController.externalWindow?.close()
    try await wait("Cancelling New File did not return to the drawer") { model.draftWindow == nil && !model.busy }
    model.selection = [targetFolder.url]
    window.makeKeyAndOrderFront(nil)
    try await wait("Could not focus the drawer after cancelling the template draft") { window.isKeyWindow }
    try sendWindowKey("k", 40)
    _ = try await actionSearch()
    try sendWindowKey("o", 31)
    try await wait("The action panel's Open shortcut did not enter its selected folder") {
        model.actionPalette == nil && model.directory == targetFolder.url && !model.busy
    }
    model.up()
    try await wait("Could not return from the action panel's Open command") {
        model.directory?.path == targetFolder.url.deletingLastPathComponent().path && !model.busy
    }
    try await checkDrawerApplicationPicker()
    model.selection = [targetFile.url, secondFile.url]
    try await press("drawer.actions")
    (actionField, actionEditor) = try await actionSearch()
    try require(axElement("drawer.action.rename") == nil && axElement("drawer.action.newFileInFolder") == nil,
                "Multi-selection offered a single-item action")
    try actionKey(#selector(NSResponder.cancelOperation(_:)), actionField, actionEditor)
    try await wait("Escape dismissed the drawer or lost the selection") {
        model.actionPalette == nil && model.presented && window.firstResponder is NSCollectionView
            && model.selection == [targetFile.url, secondFile.url]
    }
    try sendWindowKey("k", 40)
    (actionField, actionEditor) = try await actionSearch()
    filterActions(actionField, "拷贝路径")
    try actionKey(#selector(NSResponder.insertNewline(_:)), actionField, actionEditor)
    let pair = Set([targetFile.url, secondFile.url])
    let expectedPaths = model.visibleEntries.filter { pair.contains($0.url) }.map(\.url.path).joined(separator: "\n")
    try await wait("Batch copy did not retain both selected paths") {
        model.actionPalette == nil && model.selection == pair && window.firstResponder is NSCollectionView
            && pasteboard.string(forType: .string) == expectedPaths
    }
    let notes = try Data(contentsOf: targetFile.url)
    let movedNote = targetFolder.url.appendingPathComponent(targetFile.name)
    let movedLarge = targetFolder.url.appendingPathComponent(secondFile.name)
    model.query = ".txt"
    try await wait("Move fixture did not filter the destination out of the source listing") {
        !model.isSearching && model.selection == pair && model.visibleEntries.count == 2
    }
    func openMovePage() async throws -> (NSSearchField, NSTextView) {
        try sendWindowKey("k", 40)
        let (field, editor) = try await actionSearch()
        filterActions(field, "归档")
        try actionKey(#selector(NSResponder.insertNewline(_:)), field, editor)
        func destinationSearch() -> NSSearchField? {
            views(of: NSSearchField.self, in: container).first { $0.accessibilityIdentifier() == "drawer.moveSearch" }
        }
        try await wait("Move page did not focus its destination field") {
            model.moveDestinationList?.folders.map(\.url) == [targetFolder.url] &&
                destinationSearch()?.currentEditor() === window.firstResponder
        }
        guard let field = destinationSearch(), let editor = field.currentEditor() as? NSTextView else {
            throw failure("Missing destination search control")
        }
        return (field, editor)
    }
    let (cancelMoveField, cancelMoveEditor) = try await openMovePage()
    try actionKey(#selector(NSResponder.cancelOperation(_:)), cancelMoveField, cancelMoveEditor)
    try await wait("Cancelling Move did not preserve the two selected source files and filter") {
        model.actionPalette == nil && model.selection == pair && model.query == ".txt" && window.firstResponder is NSCollectionView
    }
    try require(try Data(contentsOf: targetFile.url) == notes && FileManager.default.fileExists(atPath: secondFile.url.path) &&
                !FileManager.default.fileExists(atPath: movedNote.path) && !FileManager.default.fileExists(atPath: movedLarge.path),
                "Cancelling Move changed the source or target")
    let collision = Data("keep existing file".utf8)
    try collision.write(to: movedNote, options: .withoutOverwriting)
    let (moveField, moveEditor) = try await openMovePage()
    try actionKey(#selector(NSResponder.insertNewline(_:)), moveField, moveEditor)
    try await wait("A same-name destination did not offer a retry with the original selection") {
        !model.busy && model.moveDestinationList?.error == model.errorText(FileMoveError.destinationExists) && model.selection == pair
    }
    try require(try Data(contentsOf: movedNote) == collision && Data(contentsOf: targetFile.url) == notes
                && FileManager.default.fileExists(atPath: secondFile.url.path) && !FileManager.default.fileExists(atPath: movedLarge.path),
                "A conflicting batch moved a file before preflight or overwrote the destination")
    try FileManager.default.removeItem(at: movedNote)
    try actionKey(#selector(NSResponder.insertNewline(_:)), moveField, moveEditor)
    do {
        try await wait("Both files did not move to the chosen folder and restore the source list") {
            !model.busy && !model.isSearching && model.moveDestinationList == nil && model.actionPalette == nil
                && model.directory == targetFolder.url.deletingLastPathComponent() && model.query == ".txt"
                && model.selection.isEmpty && model.visibleEntries.isEmpty && model.message?.contains(targetFolder.name) == true
                && window.firstResponder is NSCollectionView
        }
    } catch {
        throw failure("Move completion: busy=\(model.busy) searching=\(model.isSearching) palette=\(model.actionPalette != nil) "
                      + "query=\(model.query) selected=\(model.selection.count) rows=\(model.visibleEntries.count) "
                      + "feedback=\(model.message ?? "nil") key=\(window.isKeyWindow) responder=\(String(describing: type(of: window.firstResponder)))")
    }
    try require(try Data(contentsOf: movedNote) == notes
                && movedLarge.resourceValues(forKeys: [.fileSizeKey]).fileSize == 50_000_001
                && !FileManager.default.fileExists(atPath: targetFile.url.path) && !FileManager.default.fileExists(atPath: secondFile.url.path),
                "Confirmed batch move did not retain destination contents and remove the source paths")
    model.navigate(targetFolder.url)
    try await wait("Moved files did not appear inside the destination") {
        model.directory == targetFolder.url && !model.busy && Set(model.visibleEntries.map(\.url)) == Set([movedNote, movedLarge])
    }
    try FileManager.default.moveItem(at: movedNote, to: targetFile.url)
    try FileManager.default.moveItem(at: movedLarge, to: secondFile.url)
    model.up()
    try await wait("Could not restore the isolated move fixtures") {
        model.directory == targetFolder.url.deletingLastPathComponent() && !model.busy
            && model.entries.contains { $0.isSameItem(as: targetFile) }
    }
    print("PASS drawer palette: current folder and selected paths, destination focus, Escape, collision retry and two-file move")
    fflush(nil)
    try await checkContinuousPreview()
    model.selection = [targetFile.url]
    try sendWindowKey("k", 40)
    (actionField, actionEditor) = try await actionSearch()
    let retained = folder.appendingPathComponent(".original-for-action-check")
    try FileManager.default.moveItem(at: targetFile.url, to: retained)
    try Data("replacement".utf8).write(to: targetFile.url, options: .withoutOverwriting)
    filterActions(actionField, "重命名")
    try await wait("Rename query did not narrow the already-captured action palette") {
        axElement("drawer.action.rename") != nil && axElement("drawer.action.copyPaths") == nil
    }
    try actionKey(#selector(NSResponder.insertNewline(_:)), actionField, actionEditor)
    do {
        try await wait("A stale action did not refresh the listing and reject its captured file") {
            model.actionPalette == nil && !model.busy && model.renamingEntry == nil && model.selection.isEmpty &&
                model.message == model.errorText(FileMoveError.sourceChanged)
        }
    } catch {
        throw failure("Stale action: presented=\(model.presented) busy=\(model.busy) palette=\(model.actionPalette != nil) "
                       + "renaming=\(model.renamingEntry != nil) selected=\(model.selection.count) message=\(model.message ?? "nil")")
    }
    try require(try Data(contentsOf: targetFile.url) == Data("replacement".utf8)
        && Data(contentsOf: retained) == notes, "A stale action altered the original or its replacement")
    try FileManager.default.removeItem(at: targetFile.url)
    try FileManager.default.moveItem(at: retained, to: targetFile.url)
    model.refresh()
    try await wait("Action fixtures did not refresh") {
        !model.busy && !model.isSearching && model.visibleEntries.contains { $0.isSameItem(as: targetFile) }
    }

    func trashConfirmation() async throws -> NSWindow {
        try await wait("Trash confirmation did not become the key sheet") { window.attachedSheet?.isKeyWindow == true }
        guard let sheet = window.attachedSheet, let content = sheet.contentView,
              let confirm = views(of: NSButton.self, in: content).first(where: {
                  $0.title == model.text("Move to Trash", "移到废纸篓")
              }) else { throw failure("Missing Trash confirmation button") }
        try require(confirm.cell === sheet.defaultButtonCell, "Move to Trash was not the default button")
        try require(sheet.firstResponder !== confirm, "Move to Trash took control focus when the sheet opened")
        return sheet
    }
    guard let fileList = views(of: NSCollectionView.self, in: container).first else {
        throw failure("Missing the file list for Command-Delete")
    }
    model.selection = [targetFile.url]
    window.makeKeyAndOrderFront(nil)
    try require(window.makeFirstResponder(fileList), "Could not focus the file list for Command-Delete")
    try await wait("The file list did not regain focus for Command-Delete") {
        window.isKeyWindow && window.firstResponder === fileList
    }
    try sendWindowKey("\u{7f}", 51)
    let directTrashSheet = try await trashConfirmation()
    NSApp.postEvent(try drawerKeyEvent("\u{1b}", 53, [], in: directTrashSheet), atStart: false)
    try await wait("Escape did not cancel Trash and return to the selected file") {
        window.attachedSheet == nil && !model.interacting && window.isKeyWindow && window.firstResponder === fileList
            && model.selection == [targetFile.url]
    }
    try require(try Data(contentsOf: targetFile.url) == notes, "Cancelling Trash changed the selected file")

    try sendWindowKey("k", 40)
    let (trashSearch, _) = try await actionSearch()
    filterActions(trashSearch, "移到废纸篓")
    try await wait("Trash did not match the action search") {
        axElement("drawer.action.trash") != nil && axElement("drawer.action.copyPaths") == nil
    }
    window.sendEvent(try drawerKeyEvent("\r", 36, []))
    let paletteTrashSheet = try await trashConfirmation()
    try require(model.actionPalette == nil && (try Data(contentsOf: targetFile.url)) == notes,
                "Running the palette action skipped the Trash confirmation")
    // Replace the captured file after opening the sheet so the real write rejects it before calling system Trash.
    let replacement = Data("replacement before Trash confirmation".utf8)
    try FileManager.default.moveItem(at: targetFile.url, to: retained)
    try replacement.write(to: targetFile.url, options: .withoutOverwriting)
    NSApp.postEvent(try drawerKeyEvent("\r", 36, [], in: paletteTrashSheet, isARepeat: true), atStart: false)
    try await Task.sleep(for: .milliseconds(120))
    try require(window.attachedSheet === paletteTrashSheet && model.interacting, "A repeated Return confirmed Trash")
    NSApp.postEvent(try drawerKeyEvent("\r", 36, [], in: paletteTrashSheet), atStart: false)
    let rejectedTrash = model.text("Completed 0/1. ", "已完成 0/1 项。") + model.errorText(FileMoveError.sourceChanged)
    try await wait("Return did not confirm Trash through the existing identity check") {
        window.attachedSheet == nil && !model.interacting && !model.busy && !model.isSearching &&
            model.message == rejectedTrash && model.selection.isEmpty
    }
    try require(try Data(contentsOf: targetFile.url) == replacement && Data(contentsOf: retained) == notes,
                "Confirming Trash changed the replacement or the original")
    try FileManager.default.removeItem(at: targetFile.url)
    try FileManager.default.moveItem(at: retained, to: targetFile.url)
    model.refresh()
    try await wait("Trash fixture did not refresh") { !model.busy && model.entries.contains { $0.isSameItem(as: targetFile) } }
    print("PASS drawer Trash keyboard: native sheet focus from both routes, Escape, fresh Return and stale-file protection")
    fflush(nil)

    // Exercise the picker with the QA bundle itself as an explicitly configured app.
    // Native document delivery is checked separately with the signed Open With receiver.
    func checkDrawerApplicationPicker() async throws {
        let previous = settings.committedPreferences.openWith
        let fixtureApp = try OpenWithApplicationAccess.capture(Bundle.main.bundleURL)
        settings.preferences.openWith.add(fixtureApp)
        try require(settings.save(), "Could not configure the fixture application")
        model.selection = [targetFile.url, targetFolder.url]

        func enterApps() async throws -> (NSSearchField, NSTextView) {
            let (input, editor) = try await actionSearch()
            filterActions(input, "open with")
            try actionKey(#selector(NSResponder.insertNewline(_:)), input, editor)
            func search() -> NSSearchField? {
                views(of: NSSearchField.self, in: container).first { $0.accessibilityIdentifier() == "drawer.openWithSearch" }
            }
            try await wait("Open With did not focus its app search or include the configured candidate") {
                model.applicationList?.candidates?.contains { $0.name == fixtureApp.name } == true &&
                    search()?.currentEditor() != nil && search()?.currentEditor() === window.firstResponder
            }
            guard let search = search(), let editor = search.currentEditor() as? NSTextView else {
                throw failure("Open With search has no native field editor")
            }
            return (search, editor)
        }

        try await beginDrawerKeyboardScenario()
        try sendWindowKey("k", 40)
        var (appField, appEditor) = try await enterApps()
        try captureDrawer("open-with")
        try sendWindowKey("o", 31)
        try require(model.applicationList != nil && model.selection == [targetFile.url, targetFolder.url],
                    "An action shortcut dispatched a previous-page command")
        filterActions(appField, "no-matching-fixture-app")
        try await wait("App filtering did not show the empty state") { axElement("drawer.openWithEmpty") != nil }
        try actionKey(#selector(NSResponder.insertNewline(_:)), appField, appEditor)
        try require(window.attachedSheet == nil, "Unmatched app query activated an unintended choice")
        try actionKey(#selector(NSResponder.moveDown(_:)), appField, appEditor)
        try actionKey(#selector(NSResponder.insertNewline(_:)), appField, appEditor)
        try await wait("Other Application did not show a native picker") { window.attachedSheet is NSOpenPanel }
        guard let picker = window.attachedSheet as? NSOpenPanel, picker.allowedContentTypes.contains(.applicationBundle),
              !picker.canChooseDirectories && !picker.allowsMultipleSelection else {
            throw failure("Other Application picker did not restrict its choice to one app")
        }
        picker.cancel(nil)
        try await wait("Cancelling Other Application lost the current app query") {
            window.attachedSheet == nil && model.applicationList != nil && !model.interacting &&
                appField.stringValue == "no-matching-fixture-app"
        }
        guard window.makeFirstResponder(appField), let returnedEditor = appField.currentEditor() as? NSTextView else {
            throw failure("App search was unavailable after cancelling the picker")
        }
        try actionKey(#selector(NSResponder.cancelOperation(_:)), appField, returnedEditor)
        _ = try await actionSearch()
        try require(model.applicationList == nil && model.actionPalette != nil, "Escape did not return from apps to actions")

        (appField, appEditor) = try await enterApps()
        filterActions(appField, fixtureApp.name)
        try await wait("App name filter hid the known application") { axElement("drawer.openWithCandidate") != nil }
        guard let page = model.applicationList, let app = page.candidates?.first(where: { $0.name == fixtureApp.name }) else {
            throw failure("Missing configured application on reopened picker")
        }
        model.selection = [targetFile.url]
        try require(model.applicationList == nil && model.actionPalette == nil, "Selecting a different item retained stale applications")
        model.openWithApplication(app, page: page.id)
        try require(!FileOperationCoordinator.shared.isBusy && model.applicationList == nil, "Obsolete app row started an open")
        settings.preferences.openWith = previous
        try require(settings.save(), "Could not restore the fixture app registry")
    }
    guard let narrowList = views(of: NSCollectionView.self, in: container).first,
          let sidebarFileWidth = narrowList.enclosingScrollView?.contentSize.width else { throw failure("No sized file list") }
    try sendWindowKey("l", 37)
    try await wait("Hiding the wide sidebar did not reclaim its width for files") {
        guard !model.placesVisible, axElement("drawer.place.downloads") == nil, axElement("drawer.path.copy") != nil,
              let list = views(of: NSCollectionView.self, in: container).first,
              let width = list.enclosingScrollView?.contentSize.width else { return false }
        return width > sidebarFileWidth + 80
    }
    try require(settings.setFileDrawer(narrow), "Could not restore compact sidebar")
    guard let nestedEntry = model.entries.first(where: { $0.name == "Nested" }) else { throw failure("Missing subdirectory") }
    model.navigate(nestedEntry.url)
    try await wait("Nested directory did not open") { model.directory == nestedEntry.url && model.canUp }
    // The drawer is entered through the browser, then its New File action
    // hands this exact child directory to the ordinary native creation panel.
    model.pinned = false
    window.makeKeyAndOrderFront(nil)
    try await wait("Unpinned drawer could not take focus before New File") { window.isKeyWindow }
    let originalRoot = try FileManager.default.contentsOfDirectory(atPath: root.path).sorted()
    let originalParent = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
    try await press("drawer.find")
    try await wait("Search could not take focus before window commands") { window.firstResponder is NSTextView }
    try sendWindowKey("P", 35, [.command, .shift])
    try require(model.pinned, "Pin shortcut failed from the search field")
    try sendWindowKey("P", 35, [.command, .shift])
    try sendWindowKey("n", 45)
    guard let draft = CustomFileSavePanelController.shared.externalWindow, draft.isVisible,
          let content = draft.contentView,
          let destination = views(of: NSPopUpButton.self, in: content).first(where: {
              $0.toolTip == nestedEntry.url.path
          }),
          destination.selectedItem != nil,
          let name = views(of: NSTextField.self, in: content).first(where: { $0.isEditable && !($0 is NSComboBox) }),
          let editor = views(of: NSTextView.self, in: content).first(where: { $0.isEditable && !$0.isFieldEditor }),
          let create = views(of: NSButton.self, in: content).first(where: {
              $0.action == NSSelectorFromString("createRequestedFile:")
          }) else { throw failure("New File did not open the native draft at the selected subfolder") }
    try await wait("Creation did not finish validating the destination") { create.isEnabled }
    controller.toggleFromShortcut()
    try require(window.isVisible && model.presented && draft.isVisible, "Draft focus or shortcut dismissed the unpinned drawer")
    let filename = "from-file-drawer.txt"
    let expectedContent = "Drawer-created text · 原生创建验收"
    try require(draft.makeFirstResponder(editor) && draft.firstResponder === editor, "The draft editor did not take focus")
    name.stringValue = filename
    let contentRange = NSRange(location: 0, length: (editor.string as NSString).length)
    guard let storage = editor.textStorage, editor.shouldChangeText(in: contentRange, replacementString: expectedContent) else {
        throw failure("The draft editor declined the test edit")
    }
    storage.replaceCharacters(in: contentRange, with: expectedContent)
    editor.didChangeText()
    try require(editor.string == expectedContent, "Draft text could not be entered")
    try require(try FileManager.default.contentsOfDirectory(atPath: nestedEntry.url.path).isEmpty,
                "Presentation or editing wrote a file")
    // Exercise writing and return to the drawer. Finder reveal is covered separately.
    let completion = creationController.completeCreation
    creationController.completeCreation = { _, _, _ in }
    create.performClick(nil)
    creationController.completeCreation = completion
    try await wait("Create did not finish or open the file list again") {
        !draft.isVisible && !model.busy && model.entries.map(\.name) == [filename]
    }
    let saved = nestedEntry.url.appendingPathComponent(filename)
    try require(try Data(contentsOf: saved) == Data(expectedContent.utf8), "Created bytes differ from draft content")
    try require(try FileManager.default.contentsOfDirectory(atPath: root.path).sorted() == originalRoot,
                "Create changed the configured default folder")
    try require(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() == originalParent,
                "Create changed the parent of the selected folder")

    func renameField() -> NSTextField? {
        guard let content = window.contentView else { return nil }
        return views(of: NSTextField.self, in: content).first { $0.accessibilityIdentifier() == "drawer.renameField" }
    }
    func startRename() async throws -> (NSTextField, NSTextView) {
        model.rename()
        try await wait("Filename did not become editable in its cell") {
            window.attachedSheet == nil && renameField()?.currentEditor() is NSTextView
        }
        guard let field = renameField(), let editor = field.currentEditor() as? NSTextView,
              window.firstResponder === editor else { throw failure("Inline filename editor did not own keyboard focus") }
        return (field, editor)
    }
    func sendRenameCommand(_ command: Selector, field: NSTextField, editor: NSTextView) throws {
        try require(field.delegate?.control?(field, textView: editor, doCommandBy: command) == true,
                    "Inline editor did not handle its editing command")
    }
    guard let originalEntry = model.entries.first(where: { $0.name == filename }) else { throw failure("Created row missing") }
    model.selection = [originalEntry.url]
    let (cancelField, cancelEditor) = try await startRename()
    try require(cancelEditor.selectedRange() == NSRange(location: 0, length: ("from-file-drawer" as NSString).length),
                "Rename selected the extension along with the basename")
    controller.toggleFromShortcut()
    try require(window.isVisible && window.firstResponder === cancelEditor, "Global shortcut interrupted rename")
    try sendWindowKey("n", 45)
    try sendWindowKey("w", 13)
    try require(!CustomFileSavePanelController.shared.hasActiveDraft && model.presented && window.firstResponder === cancelEditor,
                "A window or application command interrupted inline rename")
    let beforeMove = settings.committedPreferences.fileDrawer
    let pinnedBeforeMove = model.pinned
    var move = beforeMove
    move.position = .bottomRight
    try require(settings.setFileDrawer(move), "Could not choose a new position during rename")
    move.position = .top
    try require(settings.setFileDrawer(move), "Could not change the pending position during rename")
    try await Task.sleep(for: .milliseconds(120))
    try require(docked(window, at: beforeMove.position) && window.firstResponder === cancelEditor,
                "Position changed before the active field editor finished")
    cancelEditor.insertText("discard", replacementRange: cancelEditor.selectedRange())
    try sendRenameCommand(#selector(NSResponder.cancelOperation(_:)), field: cancelField, editor: cancelEditor)
    try await wait("Cancelling rename closed or blocked the drawer") { window.isVisible && renameField() == nil && !model.interacting }
    try await wait("The open drawer did not apply the latest position after rename") {
        controller.panel === window && docked(window, at: .top) && model.selection == [originalEntry.url] &&
            model.directory == nestedEntry.url && model.pinned == pinnedBeforeMove
    }
    try require(settings.setFileDrawer(beforeMove), "Could not restore the previous fixture position")
    try await wait("The drawer did not restore the previous fixture position") { docked(window, at: beforeMove.position) }
    try require(try Data(contentsOf: saved) == Data(expectedContent.utf8), "Cancelled inline rename changed the file")

    let occupied = nestedEntry.url.appendingPathComponent("occupied.txt")
    let occupiedBytes = Data("keep".utf8)
    try occupiedBytes.write(to: occupied, options: .withoutOverwriting)
    let (submitField, submitEditor) = try await startRename()
    submitEditor.insertText("occupied.txt", replacementRange: NSRange(location: 0, length: (submitEditor.string as NSString).length))
    try sendRenameCommand(#selector(NSResponder.insertNewline(_:)), field: submitField, editor: submitEditor)
    try await wait("Collision did not restore the inline editor") {
        !model.busy && model.message != nil && model.interacting && submitEditor.isEditable
    }
    try require(submitEditor.string == "occupied.txt" && window.firstResponder === submitEditor &&
                (try Data(contentsOf: occupied)) == occupiedBytes && (try Data(contentsOf: saved)) == Data(expectedContent.utf8),
                "Rename collision lost the draft, the source, or the occupied file")
    let renamed = nestedEntry.url.appendingPathComponent("renamed-note.txt")
    submitEditor.insertText(renamed.lastPathComponent, replacementRange: NSRange(location: 0, length: (submitEditor.string as NSString).length))
    try require(submitEditor.string == renamed.lastPathComponent, "Could not replace the colliding name in the editor")
    try sendRenameCommand(#selector(NSResponder.insertNewline(_:)), field: submitField, editor: submitEditor)
    try await wait("Inline rename did not refresh and select the renamed file") {
        !model.busy && !model.interacting && model.selection == [renamed] && renameField() == nil
    }
    guard let created = model.selectedEntries.first else { throw failure("Renamed row is missing") }
    try require(try Data(contentsOf: renamed) == Data(expectedContent.utf8) && !FileManager.default.fileExists(atPath: saved.path),
                "Committed inline rename changed file bytes or left its original name")
    guard let stale = model.entries.first(where: { $0.url == occupied }) else { throw failure("No source for stale rename") }
    model.selection = [stale.url]
    let (staleField, staleEditor) = try await startRename()
    let original = nestedEntry.url.appendingPathComponent("retained-original.txt")
    let attempted = nestedEntry.url.appendingPathComponent("rejected.txt")
    let replacementBytes = Data("replacement".utf8)
    try FileManager.default.moveItem(at: occupied, to: original)
    try replacementBytes.write(to: occupied, options: .withoutOverwriting)
    staleEditor.insertText(attempted.lastPathComponent, replacementRange: NSRange(location: 0, length: (staleEditor.string as NSString).length))
    try sendRenameCommand(#selector(NSResponder.insertNewline(_:)), field: staleField, editor: staleEditor)
    try await wait("Replacing the source left an obsolete rename editor, selection or listing") {
        !model.busy && !model.interacting && renameField() == nil && model.selection.isEmpty
            && model.message == model.errorText(FileMoveError.sourceChanged)
            && model.entries.contains { $0.url == occupied && !$0.isSameItem(as: stale) }
    }
    try require(try Data(contentsOf: occupied) == replacementBytes && Data(contentsOf: original) == occupiedBytes
                && !FileManager.default.fileExists(atPath: attempted.path), "Stale rename changed the replacement or original file")
    model.pinned = true

    model.back()
    try await wait("Back did not restore directory") { model.canForward && model.entries.count == 3 }

    guard let note = model.entries.first(where: { $0.name == "Notes.txt" }),
          let movie = model.entries.first(where: { $0.name == "Large.txt" }) else { throw failure("Missing preview fixtures") }
    model.selection = [note.url]
    try await Task.sleep(for: .milliseconds(400))
    try require(model.previewURL == nil && model.message == nil, "Default selection started a preview or reported eligibility")
    model.setAutoPreview(true)
    try await wait("Small file did not produce a native preview") {
        guard let host = window.contentView else { return false }
        return model.previewURL == note.url && views(of: QLPreviewView.self, in: host).contains {
            ($0.previewItem as? NSURL) == note.url as NSURL
        }
    }
    model.selection = [movie.url]
    try await Task.sleep(for: .milliseconds(450))
    try await wait("Large automatic preview was not held") {
        guard let host = window.contentView else { return false }
        return model.previewURL == nil && model.message == nil && views(of: QLPreviewView.self, in: host).isEmpty
    }
    guard let host = window.contentView,
          let list = views(of: NSCollectionView.self, in: host).first,
          window.makeFirstResponder(list),
          let space = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                                      timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                      context: nil, characters: " ", charactersIgnoringModifiers: " ",
                                      isARepeat: false, keyCode: 49) else { throw failure("Could not focus the native file list") }
    list.keyDown(with: space)
    try await wait("Manual preview did not admit the large selection in a separate pane") {
        guard let preview = controller.previewPanel, let view = preview.contentView else { return false }
        return preview.isVisible && window.firstResponder === list && model.previewURL == movie.url && views(of: QLPreviewView.self, in: view)
            .contains { ($0.previewItem as? NSURL) == movie.url as NSURL }
    }
    guard let searchField = views(of: NSTextField.self, in: host).first(where: { $0.accessibilityIdentifier() == "drawer.filter" }),
          let searchOutline = views(of: FileDrawerSearchOutlineView.self, in: host).first else {
        throw failure("Missing native folder search field or outline")
    }
    try require(searchField.focusRingType == .none && searchOutline.bounds.width > searchField.bounds.width,
                "The search outline should span the entire bar")
    func renderedOutline() throws -> Data {
        guard let bitmap = searchOutline.bitmapImageRepForCachingDisplay(in: searchOutline.bounds) else {
            throw failure("Could not capture the search outline")
        }
        searchOutline.cacheDisplay(in: searchOutline.bounds, to: bitmap)
        guard let data = bitmap.representation(using: .png, properties: [:]) else {
            throw failure("Could not encode the search outline")
        }
        return data
    }
    let unfocusedOutline = try renderedOutline()
    window.sendEvent(try drawerKeyEvent("f", 3))
    try await wait("Command-F did not focus the empty field and its enclosing outline") {
        searchOutline.isSearchFocused && window.firstResponder === searchField.currentEditor()
    }
    try require(try renderedOutline() != unfocusedOutline, "Folder search focus did not repaint the enclosing outline")
    try captureDrawer("filter-focused")
    window.sendEvent(try drawerKeyEvent("\u{1b}", 53, []))
    try await wait("Escape from empty Command-F search did not return to files and leave the preview open") {
        window.isVisible && model.presented && window.firstResponder === list && !searchOutline.isSearchFocused && model.query.isEmpty
            && model.selection == [movie.url] && model.previewURL == movie.url
    }
    try require(try renderedOutline() == unfocusedOutline, "The neutral search outline was not restored after Escape")
    window.sendEvent(try drawerKeyEvent("\u{1b}", 53, []))
    try await wait("Escape in the file list did not close only the preview") {
        model.previewURL == nil && model.presented && controller.previewPanel == nil && !model.isSearching
    }
    try await beginDrawerKeyboardScenario()
    searchField.selectText(nil)
    try await wait("The folder search field did not take focus directly") {
        searchOutline.isSearchFocused && window.firstResponder === searchField.currentEditor()
    }
    guard let searchEditor = searchField.currentEditor() as? NSTextView else { throw failure("Missing folder search editor") }
    searchEditor.insertText("Large", replacementRange: searchEditor.selectedRange())
    do {
        try await wait("Typing in folder search did not filter the listing") {
            model.query == "Large" && !model.isSearching && model.visibleEntries.map(\.url) == [movie.url]
        }
    } catch {
        print("SEARCH field=\(searchField.stringValue == "Large") editor=\(searchEditor.string == "Large") query=\(model.query == "Large") marked=\(searchEditor.hasMarkedText()) focused=\(searchOutline.isSearchFocused) busy=\(model.busy) searching=\(model.isSearching) rows=\(model.visibleEntries.count)")
        throw error
    }
    window.sendEvent(try drawerKeyEvent("\u{1b}", 53, []))
    try await wait("Escape after focusing the field directly closed the drawer or cleared the search") {
        window.isVisible && model.presented && window.firstResponder === list && model.query == "Large"
            && model.visibleEntries.map(\.url) == [movie.url]
    }
    model.selection = []
    try await wait("Native selection was not empty before the search Return check") {
        list.selectionIndexPaths.isEmpty && !model.isSearching && !model.busy
    }
    try await beginDrawerKeyboardScenario()
    searchField.selectText(nil)
    try await wait("The folder search did not regain its editor for Return") {
        searchOutline.isSearchFocused && searchField.currentEditor() === window.firstResponder
    }
    window.sendEvent(try drawerKeyEvent("\r", 36, []))
    do {
        try await wait("Return from folder search did not select the result and return to files") {
            window.firstResponder === list && model.query == "Large" && model.selection == [movie.url]
        }
    } catch {
        throw failure("Return focus key=\(window.isKeyWindow) list=\(window.firstResponder === list) "
                      + "query=\(model.query == "Large") selected=\(model.selection == [movie.url]) searching=\(model.isSearching)")
    }
    print("PASS drawer keyboard: Command-F and direct search focus, Escape, Return and preview priority")
    try await checkMinimumWidthAndFilter(searchField, searchOutline, list, movie)
    model.foldersFirst = true
    model.sort = .size
    try await wait("Size sort did not show folders first and the largest file next") {
        !model.isSearching && model.visibleEntries.map(\.name) == ["Nested", "Large.txt", "Notes.txt"]
    }
    model.sortAscending = true
    try await wait("Changing sort direction lost selection or returned the wrong order") {
        !model.isSearching && model.visibleEntries.map(\.name) == ["Nested", "Notes.txt", "Large.txt"] && model.selection == [movie.url]
    }
    model.foldersFirst = false
    model.sort = .date
    try await wait("Modification sort and the folders-first switch did not preserve the selected file") {
        !model.isSearching && model.selection == [movie.url] && !model.foldersFirst && model.sort == .date &&
            model.visibleEntries.compactMap(\.modified) == model.visibleEntries.compactMap(\.modified).sorted(by: >)
    }
    model.sort = .name
    try await wait("Name sort did not settle") { !model.isSearching }
    model.selection = [note.url]
    model.query = "Nested"
    try await wait("Filtering retained hidden selection") {
        !model.isSearching && model.selection.isEmpty && model.visibleEntries.map(\.name) == ["Nested"]
    }
    model.query = "Large"
    model.selectFirstSearchResult()
    model.query = "txt note"
    try await wait("An obsolete search or Return selected an old result") {
        !model.isSearching && model.visibleEntries.map(\.url) == [note.url] && model.selection.isEmpty
    }
    model.query = "nested"
    model.selectFirstSearchResult()
    try await wait("Return did not select the first result of the current query") {
        !model.isSearching && model.selection == [nestedEntry.url]
    }
    try await Task.sleep(for: .milliseconds(400))
    try require(model.previewURL == nil, "A stale preview survived selection change")

    model.setAutoPreview(false)
    model.query = ""
    model.navigate(nestedEntry.url)
    try await wait("Nested directory did not reopen for path navigation") { model.directory == nestedEntry.url && !model.busy }

    func axElement(_ id: String, in host: NSView? = nil) -> NSObject? {
        guard let view = host ?? model.window?.contentView else { return nil }
        var visited: Set<ObjectIdentifier> = []
        func find(_ element: NSObject) -> NSObject? {
            guard visited.insert(ObjectIdentifier(element)).inserted else { return nil }
            if element.responds(to: NSSelectorFromString("accessibilityIdentifier")),
               element.value(forKey: "accessibilityIdentifier") as? String == id { return element }
            let children = element.responds(to: NSSelectorFromString("accessibilityChildren"))
                ? (element.value(forKey: "accessibilityChildren") as? [NSObject] ?? []) : []
            for child in children {
                if let match = find(child) { return match }
            }
            return nil
        }
        return find(view)
    }
    func press(_ id: String, in host: NSView? = nil) async throws {
        try await wait("Missing drawer control: " + id) { axElement(id, in: host) != nil }
        let action = NSSelectorFromString("accessibilityPerformPress")
        guard let control = axElement(id, in: host), control.responds(to: action) else {
            throw failure("Drawer control cannot be pressed: " + id)
        }
        _ = control.perform(action)
    }

    try await press("drawer.shortcuts")
    try await press("drawer.shortcuts.done")
    prefs = settings.committedPreferences.fileDrawer
    prefs.showsShortcutHints = false
    try require(settings.setFileDrawer(prefs), "Could not save hidden shortcut hints")
    try await wait("Hiding hints kept the keyboard guide visible") { axElement("drawer.shortcuts") == nil }
    guard let currentList = views(of: NSCollectionView.self, in: host).first, window.makeFirstResponder(currentList) else {
        throw failure("Could not focus list after closing shortcuts")
    }
    model.selection = [created.url]
    let firstPath = IndexPath(item: 0, section: 0)
    for (character, code, mode, height) in [("1", 18, FileDrawerViewMode.icons, 100), ("3", 20, .compact, 28), ("2", 19, .list, 39)] {
        let event = try drawerKeyEvent(character, UInt16(code), [.command, .option])
        try require(currentList.performKeyEquivalent(with: event), "View shortcut did not reach focused file list")
        try await wait("View shortcut with hidden hints did not update the layout") {
            currentList.layoutSubtreeIfNeeded()
            return model.viewMode == mode && model.selection == [created.url]
                && currentList.collectionViewLayout?.layoutAttributesForItem(at: firstPath)?.size.height == CGFloat(height)
        }
        let (field, editor) = try await startRename()
        try require(editor.string == created.name, "View mode edited a different file")
        try sendRenameCommand(#selector(NSResponder.cancelOperation(_:)), field: field, editor: editor)
        try await wait("Closing inline editor did not return focus to the file list") {
            renameField() == nil && window.firstResponder === currentList
        }
    }

    guard let authorizedRoot = model.location?.chain.first?.url else { throw failure("No authorized root") }
    try require(model.pathComponents.map(\.title) == nestedEntry.url.pathComponents, "Path bar omitted part of the absolute path")
    model.query = "clear by going to this folder"
    try await press("drawer.path.go.\(model.pathComponents.count - 1)")
    try await wait("Breadcrumb label did not restore this folder's unfiltered contents") {
        model.directory == nestedEntry.url && model.query.isEmpty && !model.busy && model.pathMenu == nil
    }
    let components = model.pathComponents
    guard let parentIndex = components.firstIndex(where: { $0.url.path == authorizedRoot.path }),
          let outside = components.first(where: { !$0.isAuthorized }) else { throw failure("Invalid fixture path boundaries") }
    guard let boundary = model.showPathMenu(outside) else { throw failure("Missing protected-prefix prompt") }
    try require(model.pathMenu?.entries.isEmpty == true && model.pathMenu?.isLoading == false,
                "Opening an above-root breadcrumb enumerated its contents")
    model.closePathMenu(boundary)

    // Use the actual UI controls to select a file from a different directory.
    model.query = "not-a-match"
    let browse = model.text("Browse Folder Contents…", "浏览文件夹内容…")
    guard let parentControl = axElement("drawer.path.go.\(parentIndex)"),
          parentControl.responds(to: NSSelectorFromString("accessibilityCustomActions")),
          let actions = parentControl.value(forKey: "accessibilityCustomActions") as? [NSAccessibilityCustomAction],
          let action = actions.first(where: { $0.name == browse }) else {
        throw failure("Path component is missing its secondary browse action")
    }
    if let handler = action.handler {
        try require(handler(), "Path component did not browse its children")
    } else if let target = action.target as? NSObject, let selector = action.selector, target.responds(to: selector) {
        _ = target.perform(selector, with: action)
    } else { throw failure("Path component has no actionable browse handler") }
    try await wait("Parent drop-down did not list its direct children") {
        model.pathMenu?.entries.contains(where: { $0.url == note.url }) == true
    }
    try require(model.pathMenu?.entries.contains(where: { $0.name == created.name }) == false,
                "Path navigation recursively listed a descendant")
    controller.toggleFromShortcut()
    try require(controller.panel === window && model.pathMenu != nil, "Shortcut interrupted path selection")
    try await press("drawer.path.item.\(note.name)")
    try await wait("Choosing a file from a breadcrumb did not reveal the captured item") {
        model.directory == authorizedRoot && model.selection == [note.url] && model.query.isEmpty && !model.busy
    }
    try require(model.previewURL == nil, "Choosing a file forced a preview when automatic preview was off")
    model.back()
    try await wait("Back did not return to the previous path after a file pick") { model.directory == nestedEntry.url && !model.busy }

    // An old menu cannot activate a same-name replacement or a dismissed row.
    let within = model.pathComponents[parentIndex]
    guard let dismissed = model.showPathMenu(within) else { throw failure("No ancestor menu") }
    try await wait("Ancestor menu did not load") { model.pathMenu?.isLoading == false }
    model.closePathMenu(dismissed)
    model.choosePathItem(note, in: dismissed)
    try require(model.directory == nestedEntry.url && !model.busy, "Dismissed path row remained actionable")
    guard let pending = model.showPathMenu(within) else { throw failure("No fresh ancestor menu") }
    try await wait("Fresh ancestor menu did not load") { model.pathMenu?.isLoading == false }
    guard let old = model.pathMenu?.entries.first(where: { $0.url == note.url }) else { throw failure("No captured file") }
    try FileManager.default.moveItem(at: note.url, to: folder.appendingPathComponent("Retained-original.txt"))
    try Data("Replacement".utf8).write(to: note.url)
    model.choosePathItem(old, in: pending)
    try await wait("Replaced file did not report an error") {
        !model.busy && (model.message != nil || model.pathMenu?.error != nil)
    }
    try require(!model.selection.contains(note.url), "A stale row selected a different file")
    if let id = model.pathMenu?.id { model.closePathMenu(id) }

    // Navigate directly from the path drop-down into a newly listed sibling.
    let sibling = authorizedRoot.appendingPathComponent("Sibling", isDirectory: true)
    try FileManager.default.createDirectory(at: sibling, withIntermediateDirectories: false)
    guard let parent = model.pathComponents.first(where: { $0.url.path == authorizedRoot.path }) else { throw failure("Parent component disappeared") }
    guard let siblingMenu = model.showPathMenu(parent) else { throw failure("Missing sibling folder menu") }
    try await wait("Sibling directory not listed on demand") { model.pathMenu?.entries.contains(where: { $0.name == "Sibling" }) == true }
    try await wait("Path search field did not attach") {
        views(of: NSSearchField.self, in: host).contains { $0.accessibilityIdentifier() == "drawer.path.search" }
    }
    guard model.pathMenu?.id == siblingMenu,
          let filter = views(of: NSSearchField.self, in: host).first(where: { $0.accessibilityIdentifier() == "drawer.path.search" }),
          window.makeFirstResponder(filter), let fieldEditor = filter.currentEditor() as? NSTextView,
          let delegate = filter.delegate else { throw failure("Could not edit the path filter") }
    // Return in the same event turn must use the newly entered filter.
    filter.stringValue = "Sibling"
    delegate.controlTextDidChange?(Notification(name: NSControl.textDidChangeNotification, object: filter))
    try require(delegate.control?(filter, textView: fieldEditor, doCommandBy: #selector(NSResponder.insertNewline(_:))) == true,
                "Path filter did not accept Return")
    try await wait("Folder selection did not enter the sibling directory") { model.directory?.path == sibling.path && !model.busy }

    controller.show()
    try require(model.directory?.path == sibling.path && !model.busy,
                "Refocusing a visible drawer changed its directory")
    window.makeKeyAndOrderFront(nil)
    try await wait("Fixture drawer could not take keyboard focus") { window.isKeyWindow }
    controller.toggleFromShortcut()
    if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
        let surface = window.contentView?.subviews.first
        let exit = surface?.layer?.animation(forKey: "drawerVisibility") as? CAAnimationGroup
        let tracks = exit?.animations?.compactMap { $0 as? CABasicAnimation } ?? []
        let fade = tracks.first { $0.keyPath == "opacity" }
        let shift = (tracks.first { $0.keyPath == "transform" }?.toValue as? NSValue)?.caTransform3DValue
        try require((fade?.toValue as? NSNumber)?.floatValue == 0 && shift?.m41 == -8 && shift?.m42 == 0,
                    "Left drawer did not fade with a short edge offset")
        // show() above can refocus on another display if the pointer moved.
        guard let currentScreen = window.screen else { throw failure("The refocused drawer lost its screen") }
        if currentScreen.maximumFramesPerSecond > 0 {
            try require(exit?.preferredFrameRateRange.maximum == Float(currentScreen.maximumFramesPerSecond),
                        "Drawer animation did not request the display's refresh rate")
        }
        controller.toggleFromShortcut()
        try await Task.sleep(for: .milliseconds(350))
        try require(controller.panel === window && window.isVisible && model.presented,
                    "Interrupted dismissal closed a reopened drawer")
        controller.toggleFromShortcut()
    }
    try await wait("Global shortcut did not close the focused drawer") { !model.presented }
    controller.toggleFromShortcut()
    try await wait("Global shortcut did not reopen the drawer") { model.presented && model.window?.isVisible == true }

    try await wait("With memory on, reopening did not restore the last folder ahead of the default") {
        model.directory?.path == sibling.path && !model.busy
    }
    model.pinned = true
    model.navigateAncestor(authorizedRoot)
    try await wait("Restoration did not retain the authorized parent") { model.directory == authorizedRoot && !model.busy }
    model.selection = [movie.url]
    model.copySelection(move: true)
    try require(model.clipboardAvailable, "Could not stage a configured-root selection")
    try sendWindowKey("N", 45, [.command, .shift])
    guard let reopened = model.window, let nameSheet = reopened.attachedSheet else { throw failure("No folder naming sheet") }
    try require(settings.forgetDirectoryWriteAccess(path: authorizedRoot.path, legacy: false), "Could not revoke visible root")
    try require(!(try settings.rememberedFileAccess.directoryWritePaths()).contains(authorizedRoot.path)
                && model.directory == authorizedRoot && reopened.attachedSheet === nameSheet,
                "Revocation interrupted the user's current interaction")
    reopened.endSheet(nameSheet, returnCode: .alertSecondButtonReturn)
    try await wait("Revoked root survived the completed interaction") {
        model.directory == nil && model.selection.isEmpty && !model.clipboardAvailable && !model.canBack && model.previewURL == nil
    }
    try settings.rememberedFileAccess.rememberWriteDirectory(sibling, expected: sibling)
    try require(settings.setFileDrawerDefaultLocation(sibling), "Could not choose another default")
    try await wait("An empty drawer did not open the available default") { model.directory?.path == sibling.path && !model.busy }
    try settings.rememberedFileAccess.rememberWriteDirectory(folder, expected: folder)
    try require(settings.setFileDrawerDefaultLocation(folder), "Could not change the default location")
    try require(model.directory?.path == sibling.path && !model.busy, "Changing the default moved an open drawer")
    try await turnOffLocationMemory()
    try require(UserDefaults.standard.data(forKey: lastLocationKey) == nil, "Turning memory off kept the old location")
    try sendWindowKey("w", 13)
    try await wait("Drawer did not close after changing the default") { !model.presented }
    controller.show()
    try await wait("With memory off, reopening did not enter the new default") {
        model.directory == authorizedRoot && !model.canBack && !model.busy
    }
    model.pinned = true
    model.selection = [nestedEntry.url]
    model.toggleActionPalette()
    guard let collectBeforeClose = model.actionPalette?.id else { throw failure("Missing collection session before close") }
    model.performPaletteAction(.collect, session: collectBeforeClose)
    try await wait("Could not collect a folder before closing") { model.collection.items.count == 1 }
    try sendWindowKey("w", 13)
    try await wait("Closing did not clear the collection") { !model.presented && model.collection.items.isEmpty }
    controller.show()
    try await wait("Reopening leaked a collection from the previous drawer") {
        model.directory == authorizedRoot && !model.busy && model.collection.items.isEmpty
    }
    model.pinned = true
    let creation = CustomFileSavePanelController.shared
    creation.present(in: authorizedRoot, preferences: settings.committedPreferences, documentTemplates: settings.documentTemplates)
    guard let existingDraft = creation.panel, existingDraft.isVisible else { throw failure("Independent draft did not open") }
    model.newFile()
    try require(model.draftWindow === existingDraft, "Drawer did not focus the existing draft")
    try require(settings.forgetDirectoryWriteAccess(path: authorizedRoot.path, legacy: false), "Could not remove grant during a draft")
    try require(model.directory == authorizedRoot && existingDraft.isVisible, "Grant removal interrupted the existing draft")
    existingDraft.close()
    try await wait("Closing a draft opened elsewhere did not release the old drawer session") {
        model.directory == nil && model.draftWindow == nil
    }
    try settings.rememberedFileAccess.rememberWriteDirectory(folder, expected: folder)
    try await wait("Drawer did not reopen its authorized folder") { model.directory == authorizedRoot && !model.busy }
    model.openFolder(nested)
    try await wait("Independent folder did not open") {
        model.directory == nestedEntry.url && !model.busy
    }
    try require(settings.forgetDirectoryWriteAccess(path: authorizedRoot.path, legacy: false), "Could not remove configured history")
    try require(model.directory == nestedEntry.url && !model.canBack &&
                !(try settings.rememberedFileAccess.directoryWritePaths()).contains(authorizedRoot.path),
                "Grant removal discarded an independent location or kept configured-root history")

    try sendWindowKey("w", 13)
    try await wait("Command-W did not close the drawer") { !model.presented && controller.panel == nil }
    controller.show()
    try await wait("Drawer did not reopen after Command-W") { model.presented && model.window?.isVisible == true }
    try await press("drawer.authorizeDefaultLocation")
    try await wait("A revoked default location did not offer precise authorization") { model.window?.attachedSheet is NSOpenPanel }
    guard let recoveryPicker = model.window?.attachedSheet as? NSOpenPanel else { throw failure("Missing default location picker") }
    try require(recoveryPicker.directoryURL?.standardizedFileURL.path == authorizedRoot.path, "Default reauthorization targeted a different folder")
    recoveryPicker.cancel(nil)
    try await wait("Cancelling default authorization changed the location") { !model.interacting && model.directory == nil }
    try settings.rememberedFileAccess.rememberWriteDirectory(folder, expected: folder)
    try await wait("Restored default was not browsable") { model.directory == authorizedRoot && !model.busy }
    var noDefault = settings.committedPreferences.fileDrawer
    noDefault.defaultDirectoryPath = nil
    noDefault.remembersLastLocation = true
    try require(settings.setFileDrawer(noDefault) && (try settings.rememberedFileAccess.directoryWritePaths()).contains(authorizedRoot.path),
                "Clearing the default removed a remembered folder grant")
    model.navigate(nestedEntry.url)
    try await wait("Could not browse without a default") { model.directory == nestedEntry.url && !model.busy }
    try sendWindowKey("w", 13)
    try await wait("Drawer with no default did not close") { !model.presented }
    let fresh = FileDrawerController(settings: settings, favorites: favorites, placeHome: home, lastLocationKey: lastLocationKey)
    fresh.show()
    try await wait("A new drawer controller did not restore the saved location with its parent's authority") {
        fresh.model.directory == nestedEntry.url && fresh.model.rootURL == authorizedRoot && !fresh.model.busy
    }
    fresh.panel?.close()

    try require(settings.setFileDrawerDefaultLocation(folder), "Could not set the fallback location")
    try FileManager.default.moveItem(at: nested, to: folder.appendingPathComponent("Retained-Nested", isDirectory: true))
    try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: false)
    controller.show()
    try await wait("A replaced remembered folder did not fall back to the default") {
        model.directory == authorizedRoot && !model.busy
    }
    let sessionOnly = root.appendingPathComponent("SessionOnly", isDirectory: true)
    try FileManager.default.createDirectory(at: sessionOnly, withIntermediateDirectories: false)
    model.openFolder(sessionOnly)
    try await wait("Could not browse the session-only folder") {
        model.directory?.path == sessionOnly.standardizedFileURL.path && !model.busy
    }
    try sendWindowKey("w", 13)
    try await wait("Drawer did not close at the session-only folder") { !model.presented }
    controller.show()
    try await wait("The session bookmark did not restore the same authorized directory") {
        model.directory?.path == sessionOnly.standardizedFileURL.path && !model.busy
    }
    controller.panel?.close()
    fresh.show()
    try await wait("A saved position without a durable grant did not fall back to the default") {
        fresh.model.directory == authorizedRoot && !fresh.model.busy
    }
    fresh.panel?.close()
    controller.show()
    try await wait("Drawer did not return to its default") { model.directory == authorizedRoot && !model.busy }
    try await checkFileArrows()
    try await checkDimensionEditors()
    try await checkAnimationEffects()

    func checkMinimumWidthAndFilter(_ searchField: NSTextField, _ searchOutline: FileDrawerSearchOutlineView,
                                    _ list: NSCollectionView, _ movie: FileDrawerEntry) async throws {
        let original = settings.committedPreferences.fileDrawer
        let appearance = window.appearance
        let directory = model.directory
        let sort = model.sort
        let direction = model.sortAscending
        var minimum = original
        minimum.minimumWidth = 240
        minimum.width = 240
        minimum.fitsDisplayWidth = false
        try require(settings.setFileDrawer(minimum), "Could not set minimum drawer width")
        try await wait("Minimum drawer width squeezed the search field") {
            abs(window.frame.width - 240) < 1 && searchField.bounds.width >= 110 && searchField.bounds.width < 200
        }
        for id in ["drawer.new", "drawer.pin", "drawer.close", "drawer.path.copy", "drawer.sort", "drawer.view", "drawer.searchFilters",
                   "drawer.clearSearch", "drawer.count", "drawer.actions", "drawer.shortcuts", "drawer.autoPreview"] {
            guard let control = axElement(id), control.responds(to: NSSelectorFromString("accessibilityFrame")),
                  let frame = (control.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue,
                  frame.width > 0, frame.minX >= window.frame.minX - 1, frame.maxX <= window.frame.maxX + 1 else {
                throw failure("Drawer control outside the 240 pt window: " + id)
            }
        }
        let focus = FileDrawerBrowserFocus()
        focus.searchField = searchField
        try require(model.suggestedExtensions == ["txt"], "The menu did not reflect the full folder snapshot")
        focus.applySearchFilter(.fileExtension("txt"), in: model)
        try await wait("Choosing an extension did not narrow the active query or focus the field") {
            !model.isSearching && model.query == model.text("Large ext:txt ", "Large 扩展名:txt ") &&
                searchField.stringValue == model.query && searchOutline.isSearchFocused &&
                model.selection == [movie.url] && model.visibleEntries.map(\.url) == [movie.url]
        }
        focus.applySearchFilter(nil, in: model)
        try await wait("Removing a filter lost the active name query") {
            !model.isSearching && model.query == "Large" && model.selection == [movie.url]
        }
        focus.applySearchFilter(.file, in: model)
        try await wait("Files Only did not keep the name query") {
            !model.isSearching && model.query == model.text("Large kind:file ", "Large 类型:文件 ") &&
                model.visibleEntries.map(\.url) == [movie.url] && model.selection == [movie.url]
        }
        window.appearance = NSAppearance(named: .aqua)
        try captureDrawer("minimum-filter")
        try await press("drawer.clearSearch")
        try await wait("Clearing the filter did not preserve the selected result and restore editing") {
            model.query.isEmpty && !model.isSearching && model.visibleEntries.count == 3
                && model.selection == [movie.url] && model.directory == directory && model.sort == sort
                && model.sortAscending == direction && searchField.stringValue.isEmpty && searchOutline.isSearchFocused
                && axElement("drawer.clearSearch") == nil
        }
        focus.applySearchFilter(.folder, in: model)
        try await wait("Folders Only kept a hidden selection or returned a regular file") {
            !model.isSearching && model.visibleEntries.map(\.name) == ["Nested"] && model.selection.isEmpty
        }
        guard let editor = searchField.currentEditor() as? NSTextView else { throw failure("Missing filtered field editor") }
        editor.insertText("no-such-entry", replacementRange: editor.selectedRange())
        try await wait("Missing empty search state") {
            !model.isSearching && model.query == model.text("kind:folder no-such-entry", "类型:文件夹 no-such-entry") &&
                model.visibleEntries.isEmpty && axElement("drawer.noMatches") != nil
        }
        window.appearance = NSAppearance(named: .darkAqua)
        try captureDrawer("minimum-no-matches-dark")
        try await press("drawer.clearSearch")
        try await wait("Clearing a no-match query did not restore the listing") {
            model.query.isEmpty && !model.isSearching && searchOutline.isSearchFocused
                && (searchField.currentEditor() as? NSTextView)?.string == "" && model.visibleEntries.count == 3
        }
        window.appearance = appearance
        try require(settings.setFileDrawer(original), "Could not restore drawer width")
        model.selection = [movie.url]
        window.sendEvent(try drawerKeyEvent("\u{1b}", 53, []))
        try await wait("Escape after clearing the filter did not return to files") { window.firstResponder === list }
        print("PASS drawer minimum width, extension and kind filters, clearing, selection, order and field focus")
    }

    func checkContinuousPreview() async throws {
        let previousSelection = model.selection
        let pinned = model.pinned
        guard let list = views(of: NSCollectionView.self, in: container).first,
              let index = model.visibleIndex(for: targetFile.url), model.visibleEntries.count > 1,
              window.makeFirstResponder(list) else { throw failure("Missing file list for continuous preview") }
        let next = model.visibleEntries[(index + 1) % model.visibleEntries.count]
        try require(next.canPreview, "Next preview fixture must be previewable")
        model.selection = [targetFile.url]
        list.keyDown(with: try drawerKeyEvent(" ", 49, []))
        try await wait("Manual preview did not open with the list still focused") {
            model.previewURL == targetFile.url && controller.previewPanel?.isVisible == true && window.firstResponder === list
        }
        guard let preview = controller.previewPanel else { throw failure("Missing continuous preview pane") }
        let count = model.visibleEntries.count
        try require(preview.title.contains(targetFile.name) && preview.title.hasSuffix("\(index + 1) / \(count)"),
                    "Preview did not name the file and its position in the result list")
        list.keyDown(with: try drawerKeyEvent("\u{f701}", 125, []))
        try await wait("Down closed the manual preview or showed the wrong item") {
            model.selection == [next.url] && model.previewURL == next.url && controller.previewPanel === preview
                && window.firstResponder === list
        }
        try require(preview.title.contains(next.name) && preview.title.hasSuffix("\((index + 1) % count + 1) / \(count)"),
                    "Preview title did not follow the visible selection")
        model.pinned = false
        window.sendEvent(try drawerKeyEvent("\t", 48, []))
        try await wait("Tab did not focus the manual preview while the drawer was unpinned") {
            guard let root = preview.contentView, let reader = views(of: QLPreviewView.self, in: root).first,
                  let responder = preview.firstResponder as? NSView else { return false }
            return preview.isKeyWindow && window.isVisible && model.presented &&
                (responder === reader || responder.isDescendant(of: reader))
        }
        preview.sendEvent(try drawerKeyEvent("\u{1b}", 53, []))
        try await wait("Escape from the preview did not restore the same file and list focus") {
            controller.previewPanel == nil && model.selection == [next.url] && window.isKeyWindow && window.firstResponder === list
        }
        model.selection = previousSelection
        model.pinned = pinned
        print("PASS drawer manual preview: continued selection, native reader focus and Escape back to the same file")
        fflush(nil)
    }
    prefs = settings.committedPreferences.fileDrawer
    prefs.enabled = false
    try require(settings.setFileDrawer(prefs), "Disabling drawer failed")
    try await wait("Disabling drawer did not close and release its directory") {
        controller.panel == nil && !model.presented && model.directory == nil && model.previewURL == nil
    }

    // Returning from a nonactivating panel to a regular settings window also
    // requires activation of the host app. Only drive the fixture window here.
    func focusSettings(_ owner: NSWindow, for step: String) async throws {
        NSApp.activate(ignoringOtherApps: true)
        owner.makeKeyAndOrderFront(nil)
        do { try await wait("Settings focus") { NSApp.isActive && owner.isKeyWindow } }
        catch {
            throw failure("Settings did not become key for \(step) (active=\(NSApp.isActive), visible=\(owner.isVisible), canKey=\(owner.canBecomeKey))")
        }
    }

    func checkDrawerSettingsControls() async throws {
        let owner = NSWindow(contentRect: NSRect(x: 80, y: 80, width: 700, height: 640),
                             styleMask: [.titled, .closable], backing: .buffered, defer: false)
        owner.isReleasedWhenClosed = false
        let checkFixtureGrant: @MainActor (PreferencesModel) async -> Bool = {
            // Resolve a real saved grant inside the fixture instead of requesting disk-wide consent.
            await $0.hasSavedDirectoryWriteAccess(at: folder)
        }
        let host = NSHostingView(rootView: FileDrawerSettingsPane(openDrawer: controller.show,
            checkDiskRootAccess: checkFixtureGrant).environmentObject(settings).fileMintTheme())
        host.sizingOptions = []
        owner.contentView = host
        defer {
            controller.panel?.close()
            model.placesVisible = true
            owner.close()
        }

        try await focusSettings(owner, for: "drawer controls")
        try await wait("Open File Drawer was not disabled while the module was off") {
            guard let button = axElement("drawer.open", in: host),
                  button.responds(to: NSSelectorFromString("isAccessibilityEnabled")) else { return false }
            return owner.isKeyWindow && button.value(forKey: "accessibilityEnabled") as? Bool == false
        }
        let accessHost = NSHostingView(rootView: FileAccessPane(checkDiskRootAccess: checkFixtureGrant).environmentObject(settings))
        let foldersHost = NSHostingView(rootView: FoldersPane(checkDiskRootAccess: checkFixtureGrant).environmentObject(settings))
        accessHost.sizingOptions = []
        foldersHost.sizingOptions = []
        let accessPages: [NSView] = [accessHost, foldersHost]
        let accessWindows = accessPages.map { page in
            let window = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 700, height: 640),
                                  styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = page
            window.orderBack(nil)
            return window
        }
        do {
            defer { accessWindows.forEach { $0.close() } }
            let pages: [NSView] = [host] + accessPages
            let buttonID = "diskRootAccess.authorize"
            let statusID = "diskRootAccess.authorized"
            try await wait("All three settings pages must offer disk root authorization when missing") {
                pages.allSatisfy { axElement(buttonID, in: $0) != nil && axElement(statusID, in: $0) == nil }
            }
            let authButton = axElement(buttonID, in: host)
            try require(authButton?.responds(to: NSSelectorFromString("isAccessibilityEnabled")) == true &&
                        authButton?.value(forKey: "accessibilityEnabled") as? Bool == true,
                        "Disabling the drawer disabled the global authorization action")
            try await wait("Access Permissions was not above Opening Behavior in the drawer settings") {
                guard let access = axElement(buttonID, in: host),
                      let opening = axElement("drawer.remembersLastLocation", in: host),
                      let accessFrame = (access.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue,
                      let openingFrame = (opening.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue else { return false }
                return accessFrame.midY > openingFrame.midY
            }
            try settings.rememberedFileAccess.rememberWriteDirectory(folder, expected: folder)
            try await wait("A saved grant did not replace the authorization action in all three pages") {
                pages.allSatisfy { axElement(buttonID, in: $0) == nil && axElement(statusID, in: $0) != nil }
            }
            try require(settings.forgetDirectoryWriteAccess(path: folder.resolvingSymlinksInPath().path, legacy: false),
                        "Could not remove the fixture grant")
            try await wait("Revocation did not restore the authorization action in all three pages") {
                pages.allSatisfy { axElement(buttonID, in: $0) != nil && axElement(statusID, in: $0) == nil }
            }
        }
        print("PASS shared disk-root access: one target and three pages reflect grant changes with the drawer off")
        try await press("drawer.enabled", in: host)
        try await wait("Enabling the drawer did not keep both adaptive sizing modes on") {
            let drawer = settings.committedPreferences.fileDrawer
            return drawer.enabled && drawer.fitsDisplayWidth && drawer.fitsDisplayHeight
        }
        try require(settings.committedPreferences.fileDrawer.animation == .genie, "New drawer settings did not default to Genie")
        try await wait("Drawer appearance did not offer the animation picker") { axElement("drawer.animation", in: host) != nil }
        try await press("drawer.open", in: host)
        try await wait("Open File Drawer did not show and focus the drawer") {
            model.window?.isVisible == true && model.window?.isKeyWindow == true
        }
        guard let opened = controller.panel else { throw failure("Missing drawer opened from settings") }
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, let content = opened.contentView {
            try require(!views(of: FileDrawerGenieTransition.self, in: content).isEmpty,
                        "Opening with the default setting did not start Genie")
        }
        model.pinned = true
        try await focusSettings(owner, for: "opening the existing drawer")
        try await press("drawer.open", in: host)
        try await wait("Open File Drawer did not focus the existing drawer") {
            controller.panel === opened && opened.isKeyWindow
        }
        try await focusSettings(owner, for: "position grid")
        let previousResponder = owner.firstResponder
        for position in FileDrawerPreferences.Position.allCases {
            let id = "drawer.position.\(position.rawValue)"
            try await press(id, in: host)
            try await wait("Appearance did not move the open drawer to \(position.rawValue)") {
                settings.committedPreferences.fileDrawer.position == position && controller.panel === opened &&
                    model.pinned && docked(opened, at: position)
            }
            let button = axElement(id, in: host)
            let focused = button?.responds(to: NSSelectorFromString("isAccessibilityFocused")) == true &&
                button?.value(forKey: "accessibilityFocused") as? Bool == true
            try require(!focused && owner.firstResponder === previousResponder, "Position choice took keyboard focus")
        }
        try await press("drawer.position.right", in: host)
        try await wait("Appearance did not restore the right position") { docked(opened, at: .right) }
        print("PASS drawer settings: adaptive defaults, grant status, open or focus, eight positions without taking keyboard focus")

        let saved = settings.committedPreferences.fileDrawer
        var solid = saved
        solid.glass = false
        try require(settings.setFileDrawer(solid), "Could not set a solid backdrop for the focus check")
        defer {
            _ = settings.setFileDrawer(saved)
            UserDefaults.standard.removeObject(forKey: lastLocationKey)
        }
        controller.toggleFromShortcut()
        try await wait("The shortcut did not make the visible drawer key") { opened.isKeyWindow }
        let focusFolder = folder.standardizedFileURL
        let firstFile = large.standardizedFileURL
        let nextFile = small.standardizedFileURL
        model.openFolder(focusFolder)
        try await wait("The shortcut focus fixture could not open its folder") {
            model.directory == focusFolder && !model.busy
        }
        model.query = "txt"
        // The list can finish filtering while the controls are still behind
        // the opening animation. Exercise the field after the live handoff.
        try await wait("The shortcut focus fixture did not show the filtered list") {
            guard let content = opened.contentView, opened.isKeyWindow,
                  views(of: FileDrawerGenieTransition.self, in: content).isEmpty,
                  views(of: NSTextField.self, in: content).contains(where: {
                      $0.accessibilityIdentifier() == "drawer.filter" && $0.isEnabled && !$0.isHiddenOrHasHiddenAncestor
                  }) else { return false }
            return !model.isSearching && model.visibleEntries.count == 2 &&
                views(of: NSCollectionView.self, in: content).first?.numberOfItems(inSection: 0) == 2
        }
        guard let content = opened.contentView, let list = views(of: NSCollectionView.self, in: content).first,
              let filter = views(of: NSTextField.self, in: content).first(where: { $0.accessibilityIdentifier() == "drawer.filter" }),
              let outline = views(of: FileDrawerSearchOutlineView.self, in: content).first else {
            throw failure("Missing live drawer list, filter or outline")
        }
        try require(opened.makeFirstResponder(filter), "Drawer rejected the live filter as first responder")
        try await wait("Could not leave the filter as the drawer's last responder") {
            opened.firstResponder === filter.currentEditor() && outline.isSearchFocused
        }
        model.selectFirstSearchResult()
        try require(model.selection == [firstFile], "The refocus fixture had no selection to preserve")

        func backgroundColors() throws -> (edge: NSColor, center: NSColor) {
            content.layoutSubtreeIfNeeded()
            guard let bitmap = content.bitmapImageRepForCachingDisplay(in: content.bounds) else {
                throw failure("Could not render the drawer backdrop")
            }
            content.cacheDisplay(in: content.bounds, to: bitmap)
            let y = bitmap.pixelsHigh / 2
            let scale = CGFloat(bitmap.pixelsWide) / content.bounds.width
            guard let edge = bitmap.colorAt(x: Int(1.5 * scale), y: y)?.usingColorSpace(.sRGB),
                  let fill = bitmap.colorAt(x: bitmap.pixelsWide / 2, y: y)?.usingColorSpace(.sRGB) else {
                throw failure("Could not sample the drawer backdrop")
            }
            return (edge, fill)
        }
        func colorDifference(_ a: NSColor, _ b: NSColor) -> CGFloat {
            max(abs(a.redComponent - b.redComponent), abs(a.greenComponent - b.greenComponent),
                abs(a.blueComponent - b.blueComponent))
        }
        let activeFill = try backgroundColors()
        try await focusSettings(owner, for: "pinned drawer background")
        try await wait("A pinned drawer did not relinquish focus while staying visible") {
            owner.isKeyWindow && opened.isVisible && !opened.isKeyWindow && !outline.isSearchFocused
        }
        let inactiveFill = try backgroundColors()
        // Sidebar and browser have their own surface shades. The focus tint must
        // still change both substantially, rather than appearing only at the edge.
        let edgeDelta = colorDifference(activeFill.edge, inactiveFill.edge)
        let centerDelta = colorDifference(activeFill.center, inactiveFill.center)
        try require(edgeDelta > 0.04 && centerDelta > 0.04 && abs(edgeDelta - centerDelta) < 0.02,
                    "Drawer focus tint did not reach the edge and center (\(edgeDelta), \(centerDelta))")

        controller.toggleFromShortcut()
        try await wait("The global shortcut did not focus the visible file list") {
            controller.panel === opened && opened.isKeyWindow && opened.firstResponder === list
        }
        try require(model.pinned && model.directory == focusFolder &&
                    model.query == "txt" && model.selection == [firstFile], "Refocusing lost the drawer session")
        opened.sendEvent(try drawerKeyEvent("\u{f701}", 125, [.numericPad, .function]))
        try await wait("A file key did not work after refocusing") { model.selection == [nextFile] }
        print("PASS drawer refocus: distinct surface colors, pinned window and filtered selection preserved, arrow reached the file list")

        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            try require(opened.makeFirstResponder(filter) && filter.currentEditor() != nil && outline.isSearchFocused,
                        "Search did not acquire focus before dismissal")
            try sendWindowKey("w", 13)
            try require(opened.isVisible && !views(of: FileDrawerGenieTransition.self, in: content).isEmpty &&
                        filter.currentEditor() == nil && !outline.isSearchFocused, "Genie started closing with the search still focused")
            controller.show(on: opened.screen)
            try await wait("Reversing search dismissal lost keyboard input or filtered selection") {
                opened.isKeyWindow && opened.firstResponder === list && model.query == "txt" && model.selection == [nextFile]
            }
            print("PASS drawer dismissal: the search editor released focus before Genie and reversal restored file input")
        }

        try await focusSettings(owner, for: "width controls")
        try await checkWidthGrip(on: opened, settingsView: host)
    }

    func checkWidthGrip(on drawer: NSWindow, settingsView: NSView) async throws {
        guard let content = drawer.contentView, let handle = widthGrip(in: content) else {
            throw failure("Missing drawer width grip")
        }
        func gripReceivesClicks() -> Bool {
            content.layoutSubtreeIfNeeded()
            let center = NSPoint(x: handle.bounds.midX, y: handle.bounds.midY)
            return content.hitTest(handle.convert(center, to: content.superview)) === handle
        }
        try require(handle.isHidden && !gripReceivesClicks(), "Adaptive width admitted clicks on the resize grip")
        try await press("drawer.fitsDisplayWidth", in: settingsView)
        try await wait("Fixed width did not enable the resize grip") {
            !settings.committedPreferences.fileDrawer.fitsDisplayWidth && !handle.isHidden && gripReceivesClicks()
        }

        func mouse(_ type: NSEvent.EventType, at point: NSPoint) throws -> NSEvent {
            guard let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: 0,
                windowNumber: drawer.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
            else { throw failure("Could not make a width drag event") }
            return event
        }
        let start = handle.convert(NSPoint(x: handle.bounds.midX, y: handle.bounds.midY), to: nil)
        let direction = settings.committedPreferences.fileDrawer.position.widthDragMultiplier
        let dragged = NSPoint(x: start.x - 20 / direction, y: start.y)
        let startWidth = drawer.frame.width
        handle.mouseDown(with: try mouse(.leftMouseDown, at: start))
        handle.mouseDragged(with: try mouse(.leftMouseDragged, at: dragged))
        handle.mouseUp(with: try mouse(.leftMouseUp, at: dragged))
        let fixedWidth = settings.committedPreferences.fileDrawer.width
        try require(abs(drawer.frame.width - (startWidth - 20)) < 1 && fixedWidth == drawer.frame.width,
                    "Dragging in fixed mode did not resize and save the drawer")
        try await press("drawer.fitsDisplayWidth", in: settingsView)
        try await wait("Enabling adaptive width did not hide the grip and keep the saved fixed width") {
            let options = settings.committedPreferences.fileDrawer
            return options.fitsDisplayWidth && options.width == fixedWidth && handle.isHidden && !gripReceivesClicks()
        }
        print("PASS drawer width grip: adaptive edge ignores drags, fixed width drags and saves")
    }

    func checkAnimationEffects() async throws {
        reduceMotionOverride = false
        defer { reduceMotionOverride = nil }
        func genieView() -> FileDrawerGenieTransition? {
            guard let content = controller.panel?.contentView else { return nil }
            return views(of: FileDrawerGenieTransition.self, in: content).first
        }
        @available(macOS 14.4, *)
        func checkCompositedGlass(layout: String, position: FileDrawerPreferences.Position, opening: Bool) async throws {
            let phase = opening ? "opening" : "closing"
            let label = "\(layout) \(position.rawValue) \(phase)"
            controller.show()
            guard let drawer = controller.panel else { throw failure("Missing drawer for \(label)") }
            defer { drawer.close() }
            model.pinned = true
            if !opening {
                try await wait("Drawer did not finish opening before \(label)") { genieView() == nil && !model.busy }
                if layout == "adaptive" && position == .right {
                    guard let content = drawer.contentView,
                          let field = views(of: NSTextField.self, in: content).first(where: { $0.accessibilityIdentifier() == "drawer.filter" }),
                          drawer.makeFirstResponder(field), let editor = field.currentEditor(),
                          drawer.firstResponder === editor else { throw failure("Could not focus search before the glass dismissal capture") }
                }
                model.close()
            }
            guard let genie = genieView(), genie.presentsWithTransaction else { throw failure("Missing live glass for \(label)") }
            // Keep the actual transition mounted while the window server takes the screenshot.
            // The separate lifecycle checks below exercise its normal completion and reversal.
            genie.play(opening: opening) {}
            try await wait("No intermediate frame for \(label)") { (0.42...0.62).contains(genie.progress) }
            genie.isPaused = true
            CATransaction.flush()
            let ownWindows = try await SCShareableContent.currentProcess.windows
            guard let window = ownWindows.first(where: { $0.windowID == CGWindowID(drawer.windowNumber) }) else {
                throw failure("Could not find the fixture's own drawer for \(label)")
            }
            let filter = SCContentFilter(desktopIndependentWindow: window)
            let config = SCStreamConfiguration()
            let width = Int(genie.drawableSize.width)
            let height = Int(genie.drawableSize.height)
            config.width = width
            config.height = height
            config.ignoreShadowsSingleWindow = true
            config.showsCursor = false
            config.shouldBeOpaque = false
            let frame = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
            let bitmap = NSBitmapImageRep(cgImage: frame)
            try require(frame.width == width && frame.height == height, "Unexpected backing dimensions for \(label)")
            guard let png = bitmap.representation(using: .png, properties: [:]) else { throw failure("Could not encode \(label)") }
            try png.write(to: root.appendingPathComponent("drawer-genie-\(layout)-\(phase)-\(position.rawValue).png"))

            // Measure the window-server result along both axes, including the curved side edges.
            let geometry = FileDrawerGenieGeometry(size: genie.bounds.size, position: position)
            let vertices = geometry.vertices(at: genie.progress)
            let outline = geometry.outlineIndices.map { vertices[$0] }
            var maxEdgeError: CGFloat = 0
            for verticalScan in [true, false] {
                let polygon = outline.map {
                    let x = CGFloat($0.x) * CGFloat(width)
                    let y = CGFloat(1 - $0.y) * CGFloat(height)
                    return verticalScan ? CGPoint(x: x, y: y) : CGPoint(x: y, y: x)
                }
                let lower = polygon.map(\.x).min() ?? 0
                let upper = polygon.map(\.x).max() ?? 0
                for fraction in [0.21, 0.5, 0.79] as [CGFloat] {
                    let sample = Int(lower + fraction * (upper - lower))
                    let slice = CGFloat(sample) + 0.5
                    let crossings = polygon.indices.compactMap { index -> CGFloat? in
                        let a = polygon[index], b = polygon[(index + 1) % polygon.count]
                        guard (a.x > slice) != (b.x > slice) else { return nil }
                        return a.y + (slice - a.x) / (b.x - a.x) * (b.y - a.y)
                    }.sorted()
                    try require(crossings.count == 2, "Unexpected mesh cross-section for \(label)")
                    let covered = (0..<(verticalScan ? height : width)).filter { pixel in
                        let x = verticalScan ? sample : pixel
                        let y = verticalScan ? pixel : sample
                        return (bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.4
                    }
                    guard let first = covered.first, let last = covered.last else { throw failure("Missing glass in \(label)") }
                    maxEdgeError = max(maxEdgeError, abs(CGFloat(first) + 0.5 - crossings[0]),
                                       abs(CGFloat(last) + 0.5 - crossings[1]))
                    try require(covered.count == last - first + 1, "Gap in the composited glass in \(label)")
                }
            }
            try require(maxEdgeError <= 3, "Glass outline missed the warped drawer by \(maxEdgeError) pixels in \(label)")

            print("PASS composited Genie \(label): \(width)x\(height) px, maximum outline error \(maxEdgeError) px")
            guard position == .left || position == .right else { return }
            let columns = geometry.columns
            guard let content = drawer.contentView, let handle = widthGrip(in: content) else { throw failure("Missing drawer grip") }
            try require(handle.isHidden == (layout == "adaptive"), "Wrong resize grip visibility in \(label)")
            if !handle.isHidden {
                // Measure the fixed-width grip against the adjacent composited glass.
                let sourceX = genie.convert(handle.bounds, from: handle).midX / genie.bounds.width
                let gripX = Int((Double(vertices[0].x) + sourceX * Double(vertices[columns].x - vertices[0].x)) * Double(width))
                let mid = height / 2
                let span = Int(40 * drawer.backingScaleFactor)
                func brightness(_ y: Int) throws -> CGFloat {
                    guard let color = bitmap.colorAt(x: gripX, y: y)?.usingColorSpace(.sRGB) else {
                        throw failure("Missing resize grip sample in \(label)")
                    }
                    return color.brightnessComponent
                }
                let background = try brightness(mid - span)
                let grip = try (mid - span...mid + span).filter { abs(try brightness($0) - background) > 0.06 }
                guard let first = grip.first, let last = grip.last else { throw failure("Missing visible resize grip in \(label)") }
                let gripCenter = Double(first + last) / 2
                try require(grip.count >= 6 && grip.count == last - first + 1 && abs(gripCenter - Double(mid)) <= 2,
                            "Resize grip did not align with the glass center in \(label) (\(first)...\(last), center \(mid))")
                print("PASS composited Genie \(label): grip center \(gripCenter)")
            }
            if layout == "adaptive" && position == .right {
                // Locate actual file icons in the composited frame. A cached location chooser has none of these rows.
                guard let list = views(of: NSCollectionView.self, in: content).first, list.numberOfItems(inSection: 0) >= 3 else {
                    throw failure("The fixture listing did not restore during \(label)")
                }
                let windowRect = genie.convert(genie.bounds, to: nil)
                for index in 0..<3 {
                    guard let item = list.item(at: IndexPath(item: index, section: 0)),
                          let icon = views(of: NSImageView.self, in: item.view).first else { throw failure("Missing fixture file icon") }
                    let rect = icon.convert(icon.bounds, to: nil)
                    let u = (rect.midX - windowRect.minX) / windowRect.width * CGFloat(columns)
                    let column = min(columns - 1, max(0, Int(u)))
                    let a = vertices[column], b = vertices[column + 1]
                    let position = a + Float(u - CGFloat(column)) * (b - a)
                    let v = (windowRect.maxY - rect.midY) / windowRect.height
                    let x = CGFloat(position.x) * CGFloat(width)
                    let y = (CGFloat(position.y) + v * CGFloat(1 - 2 * position.y)) * CGFloat(height)
                    let radius = ceil(max(rect.width, rect.height) * drawer.backingScaleFactor / 2)
                    let region = CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius)
                    guard let crop = frame.cropping(to: region.integral) else { throw failure("Missing warped file icon area") }
                    let iconPixels = NSBitmapImageRep(cgImage: crop)
                    let containsTint = (0..<iconPixels.pixelsHigh).contains { row in
                        (0..<iconPixels.pixelsWide).contains { col in
                            (iconPixels.colorAt(x: col, y: row)?.usingColorSpace(.sRGB)?.saturationComponent ?? 0) > 0.08
                        }
                    }
                    try require(containsTint, "The warped snapshot lost file icon \(index) during \(label)")
                }
            }
        }
        func checkMotionToEndpoint(_ genie: FileDrawerGenieTransition, opening: Bool) async throws {
            var previous = genie.progress
            var movedBackwards = false
            try await wait("Genie did not hand off its final frame") {
                if opening ? genie.progress > previous : genie.progress < previous { movedBackwards = true }
                previous = genie.progress
                return genie.superview == nil
            }
            try require(!movedBackwards && genie.progress == (opening ? 0 : 1),
                        "Genie reversed or handed off before rendering its endpoint at \(genie.progress)")
        }
        @available(macOS 15, *)
        func recordDrawerCycle() async throws {
            controller.show()
            guard let drawer = controller.panel, let screen = drawer.screen else { throw failure("Missing drawer to record") }
            model.pinned = true
            try await wait("Drawer did not finish opening before recording") { genieView() == nil && !model.busy }
            let own = try await SCShareableContent.currentProcess
            let screenID = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            guard let display = own.displays.first(where: { $0.displayID == screenID?.uint32Value }),
                  let app = own.applications.first(where: { $0.processID == ProcessInfo.processInfo.processIdentifier })
            else { throw failure("Missing fixture display or app to record") }
            // Both successive drawer windows belong to the fixture; exclude its other windows.
            let excluded = own.windows.filter { $0.owningApplication?.processID == app.processID && $0.windowID != CGWindowID(drawer.windowNumber) }
            let filter = SCContentFilter(display: display, including: [app], exceptingWindows: excluded)
            filter.includeMenuBar = false
            let config = SCStreamConfiguration()
            config.sourceRect = CGRect(x: drawer.frame.minX - screen.frame.minX, y: screen.frame.maxY - drawer.frame.maxY,
                                       width: drawer.frame.width, height: drawer.frame.height)
            config.width = Int(drawer.frame.width) / 2 * 2
            config.height = Int(drawer.frame.height) / 2 * 2
            config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
            config.ignoreShadowsDisplay = true
            config.showsCursor = false
            config.capturesAudio = false
            let stream = SCStream(filter: filter, configuration: config, delegate: nil)
            let movie = DrawerMovie()
            let output = SCRecordingOutputConfiguration()
            output.outputURL = root.appendingPathComponent("drawer-genie-cycle.mp4")
            try stream.addRecordingOutput(SCRecordingOutput(configuration: output, delegate: movie))
            try await stream.startCapture()
            do {
                try await wait("Drawer recording did not start") { movie.started || movie.error != nil }
                if let error = movie.error { throw error }
                try await Task.sleep(for: .milliseconds(200))
                model.close()
                guard let closing = genieView() else { throw failure("Missing recorded dismissal") }
                try await checkMotionToEndpoint(closing, opening: false)
                try await Task.sleep(for: .milliseconds(200))
                controller.show()
                model.pinned = true
                guard let opening = genieView() else { throw failure("Missing recorded opening") }
                try await checkMotionToEndpoint(opening, opening: true)
                try await Task.sleep(for: .milliseconds(200))
            } catch {
                try? await stream.stopCapture()
                throw error
            }
            try await stream.stopCapture()
            try await wait("Drawer recording did not finish") { movie.finished || movie.error != nil }
            if let error = movie.error { throw error }
            controller.panel?.close()
        }
        func captureGenie(_ genie: FileDrawerGenieTransition, position: FileDrawerPreferences.Position, phase: String,
                          glass: NSVisualEffectView?) throws {
            let width = Int(genie.bounds.width.rounded(.up))
            let height = Int(genie.bounds.height.rounded(.up))
            let textureInfo = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: genie.colorPixelFormat,
                                                                      width: width, height: height, mipmapped: false)
            textureInfo.usage = .renderTarget
            textureInfo.storageMode = .shared
            guard let device = genie.device, let texture = device.makeTexture(descriptor: textureInfo),
                  let buffer = device.makeCommandQueue()?.makeCommandBuffer() else { throw failure("Could not allocate a Genie frame") }
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = texture
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].storeAction = .store
            pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
            genie.renderFrame(to: pass, using: buffer)
            buffer.commit()
            buffer.waitUntilCompleted()
            try require(buffer.status == .completed, "Could not render the Genie taper")
            let rowBytes = width * 4
            var pixels = Data(count: rowBytes * height)
            pixels.withUnsafeMutableBytes { bytes in
                guard let address = bytes.baseAddress else { return }
                texture.getBytes(address, bytesPerRow: rowBytes, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
            }
            let format: CGBitmapInfo = [.byteOrder32Little, .init(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue)]
            guard let data = CGDataProvider(data: pixels as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                      bytesPerRow: rowBytes, space: space, bitmapInfo: format, provider: data,
                                      decode: nil, shouldInterpolate: false, intent: .defaultIntent) else {
                throw failure("Could not decode the rendered Genie frame")
            }
            let bitmap = NSBitmapImageRep(cgImage: image)
            guard let png = bitmap.representation(using: .png, properties: [:]) else { throw failure("Could not encode Genie taper") }
            try png.write(to: root.appendingPathComponent("drawer-genie-\(phase)-\(position.rawValue).png"))
            let geometry = FileDrawerGenieGeometry(size: genie.bounds.size, position: position)
            let vertices = geometry.vertices(at: genie.progress)
            let stride = geometry.columns + 1
            let middle = vertices[(geometry.rows / 2) * stride + geometry.columns / 2]
            let inside = CGPoint(x: CGFloat(middle.x), y: CGFloat(middle.y))
            let anchor = position.anchor
            let outside = CGPoint(x: 0.98 - 0.96 * anchor.x, y: 0.98 - 0.96 * anchor.y)
            func alpha(at point: CGPoint) -> CGFloat {
                let x = min(width - 1, Int(point.x * CGFloat(width)))
                let y = min(height - 1, Int((1 - point.y) * CGFloat(height)))
                return bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0
            }
            if let glass {
                try require(!glass.isHidden && genie.presentsWithTransaction, "Genie stopped compositing the live glass")
                guard let path = (glass.superview?.layer?.mask as? CAShapeLayer)?.path else {
                    throw failure("The \(phase) Genie frame did not mask the native glass")
                }
                func inGlass(_ point: CGPoint) -> CGPoint {
                    CGPoint(x: point.x * glass.bounds.width, y: point.y * glass.bounds.height)
                }
                try require(path.contains(inGlass(inside)) && !path.contains(inGlass(outside)),
                            "The \(phase) glass mask did not follow the Genie outline")
                let interior = (1..<geometry.rows).flatMap { row in
                    (1..<geometry.columns).map { vertices[row * stride + $0] }
                }
                try require(interior.contains { alpha(at: CGPoint(x: CGFloat($0.x), y: CGFloat($0.y))) < 0.1 },
                            "The \(phase) Genie frame covered the glass with a solid background")
                try require(Swift.stride(from: 3, to: pixels.count, by: 4).contains { pixels[$0] > 0 },
                            "The \(phase) Genie frame lost the drawer controls")
            } else {
                try require(alpha(at: inside) > 0.98,
                            "The \(phase) Genie frame lost its solid background")
            }
            try require(alpha(at: outside) < 0.05,
                        "The \(phase) Genie frame did not taper toward \(position.rawValue)")
        }
        var options = settings.committedPreferences.fileDrawer
        options.animation = .genie
        controller.panel?.close()
        for position in FileDrawerPreferences.Position.allCases {
            options.position = position
            options.glass = position != .left && position != .bottom && position != .bottomLeft
            try require(settings.setFileDrawer(options), "Could not save the Genie effect")
            controller.show(on: screen)
            guard let drawer = controller.panel, let opening = genieView(),
                  let content = drawer.contentView, let surface = content.subviews.first?.layer,
                  let material = views(of: NSVisualEffectView.self, in: content).first(where: { $0.blendingMode == .behindWindow }) else {
                throw failure("Genie did not animate opening at " + position.rawValue)
            }
            try require(docked(drawer, at: position), "Drawer did not open at " + position.rawValue)
            let glass = options.glass && !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency ? material : nil
            model.pinned = true
            try await wait("Genie opening did not reach the taper") { (0.43..<0.8).contains(opening.progress) }
            try captureGenie(opening, position: position, phase: "opening", glass: glass)
            try await checkMotionToEndpoint(opening, opening: true)
            try await wait("The live drawer did not finish loading") { !model.busy }
            try require(material.superview?.layer?.mask == nil, "Opening left the live drawer material masked")

            model.close()
            guard let closing = genieView() else { throw failure("Genie did not animate closing") }
            try await wait("Genie closing did not reach the taper") { (0.43..<0.8).contains(closing.progress) }
            try captureGenie(closing, position: position, phase: "closing", glass: glass)
            let progress = closing.progress
            controller.show(on: screen)
            try require(controller.panel === drawer && genieView() === closing && closing.progress == progress,
                        "Reversing Genie replaced the window or restarted the deformation")
            try await checkMotionToEndpoint(closing, opening: true)
            try require(controller.panel === drawer && drawer.isVisible, "The reversed Genie transition lost the drawer")
            try require(surface.opacity == 1, "Reopening did not restore the drawer's live content")
            try require(material.superview?.layer?.mask == nil, "Reversing left the live drawer material masked")

            model.close()
            guard let dismissal = genieView() else { throw failure("Missing final Genie dismissal") }
            try await checkMotionToEndpoint(dismissal, opening: false)
            try require(controller.panel == nil && !drawer.isVisible, "Genie did not finish closing the drawer")
            try require(surface.opacity == 0 && material.superview?.layer?.mask == nil, "Finishing Genie did not clean up the closed drawer")
        }

        if let secondDisplay = NSScreen.screens.first(where: { $0 != screen }) {
            options.position = .topRight
            try require(settings.setFileDrawer(options), "Could not save the corner for the two-display check")
            controller.show(on: screen)
            guard let drawer = controller.panel, let firstMotion = genieView(), drawer.screen == screen else {
                throw failure("The corner drawer did not begin opening on the first display")
            }
            model.pinned = true
            controller.show(on: secondDisplay)
            try await wait("Changing display kept the old mesh or lost the open corner drawer") {
                controller.panel === drawer && drawer.isVisible && drawer.screen == secondDisplay &&
                    firstMotion.superview == nil && docked(drawer, at: .topRight)
            }
            drawer.close()
            print("PASS file drawer changed physical display during a corner opening")
        } else {
            print("SKIP file drawer display transfer: one display available")
        }

        if #available(macOS 14.4, *), !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency {
            var adaptive = FileDrawerPreferences()
            adaptive.enabled = true
            adaptive.defaultDirectoryPath = options.defaultDirectoryPath
            adaptive.remembersLastLocation = options.remembersLastLocation
            var tall = adaptive
            tall.fitsDisplayWidth = false
            tall.fitsDisplayHeight = false
            tall.width = tall.minimumWidth
            tall.height = tall.maximumHeight
            tall.transparency /= 2
            var wide = tall
            wide.maximumWidth = FileDrawerPreferences.supportedWidths.upperBound
            wide.width = min(screen.visibleFrame.width * 0.72, wide.maximumWidth)
            wide.height = wide.minimumHeight
            wide.transparency = adaptive.transparency
            for (layout, sizing) in [("adaptive", adaptive), ("tall", tall), ("wide", wide)] {
                let positions: [FileDrawerPreferences.Position] = layout == "adaptive"
                    ? FileDrawerPreferences.Position.allCases : [.left, .right, .top, .topRight]
                for position in positions {
                    var fixture = sizing
                    fixture.position = position
                    try require(settings.setFileDrawer(fixture), "Could not configure \(layout) drawer")
                    try await checkCompositedGlass(layout: layout, position: position, opening: true)
                    try await checkCompositedGlass(layout: layout, position: position, opening: false)
                }
            }
            try require(settings.setFileDrawer(tall), "Could not configure active resize")
            controller.show()
            guard let old = genieView(), let window = controller.panel else { throw failure("Missing Genie before resize") }
            model.pinned = true
            try require(settings.setFileDrawer(wide), "Could not resize an opening drawer")
            let expected = wide.panelFrame(in: screen.visibleFrame)
            try await wait("Resizing left a stale Genie frame or mask on the drawer") {
                old.superview == nil && abs(window.frame.width - expected.width) < 1 && abs(window.frame.height - expected.height) < 1 &&
                window.contentView.map {
                    views(of: NSVisualEffectView.self, in: $0).allSatisfy { $0.superview?.layer?.mask == nil }
                } == true
            }
            window.close()
            var constrained = adaptive
            constrained.fitsDisplayHeight = false
            constrained.maximumHeight = FileDrawerPreferences.supportedHeights.upperBound
            constrained.height = constrained.maximumHeight
            constrained.position = .top
            let topFrame = constrained.panelFrame(in: screen.visibleFrame)
            try require(settings.setFileDrawer(constrained), "Could not configure a full-height drawer")
            controller.show(on: screen)
            guard let sameFrameDrawer = controller.panel, let staleAnchor = genieView() else {
                throw failure("Missing Genie with the top anchor")
            }
            model.pinned = true
            constrained.position = .bottom
            if constrained.panelFrame(in: screen.visibleFrame) == topFrame {
                try require(settings.setFileDrawer(constrained), "Could not change the full-height drawer anchor")
                try await wait("A position change with the same frame did not retire its Genie") {
                    staleAnchor.superview == nil && staleAnchor.progress > 0 &&
                        controller.panel === sameFrameDrawer && docked(sameFrameDrawer, at: .bottom)
                }
            }
            sameFrameDrawer.close()
            if #available(macOS 15, *) {
                try require(settings.setFileDrawer(adaptive), "Could not configure adaptive recording")
                try await recordDrawerCycle()
            }
        } else {
            print("SKIP composited Genie: own-window capture needs macOS 14.4+ with glass available")
        }

        for animation in [FileDrawerPreferences.Animation.slide, .scale] {
            options.position = animation == .slide ? .bottomLeft : .topRight
            options.animation = animation
            try require(settings.setFileDrawer(options), "Could not save the drawer effect")
            controller.show(on: screen)
            guard let drawer = controller.panel, let layer = drawer.contentView?.subviews.first?.layer else {
                throw failure("Missing drawer for " + animation.rawValue)
            }
            model.pinned = true
            try await wait("The drawer did not finish opening") { layer.animation(forKey: "drawerVisibility") == nil }
            model.close()
            let group = layer.animation(forKey: "drawerVisibility") as? CAAnimationGroup
            let motion = group?.animations?.compactMap { $0 as? CABasicAnimation }.first { $0.keyPath == "transform" }
            guard let end = (motion?.toValue as? NSValue)?.caTransform3DValue else {
                throw failure("Missing closing transform for " + animation.rawValue)
            }
            if animation == .scale {
                let cornerX = layer.bounds.width * (1 - layer.anchorPoint.x)
                let cornerY = layer.bounds.height * (1 - layer.anchorPoint.y)
                let scaledX = end.m11 * cornerX + end.m41
                let scaledY = end.m22 * cornerY + end.m42
                try require(abs(end.m11 - 0.7) < 0.001 && abs(end.m22 - 0.7) < 0.001 &&
                            abs(scaledX - cornerX) < 0.01 && abs(scaledY - cornerY) < 0.01,
                            "Scale did not hold the top-right corner (\(scaledX), \(scaledY)) vs (\(cornerX), \(cornerY))")
            } else {
                try require(end.m41 < 0 && end.m42 < 0 && abs(hypot(end.m41, end.m42) - 8) < 0.01,
                            "Slide did not move eight points toward the bottom-left corner")
            }
            controller.show(on: screen)
            try await wait("Reversing the effect lost the drawer") {
                controller.panel === drawer && drawer.isVisible && layer.animation(forKey: "drawerVisibility") == nil
            }
            if animation == .slide { drawer.close() }
        }

        options.animation = .genie
        try require(settings.setFileDrawer(options), "Could not restore the Genie effect")
        let stored = FileMintPreferencesStore(fileURL: root.appendingPathComponent("fixture-preferences.json")).load()
        try require(stored.fileDrawer.animation == .genie, "The saved animation did not survive readback")
        model.close()
        try require(genieView() != nil, "Missing closing transition to interrupt")
        reduceMotionOverride = true
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        try require(controller.panel == nil && !model.presented, "Reduce Motion did not finish an active dismissal")
        controller.show()
        try require(controller.panel?.isVisible == true && genieView() == nil, "Reduce Motion did not skip opening animation")
        print("PASS drawer animations: eight Genie positions, interruption, diagonal Slide and Scale, persistence and Reduce Motion")
    }

    func turnOffLocationMemory() async throws {
        let owner = NSWindow(contentRect: NSRect(x: 80, y: 80, width: 700, height: 640),
                             styleMask: [.titled, .closable], backing: .buffered, defer: false)
        owner.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: FileDrawerSettingsPane().environmentObject(settings).fileMintTheme())
        host.sizingOptions = []
        owner.contentView = host
        defer {
            owner.close()
            model.window?.makeKeyAndOrderFront(nil)
        }
        try await focusSettings(owner, for: "location memory")
        try await wait("Drawer settings did not expose separate browsing and root access controls") {
            owner.isKeyWindow && axElement("drawer.chooseDefaultLocation", in: host) != nil &&
                axElement("diskRootAccess.authorize", in: host) != nil
        }
        try await press("drawer.remembersLastLocation", in: host)
        try await wait("The Remember Last Location switch did not persist its off state") {
            !settings.committedPreferences.fileDrawer.remembersLastLocation
        }
    }

    func checkDimensionEditors() async throws {
        guard let drawer = model.window, let screen = drawer.screen, let content = drawer.contentView,
              let handle = widthGrip(in: content) else { throw failure("Missing drawer for size settings") }
        model.pinned = true
        var setup = settings.committedPreferences.fileDrawer
        setup.fitsDisplayWidth = true
        setup.fitsDisplayHeight = true
        try require(settings.setFileDrawer(setup), "Could not enable automatic size before testing manual edits")
        let owner = NSWindow(contentRect: NSRect(x: 80, y: 80, width: 650, height: 620),
                             styleMask: [.titled, .closable], backing: .buffered, defer: false)
        owner.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: VStack {
            FileDrawerDimensionControls(axis: .horizontal)
            FileDrawerDimensionControls(axis: .vertical)
        }.padding().environmentObject(settings).fileMintTheme())
        host.sizingOptions = []
        owner.contentView = host
        try await focusSettings(owner, for: "size settings")
        defer { owner.close() }

        // Exercise the production settings controls and their real AppKit field editor.
        func edit(_ id: String, _ number: Int, pressReturn: Bool = true) async throws {
            try await wait("Missing size setting " + id) { axElement(id, in: host) != nil }
            guard let node = axElement(id, in: host), node.responds(to: NSSelectorFromString("accessibilityFrame")),
                  let frame = (node.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue else {
                throw failure("Missing size field frame " + id)
            }
            host.layoutSubtreeIfNeeded()
            let point = owner.convertPoint(fromScreen: NSPoint(x: frame.midX, y: frame.midY))
            let fields = views(of: NSTextField.self, in: host).filter(\.isEditable)
            let target = (node as? NSTextField) ?? fields.first {
                $0.accessibilityIdentifier() == id || $0.convert($0.bounds, to: nil).contains(point)
            }
            if let target {
                target.selectText(nil)
            } else if node.responds(to: NSSelectorFromString("setAccessibilityFocused:")) {
                node.setValue(true, forKey: "accessibilityFocused")
            } else { throw failure("No focusable control for \(id): AX=\(type(of: node)), native fields=\(fields.count), frame=\(frame)") }
            func activeEditor() -> NSTextView? {
                guard let editor = owner.firstResponder as? NSTextView else { return nil }
                if let target, target.currentEditor() !== editor { return nil }
                return editor
            }
            do { try await wait("Editor did not acquire focus") { activeEditor() != nil } }
            catch {
                let responder = owner.firstResponder.map { String(describing: type(of: $0)) } ?? "nil"
                throw failure("\(id): key=\(owner.isKeyWindow), AX=\(type(of: node)), native=\(target != nil), fields=\(fields.count), responder=\(responder), frame=\(frame)")
            }
            guard let editor = activeEditor() else { throw failure("Missing editor for " + id) }
            editor.insertText(String(number), replacementRange: NSRange(location: 0, length: (editor.string as NSString).length))
            if pressReturn {
                guard let key = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                    timestamp: 0, windowNumber: owner.windowNumber, context: nil, characters: "\r",
                    charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36) else { throw failure("Missing Return event") }
                owner.sendEvent(key)
            } else {
                owner.makeFirstResponder(nil)
            }
        }
        let oldWidth = settings.committedPreferences.fileDrawer.width
        try await edit("drawer.width", 702)
        try await wait("An out-of-range width was silently clamped or accepted") {
            let p = settings.committedPreferences.fileDrawer
            guard let apply = axElement("drawer.applyWidths", in: host),
                  apply.responds(to: NSSelectorFromString("isAccessibilityEnabled")) else { return false }
            return apply.value(forKey: "accessibilityEnabled") as? Bool == false && p.fitsDisplayWidth && p.width == oldWidth
        }
        try await edit("drawer.maximumWidth", 720)
        try await wait("Raising the limit did not apply the user's pending fixed width") {
            let p = settings.committedPreferences.fileDrawer
            return p.maximumWidth == 720 && p.width == 702 && !p.fitsDisplayWidth && !handle.isHidden &&
                abs(drawer.frame.width - min(screen.visibleFrame.width - 12, 702)) < 1
        }
        try await edit("drawer.width", 572)
        try await wait("Entering a fixed width did not resize the open drawer or leave automatic mode") {
            let p = settings.committedPreferences.fileDrawer
            return !p.fitsDisplayWidth && p.width == 572 && !handle.isHidden &&
                abs(drawer.frame.width - min(screen.visibleFrame.width - 12, 572)) < 1
        }
        try await edit("drawer.minimumHeight", 590)
        try await edit("drawer.maximumHeight", 674)
        try await wait("Height limits did not bound adaptive sizing") {
            let p = settings.committedPreferences.fileDrawer
            let height = min(screen.visibleFrame.height - 12, min(674, max(590, (screen.visibleFrame.height * 0.72).rounded())))
            return p.fitsDisplayHeight && p.minimumHeight == 590 && p.maximumHeight == 674 &&
                abs(drawer.frame.height - height) < 1 && abs(drawer.frame.midY - screen.visibleFrame.midY) <= 1
        }
        try await edit("drawer.height", 631, pressReturn: false)
        try await wait("Ending height editing did not save a fixed drawer") {
            let p = settings.committedPreferences.fileDrawer
            return !p.fitsDisplayHeight && p.height == 631 && abs(drawer.frame.height - min(screen.visibleFrame.height - 12, 631)) < 1
        }
        let saved = FileMintPreferencesStore(fileURL: root.appendingPathComponent("fixture-preferences.json")).load().fileDrawer
        try require(saved.width == 572 && saved.height == 631 && saved.minimumHeight == 590 && saved.maximumHeight == 674,
                    "Size changes from the settings controls were not persisted")
        drawer.close()
        controller.show()
        try await wait("Reopened drawer ignored the sizes entered in settings") {
            guard let panel = controller.panel, panel !== drawer, let display = panel.screen else { return false }
            return abs(panel.frame.width - min(display.visibleFrame.width - 12, 572)) < 1 &&
                abs(panel.frame.height - min(display.visibleFrame.height - 12, 631)) < 1 &&
                abs(panel.frame.midY - display.visibleFrame.midY) <= 1
        }
    }

    func checkFileArrows() async throws {
        let base = root.appendingPathComponent("ArrowNavigation", isDirectory: true)
        let subfolder = base.appendingPathComponent("Subfolder", isDirectory: true)
        try FileManager.default.createDirectory(at: subfolder, withIntermediateDirectories: true)
        // The drawer displays the standardized path for the /private/tmp fixture.
        let expectedDirectoryPath = base.standardizedFileURL.path
        for index in 0..<50 {
            let name = String(format: "Item-%02d.txt", index)
            try Data().write(to: base.appendingPathComponent(name))
        }
        model.foldersFirst = true
        model.openFolder(base)
        try await wait("File arrow fixture did not load its folder") { model.entries.count == 51 && !model.busy }
        model.pinned = true
        guard let panel = model.window, let content = panel.contentView else { throw failure("Missing file arrow fixture window") }
        func arrow(_ key: UInt16, modifiers: NSEvent.ModifierFlags = []) throws {
            let characters: [UInt16: String] = [123: "\u{f702}", 124: "\u{f703}", 125: "\u{f701}", 126: "\u{f700}"]
            guard let list = views(of: NSCollectionView.self, in: content).first, panel.firstResponder === list,
                  let character = characters[key],
                  let event = NSEvent.keyEvent(with: .keyDown, location: .zero,
                      modifierFlags: modifiers.union([.numericPad, .function]),
                      timestamp: 0, windowNumber: panel.windowNumber, context: nil, characters: character,
                      charactersIgnoringModifiers: character, isARepeat: false, keyCode: key) else {
                throw failure("File collection did not have keyboard focus")
            }
            list.keyDown(with: event)
        }
        func waitForArrowScroll(to index: Int) async throws {
            let path = IndexPath(item: index, section: 0)
            try await wait("Arrow did not scroll item \(index) into view") {
                guard let list = views(of: NSCollectionView.self, in: content).first else { return false }
                return list.selectionIndexPaths == [path] && list.indexPathsForVisibleItems().contains(path)
            }
        }
        func checkDirectoryCopy(at index: Int) async throws {
            guard let list = views(of: NSCollectionView.self, in: content).first else { throw failure("Missing full file list") }
            let scenario = "\(model.viewMode) row \(index), \(model.selection.count) selected"
            try require(model.directory?.path == expectedDirectoryPath, "Unexpected displayed folder in \(scenario)")
            let selection = model.selection
            let menu = try rowMenu(in: list, at: index).menu
            try require(model.selection == selection, "Right-click changed the selected rows in \(scenario)")
            // Each layout copies the same path. Require a fresh write to the isolated pasteboard.
            pasteboard.clearContents()
            menu.performActionForItem(at: menu.indexOfItem(withTag: FileDrawerAction.copyDirectoryPath.rawValue))
            try await wait("No path copied in \(scenario)") { pasteboard.string(forType: .string) != nil }
            try require(pasteboard.string(forType: .string) == expectedDirectoryPath, "Wrong folder path copied in \(scenario)")
            try require(model.selection == selection, "Copy lost the selected rows in \(scenario)")
        }
        guard let entry = model.entries.first(where: { $0.name == "Subfolder" }) else { throw failure("Missing arrow folder") }
        func checkDirectDrag() throws {
            guard let list = views(of: NSCollectionView.self, in: content).first,
                  let owner = list.delegate as? FileDrawerBrowser.Coordinator else {
                throw failure("Missing row drag source")
            }
            let folder = IndexPath(item: 0, section: 0), file = IndexPath(item: 1, section: 0)
            func mouse(_ type: NSEvent.EventType, _ path: IndexPath) throws -> NSEvent {
                guard let cell = list.item(at: path) else { throw failure("Missing drag row") }
                let x = cell.view.bounds.midX + (type == .leftMouseDown ? 0 : 8)
                let point = cell.view.convert(NSPoint(x: x, y: cell.view.bounds.midY), to: nil)
                guard let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                                                     timestamp: 0, windowNumber: panel.windowNumber, context: nil,
                                                     eventNumber: 1, clickCount: 1, pressure: 1) else {
                    throw failure("Could not make drag event")
                }
                return event
            }
            let changeCount = pasteboard.changeCount
            list.selectionIndexPaths = [file]
            let down = try mouse(.leftMouseDown, folder)
            let hit = content.hitTest(down.locationInWindow)
            try require(hit?.acceptsFirstMouse(for: down) == true && hit?.isDescendant(of: list) == true,
                        "Drawer row did not receive the initial press")
            panel.sendEvent(down)
            panel.sendEvent(try mouse(.leftMouseDragged, folder))
            guard let one = owner.drag else { throw failure("Cannot pick up an unselected row") }
            try require(one.items == [entry] && model.isCurrentDrag(one), "Unselected pickup dragged the previous selection")
            // Release during asynchronous validation. No native session may start.
            panel.sendEvent(try mouse(.leftMouseUp, folder))
            try require(!model.dragging && owner.drag == nil, "Early release kept a drag alive")
            list.selectionIndexPaths = [file, folder]
            panel.sendEvent(try mouse(.leftMouseDown, file))
            panel.sendEvent(try mouse(.leftMouseDragged, file))
            guard let batch = owner.drag else { throw failure("Cannot pick up a selected row") }
            defer { owner.cancelPreparation(); list.selectionIndexPaths = []; owner.syncSelection(list) }
            let expected = [subfolder, base.appendingPathComponent("Item-00.txt")].map { $0.standardizedFileURL.path }
            let exported = FileDrawerDrag.items(batch.items, at: .zero, exportable: true)
            let local = FileDrawerDrag.items(batch.items, at: .zero, exportable: false)
            let board = NSPasteboard.withUniqueName()
            defer { board.releaseGlobally() }
            try require(exported.count == 2 && board.writeObjects(exported.compactMap { $0.item as? NSURL }),
                        "Direct drag could not write both URLs to the private pasteboard")
            let received = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
            try require(received?.map { $0.standardizedFileURL.path } == expected,
                        "Direct drag did not publish the whole selection as ordered file URLs")
            try require(local.count == 2 && local.allSatisfy { ($0.item as? NSPasteboardItem)?.types == [FileDrawerDrag.localType] },
                        "Internal-only drag exposed a URL")
            try require(model.isCurrentDrag(batch) && pasteboard.changeCount == changeCount && model.collection.items.isEmpty,
                        "Direct drag changed clipboard or collection state")
            model.selection = [entry.url]
            try require(!model.isCurrentDrag(batch), "A changed selection kept a pending drag alive")
            list.keyDown(with: try drawerKeyEvent("\u{1b}", 53, [], in: panel))
            try require(!model.dragging && owner.drag == nil && model.presented, "Escape did not cancel drag preparation")
            panel.sendEvent(try mouse(.leftMouseUp, file))
        }
        for (mode, height) in [(FileDrawerViewMode.list, 39), (.icons, 100), (.compact, 28)] {
            model.setViewMode(mode)
            model.selection = []
            try await wait("File collection did not show the full arrow fixture") {
                guard let list = views(of: NSCollectionView.self, in: content).first, list.numberOfItems(inSection: 0) == 51,
                      list.selectionIndexPaths.isEmpty,
                      list.collectionViewLayout?.layoutAttributesForItem(at: IndexPath(item: 0, section: 0))?.size.height == CGFloat(height)
                else { return false }
                return panel.makeFirstResponder(list)
            }
            try checkDirectDrag()
            try require(!model.dragging && model.selection.isEmpty, "Cancelling drag blocked the next gesture")
            try arrow(126)
            try require(model.selectedEntries.first?.name == "Item-49.txt", "Up from no selection did not choose the last item")
            try await waitForArrowScroll(to: 50)
            try await checkDirectoryCopy(at: 50)
            try arrow(125)
            try require(model.selection == [entry.url], "Down did not wrap from the last item to the first")
            try await waitForArrowScroll(to: 0)
            try await checkDirectoryCopy(at: 0)
            try arrow(126)
            try require(model.selectedEntries.first?.name == "Item-49.txt", "Up did not wrap from the first item to the last")
            try await waitForArrowScroll(to: 50)

            model.selection = []
            try arrow(125)
            try require(model.selection == [entry.url], "Down did not start at the first visible folder")
            try arrow(125)
            try require(model.selectedEntries.first?.name == "Item-00.txt", "Down did not follow the visible sort order")
            if mode == .list {
                try arrow(125, modifiers: .shift)
                try require(model.selectedEntries.map(\.name) == ["Item-00.txt", "Item-01.txt"],
                            "Shift-Down did not extend the file list selection")
                try await checkDirectoryCopy(at: 1)
                try arrow(126, modifiers: .shift)
                try require(model.selectedEntries.map(\.name) == ["Item-00.txt"],
                            "Reversing Shift-Down did not restore the original item")
            }
            try arrow(124)
            try require(!model.busy && model.directory?.path == entry.url.deletingLastPathComponent().path,
                        "Right on a regular file navigated away")
            try arrow(126)
            try arrow(124)
            try await wait("Right did not enter the selected folder") { !model.busy && model.directory == entry.url }
            try await wait("Empty folder did not reach the native list") {
                views(of: NSCollectionView.self, in: content).first?.numberOfItems(inSection: 0) == 0
            }
            try arrow(123)
            try await wait("Left did not return to the parent and select the departed folder") {
                !model.busy && model.entries.count == 51 && model.selection == [entry.url]
            }
        }

        print("PASS drawer direct drag: unselected row, ordered mixed selection, internal-only writers and cancellation in all views")
        print("PASS drawer current folder menu on file, folder and multi-selection in a full listing")
        model.query = "Item-0"
        try await wait("Filtered arrow fixture did not show ten files") {
            !model.isSearching && model.selection.isEmpty &&
                views(of: NSCollectionView.self, in: content).first?.numberOfItems(inSection: 0) == 10
        }
        try arrow(126)
        try arrow(125)
        try require(model.selectedEntries.first?.name == "Item-00.txt", "Down wrapped to an item outside the filtered results")
        try arrow(126)
        try require(model.selectedEntries.first?.name == "Item-09.txt", "Up wrapped to an item outside the filtered results")

        // Simulate a completed handoff without sending fixture files to the user's Trash.
        let removed = model.visibleEntries[4]
        let staged = root.appendingPathComponent(removed.name)
        for (key, index, name) in [(UInt16(125), 4, "Item-05.txt"), (UInt16(126), 2, "Item-02.txt")] {
            model.selection = [removed.url]
            try await waitForArrowScroll(to: 4)
            try FileManager.default.moveItem(at: removed.url, to: staged)
            model.refreshAfterTrash([removed], completed: 1)
            try await wait("Trash did not select the previous visible file") {
                !model.busy && !model.isSearching && model.visibleEntries.count == 9 &&
                    model.selectedEntries.first?.name == "Item-03.txt"
            }
            try await waitForArrowScroll(to: 3)
            try arrow(key)
            try require(model.selectedEntries.first?.name == name, "Arrow restarted the filtered list after Trash")
            try await waitForArrowScroll(to: index)
            try FileManager.default.moveItem(at: staged, to: removed.url)
            model.refresh()
            try await wait("Could not restore the filtered Trash fixture") {
                !model.busy && !model.isSearching && model.visibleEntries.count == 10
            }
        }
        print("PASS drawer Trash navigation: Down and Up continued from the previous visible file")
        model.query = ""
        try await wait("Clearing the arrow filter did not restore the list") {
            !model.isSearching && model.visibleEntries.count == 51
        }
        print("PASS drawer file arrows: wrap and scroll in three layouts and wrap within filtered results")

        // A same-name replacement is a different object, even in the same parent.
        model.navigate(entry.url)
        try await wait("Could not reenter the test subfolder") { !model.busy && model.directory == entry.url }
        try FileManager.default.moveItem(at: subfolder, to: base.appendingPathComponent("Original", isDirectory: true))
        try FileManager.default.createDirectory(at: subfolder, withIntermediateDirectories: false)
        model.up()
        try await wait("Returning to the parent selected a replacement folder") {
            !model.busy && model.entries.count == 52 && model.selection.isEmpty
        }

    }
}
