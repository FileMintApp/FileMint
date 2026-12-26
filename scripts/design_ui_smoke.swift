import AppKit
import SwiftUI
import ImageIO
import ScreenCaptureKit
import CoreGraphics
import CoreText
import Darwin
import FileMintCore
import FileMintImages

/// Runs production views/models/coordinators with an isolated store. It does not
/// run the app delegate, register login items, start update checks or install Finder.
@main
@MainActor
final class DesignUISmoke: NSObject, NSApplicationDelegate {
    private var window: NSWindow!
    private var model: PreferencesModel!
    private var coordinator: FileOperationCoordinator!
    private var resourceController: ResourceToolsController!
    private var updater: UpdateModel!
    private var updateBody: String?
    private var quickSearch: QuickSearchPanelController?
    private var fixtureRoot: URL!

    static func main() {
        let app = NSApplication.shared
        if CommandLine.arguments.contains("--verify-background") {
            guard app.setActivationPolicy(.prohibited), app.activationPolicy() == .prohibited else {
                print("FAIL background QA could not prohibit activation")
                exit(1)
            }
        } else {
            NativeQADisplay.install()
            app.setActivationPolicy(.regular)
        }
        let delegate = DesignUISmoke()
        app.delegate = delegate
        app.run()
        withExtendedLifetime(delegate) {}
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do { try prepare() }
        catch { print("FAIL isolated UI setup: \(error)"); exit(1) }
    }

    private func prepare() throws {
        guard let path = Bundle.main.object(forInfoDictionaryKey: "FixturePath") as? String else { throw ResourceError.failed }
        let base = URL(fileURLWithPath: path, isDirectory: true)
        let drawerCadence = CommandLine.arguments.contains("--verify-file-drawer-cadence")
        let layoutOnly = CommandLine.arguments.contains("--verify-drawer-layout")
        let verifyDrawer = layoutOnly || CommandLine.arguments.contains("--verify-file-drawer")
        let collectionDrag = CommandLine.arguments.contains("--verify-collection-drag")
        let background = CommandLine.arguments.contains("--verify-background")
        let automatic = background || drawerCadence || verifyDrawer || collectionDrag || ["--verify-automation", "--verify-updates", "--capture-website"].contains {
            CommandLine.arguments.contains($0)
        }
        let root: URL
        if automatic {
            // Keep the normal-layout fixture's displayed destination short.
            // Adding isolation must not turn it into the separate long-path case.
            let prefix = CommandLine.arguments.contains("--capture-website") ? "Studio" : "FileMintDesignQA"
            var pattern = Array("/private/tmp/\(prefix).XXXXXX".utf8CString)
            guard let directory = mkdtemp(&pattern) else { throw ResourceError.failed }
            let temporary = URL(fileURLWithPath: String(cString: directory), isDirectory: true)
            // Compare paths in the same spelling as FileDrawerDirectory on
            // systems where resolving /private/tmp yields /tmp.
            root = background ? temporary.resolvingSymlinksInPath() : temporary
            guard let icon = Bundle.main.url(forResource: "QAAppIcon", withExtension: "png") else { throw ResourceError.failed }
            try FileManager.default.copyItem(at: icon, to: root.appendingPathComponent("AppIcon.png"))
            print("QA_RUNTIME_ROOT \(root.path)")
        } else { root = base }
        fixtureRoot = root
        for i in 0..<2 { try fixture(root.appendingPathComponent(i == 0 ? "Mountain.png" : "Lake.png"), variant: i) }
        var preferences = FileMintPreferences.default
        preferences.monitoredFolderURLs = [root]
        preferences.language = CommandLine.arguments.contains("--english") ? .english : .chinese
        if CommandLine.arguments.contains("--dark") { preferences.appearance = .dark }
        if CommandLine.arguments.contains("--light") { preferences.appearance = .light }
        preferences.fileTools.isEnabled = true
        // Finder remains off; explicit main-app selection must still work.
        preferences.resourceTools.isEnabled = false
        preferences.launchAtLogin = false
        preferences.automaticallyChecksForUpdates = false
        preferences.revealAfterCreation = false
        if background {
            preferences.fileDrawer.enabled = true
            preferences.fileDrawer.shortcut.isEnabled = false
            preferences.fileDrawer.remembersLastLocation = false
            preferences.fileDrawer.autoPreview = false
        }
        if CommandLine.arguments.contains("--templates") {
            for (id, name, filename, content) in [("meeting", "会议纪要", "会议.md", "# 会议\n"),
                                                  ("weekly", "工作周报", "周报.md", "# 周报\n")] {
                preferences.templates.append(try TemplateCatalog.customTemplate(name: name, fileExtension: "md", content: content,
                    id: id, in: preferences.templates, suggestedFileName: filename))
            }
        }
        if CommandLine.arguments.contains("--long-templates") {
            for number in 1...160 {
                preferences.templates.append(FileTemplate(id: "scroll-\(number)", displayName: "Scroll template \(number)",
                    suggestedFileName: "Example-\(number).txt", group: "QA", content: "Fixture \(number)", rank: 1000 + number))
            }
        }
        let file = root.appendingPathComponent("fixture-preferences.json")
        let favoriteFile = root.appendingPathComponent("fixture-favorites.json")
        let favoriteStore = FavoriteLocationsStore(file: favoriteFile)
        let example = try FileMoveItem.capture(root.appendingPathComponent("Mountain.png"))
        let lake = try FileMoveItem.capture(root.appendingPathComponent("Lake.png"))
        var favoritesCatalog = FavoriteLocationsCatalog()
        _ = try favoritesCatalog.add([
            FavoriteLocation(url: example.source,
                bookmark: try example.source.bookmarkData(options: .withSecurityScope,
                    includingResourceValuesForKeys: nil, relativeTo: nil),
                // Simulate a saved favorite from before the volume was remounted.
                device: example.device + 37, inode: example.inode, createdAt: example.createdAt,
                kind: .file, name: "Mountain.png", group: "设计", isPinned: true),
            FavoriteLocation(url: lake.source,
                bookmark: try lake.source.bookmarkData(options: .withSecurityScope,
                    includingResourceValuesForKeys: nil, relativeTo: nil), device: lake.device,
                inode: lake.inode, kind: .file, name: "Lake.png", group: "工作"),
            FavoriteLocation(url: root.appendingPathComponent("Missing.pdf"), bookmark: Data([7, 8, 9]),
                device: example.device, inode: UInt64.max - 1, kind: .file, name: "Missing.pdf", group: "资料")
        ])
        try favoriteStore.save(favoritesCatalog)
        let favoriteModel = FavoriteLocationsModel(store: favoriteStore)
        let store = FileMintPreferencesStore(fileURL: file)
        if CommandLine.arguments.contains("--resume-fixture") { preferences = store.load() }
        else { try store.save(preferences) }
        model = PreferencesModel(store: store, documentTemplates: DocumentTemplateStore(directory: root.appendingPathComponent("template-assets")))
        if background {
            Task {
                do {
                    await favoriteModel.waitUntilLoaded()
                    try checkFinderPathBarEvents()
                    try await checkFinderPathBarDispatch(root: root)
                    try await checkBackgroundDrawer(settings: model, favorites: favoriteModel, root: root)
                    try await checkBackgroundCreation(settings: model, root: root)
                    try await checkBackgroundSearch(favorites: favoriteModel)
                    guard !NSApp.isActive, NSApp.activationPolicy() == .prohibited,
                          NSApp.keyWindow == nil, !NSApp.windows.contains(where: \.isVisible) else {
                        throw ResourceError.failed
                    }
                    print("PASS background workflows: no visible windows or keyboard focus")
                    exit(0)
                } catch {
                    print("FAIL background workflows: \(error)")
                    exit(1)
                }
            }
            return
        }
        model.selectedPane = CommandLine.arguments.contains("--open-with") ? .openWith : .resourceTools
        if CommandLine.arguments.contains("--templates") { model.selectedPane = .fileTypes }
        if CommandLine.arguments.contains("--general") { model.selectedPane = .general }
        if CommandLine.arguments.contains("--favorites") { model.selectedPane = .favoriteLocations }
        resourceController = ResourceToolsController(preferencesFile: file)
        coordinator = FileOperationCoordinator(store: PendingFileMoveStore(file: root.appendingPathComponent("pending.json")),
            tickets: FileOperationTicketStore(directory: root.appendingPathComponent("tickets")), preferencesFile: file,
            aliasAccessStore: DesktopAliasAccessStore(file: root.appendingPathComponent("aliases.json")),
            desktopDirectory: root, resourceController: resourceController)
        if let icon = NSImage(contentsOf: root.appendingPathComponent("AppIcon.png")) { NSApp.applicationIconImage = icon }
        if CommandLine.arguments.contains("--verify-updates") || CommandLine.arguments.contains("--updates") {
            guard let notesURL = Bundle.main.url(forResource: "UpdateReleaseNotes", withExtension: "md") else {
                throw ResourceError.failed
            }
            updateBody = try String(contentsOf: notesURL, encoding: .utf8)
            updater = UpdateModel(preferencesModel: model, checkRelease: { [weak self] current in
                try Self.updateFixture(body: self?.updateBody, current: current)
            })
            model.selectedPane = .about
        } else {
            updater = UpdateModel(preferencesModel: model, checkRelease: { _ in nil })
        }
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1040, height: 720),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = "FileMint Design QA"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.backgroundColor = FileMintStyle.backgroundNS
        window.contentMinSize = NSSize(width: 960, height: 680)
        window.isReleasedWhenClosed = false
        let coordinator = coordinator!
        let quickSearch = QuickSearchPanelController(openSettings: { [weak self] pane in
            self?.model.selectedPane = pane
            self?.window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }, chooseImages: { coordinator.chooseImages(for: $0) })
        self.quickSearch = quickSearch
        let hostingView = NSHostingView(rootView: ContentView(launchResourceTool: { coordinator.chooseImages(for: $0) },
            favoriteLocations: favoriteModel, quickSearch: quickSearch)
            .environmentObject(model).environmentObject(updater).fileMintTheme())
        hostingView.sizingOptions = []
        window.contentView = hostingView
        window.center()
        window.makeKeyAndOrderFront(nil)
        if CommandLine.arguments.contains("--minimum") { minimum() }
        let bar = NSMenu()
        let app = NSMenuItem()
        let actions = NSMenu()
        for (title, selector) in [("中文 / English", #selector(language)), ("Light / Dark", #selector(appearance)),
                                  ("Follow System", #selector(systemAppearance)),
                                  ("Minimum size", #selector(minimum)), ("Creation panel", #selector(creation)),
                                  ("Clipboard image fixture", #selector(clipboardImage)),
                                  ("Clipboard text fixture", #selector(clipboardText)),
                                  ("Quit fixture", #selector(quit))] {
            let item = NSMenuItem(title: title, action: selector, keyEquivalent: "")
            item.target = self
            actions.addItem(item)
        }
        app.submenu = actions
        bar.addItem(app)
        NSApp.mainMenu = bar
        NSApp.activate(ignoringOtherApps: true)
        print("READY isolated FileMint UI: \(root.path)")
        if CommandLine.arguments.contains("--capture-website") {
            Task { @MainActor in
                do {
                    guard #available(macOS 14.4, *) else { throw ResourceError.failed }
                    try await waitForSettingsReady()
                    try await captureWebsite(root: root, favorites: favoriteModel, search: quickSearch)
                    print("PASS website window captures")
                    fflush(nil)
                    NSApp.terminate(nil)
                } catch {
                    print("FAIL website captures: \(error)")
                    fflush(nil)
                    exit(1)
                }
            }
            return
        }
        if collectionDrag {
            Task { @MainActor in
                do {
                    try await waitForSettingsReady()
                    try await checkCollectionDrag(root: root, favorites: favoriteModel)
                    print("PASS external collection drop: independent sources and matching copies")
                    fflush(nil)
                    NSApp.terminate(nil)
                } catch { print("FAIL external collection drop"); fflush(nil); exit(1) }
            }
            return
        }
        if verifyDrawer || drawerCadence {
            Task { @MainActor in
                do {
                    try await waitForSettingsReady()
                    if drawerCadence {
                        try await checkFileDrawerCadence(settings: model, favorites: favoriteModel, root: root)
                        print("PASS file drawer cadence: visible Genie endpoints and presentation samples")
                    } else if layoutOnly {
                        try await checkFileDrawer(settings: model, favorites: favoriteModel, root: root, layoutOnly: true)
                        print("PASS isolated drawer layout")
                    } else {
                        try await checkFileDrawer(settings: model, favorites: favoriteModel, root: root)
                        print("PASS file drawer: shortcut toggling, absolute path menus, verified row navigation, scoped creation and Quick Look")
                    }
                    fflush(nil)
                    NSApp.terminate(nil)
                } catch {
                    print("FAIL file drawer: \(error)"); fflush(nil); exit(1)
                }
            }
            return
        }
        if CommandLine.arguments.contains("--verify-creation-layout") {
            Task { @MainActor in
                do {
                    try await checkCreationLayout(root: root)
                    print("PASS creation panel layout: compact image/text/document forms and live action controls")
                    fflush(nil)
                    NSApp.terminate(nil)
                } catch {
                    print("FAIL creation panel layout: \(error)")
                    fflush(nil)
                    exit(1)
                }
            }
            return
        }
        if CommandLine.arguments.contains("--verify-settings-navigation") {
            Task { @MainActor in
                do {
                    try await waitForSettingsReady()
                    try await checkSettingsNavigation()
                    print("PASS settings navigation: rapid native key bursts, selection and visible-row scroll stability")
                    fflush(nil)
                    NSApp.terminate(nil)
                } catch {
                    print("FAIL settings navigation: \(error)")
                    fflush(nil)
                    exit(1)
                }
            }
            return
        }
        if CommandLine.arguments.contains("--verify-updates") {
            Task { @MainActor in
                do {
                    try await waitForSettingsReady()
                    try await checkUpdateSummaries(root: root)
                    print("PASS update summary QA: localized production views, missing-notes fallback, install availability and minimum-size captures")
                    fflush(nil)
                    NSApp.terminate(nil)
                } catch {
                    print("FAIL update summary QA: \(error)")
                    fflush(nil)
                    exit(1)
                }
            }
            return
        }
        if CommandLine.arguments.contains("--verify-creation-entry") {
            Task { @MainActor in
                do {
                    try await waitForSettingsReady()
                    try await checkCreationEntry(store: store, root: root)
                    print("PASS creation entry: direct drafts, template selection, clipboard preservation, Create-only writes and unchanged folder preferences")
                    fflush(nil)
                    NSApp.terminate(nil)
                } catch {
                    print("FAIL creation entry: \(error)"); fflush(nil); exit(1)
                }
            }
            return
        }
        if CommandLine.arguments.contains("--updates") { updater.checkForUpdates() }
        if CommandLine.arguments.contains("--verify-automation") {
            Task { @MainActor in
                do {
                    try await waitForSettingsReady()
                    print("CHECK optional launcher system requirements"); fflush(nil)
                    try await checkLauncherAvailability(favorites: favoriteModel, root: root)
                    print("CHECK automated settings navigation"); fflush(nil)
                    try await checkSettingsNavigation()
                    print("CHECK automated design appearance"); fflush(nil)
                    try await checkCreationEntry(store: store, root: root)
                    try await checkCreationLayout(root: root)
                    try checkAppearance(store: store, root: root)
                    try await checkAccentColor(store: store, root: root)
                    print("CHECK automated design settings"); fflush(nil)
                    try await checkSettings(store: store, root: root)
                    print("CHECK automated design window size"); fflush(nil)
                    try await checkWindowSize()
                    print("PASS automated design QA: appearance, settings edits/rollback, native captures and window size")
                    fflush(nil)
                    NSApp.terminate(nil)
                } catch {
                    print("FAIL automated design QA: \(error)")
                    fflush(nil)
                    exit(1)
                }
            }
            return
        }
        if CommandLine.arguments.contains("--check-settings") {
            Task { @MainActor in
                do {
                    try await checkSettings(store: store, root: root)
                    print("PASS settings review: production edits, copy/reset/delete, rollback and 18 native view captures")
                    fflush(nil)
                } catch { print("FAIL settings review: \(error)"); fflush(nil); exit(1) }
            }
        }
        if CommandLine.arguments.contains("--check-appearance") { try checkAppearance(store: store, root: root) }
        if CommandLine.arguments.contains("--check-window-size") {
            Task { @MainActor in
                do {
                    try await checkWindowSize()
                    print("PASS window size: 960x680 survives language and appearance changes")
                    exit(0)
                } catch {
                    print("FAIL window size: \(error)")
                    exit(1)
                }
            }
        }
        if CommandLine.arguments.contains("--clipboard-image") {
            clipboardImage()
        }
        if CommandLine.arguments.contains("--clipboard-text") {
            clipboardText()
        }
        if CommandLine.arguments.contains("--document-preview"),
           let template = model.preferences.templates.first(where: { $0.document != nil }) {
            CustomFileSavePanelController.shared.present(in: root, preferences: model.preferences,
                templateID: template.id, documentTemplates: model.documentTemplates)
        }
    }

    /// Opt-in physical drag check. The operator opens only the empty drop
    /// folder in Finder. This fixture never drives Finder or the global pointer.
    private func checkCollectionDrag(root: URL, favorites: FavoriteLocationsModel) async throws {
        let delivery = root.appendingPathComponent("FileMint-Drop-Here", isDirectory: true)
        try FileManager.default.createDirectory(at: delivery, withIntermediateDirectories: false)
        var options = FileDrawerPreferences()
        options.enabled = true
        options.shortcut.isEnabled = false
        options.remembersLastLocation = false
        options.fitsDisplayWidth = false
        options.fitsDisplayHeight = false
        options.width = 460
        options.height = 620
        options.glass = false
        guard model.setFileDrawer(options) else { throw ResourceError.failed }
        let drawer = FileDrawerController(settings: model, favorites: favorites, placeHome: root,
            lastLocationKey: UUID().uuidString, reduceMotion: { true })
        defer { drawer.panel?.close() }
        window.orderOut(nil)
        drawer.show()
        let state = drawer.model
        state.pinned = true
        state.placesVisible = false
        var files: [URL] = []
        for (index, name) in ["Brief", "Checklist", "Schedule"].enumerated() {
            let folder = root.appendingPathComponent("Group-\(index + 1)", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
            let source = folder.appendingPathComponent(name + ".txt")
            try Data(("FileMint QA " + name).utf8).write(to: source, options: .withoutOverwriting)
            files.append(source)
            state.openFolder(folder)
            for _ in 0..<100 where state.busy || state.isSearching { try await Task.sleep(for: .milliseconds(30)) }
            // Select the actual directory snapshot, including its canonical
            // /tmp spelling, exactly as a click in the collection view does.
            guard let row = state.visibleEntries.first, state.visibleEntries.count == 1,
                  row.name == source.lastPathComponent else {
                print("FAIL collection fixture listing \(index), presented=\(state.presented) busy=\(state.busy)")
                throw ResourceError.failed
            }
            state.selection = [row.url]
            guard let session = state.captureActionSession() else {
                print("FAIL collection fixture session \(index)")
                throw ResourceError.failed
            }
            state.performContextAction(.collect, session: session, find: nil)
            for _ in 0..<100 where state.collection.items.count <= index { try await Task.sleep(for: .milliseconds(30)) }
            guard state.collection.items.count == index + 1 else {
                print("FAIL collection fixture addition \(index)")
                throw ResourceError.failed
            }
        }
        func dragHandle(in parent: NSView) -> FileDrawerCollectionSource? {
            if let handle = parent as? FileDrawerCollectionSource { return handle }
            for child in parent.subviews {
                if let handle = dragHandle(in: child) { return handle }
            }
            return nil
        }
        try await Task.sleep(for: .milliseconds(250))
        guard let panel = drawer.panel, let content = panel.contentView, let screen = NSScreen.screens.first,
              let handle = dragHandle(in: content), handle.bounds.width >= 20, handle.bounds.height >= 20 else {
            print("FAIL collection drag handle not mounted")
            throw ResourceError.failed
        }
        let center = handle.convert(NSPoint(x: handle.bounds.midX, y: handle.bounds.midY), to: nil)
        guard content.hitTest(center) === handle, handle.acceptsFirstMouse(for: nil) else {
            print("FAIL collection drag handle not hit-testable")
            throw ResourceError.failed
        }
        let ids = state.collection.items.map(\.id)
        let copies = files.map { delivery.appendingPathComponent($0.lastPathComponent) }
        let originals = try files.map(FileMoveItem.capture)
        var activeSession: Int?
        var copied = false
        handle.dragDidBegin = { sequence in
            copied = false
            let empty = copies.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) }
            activeSession = empty && state.collection.items.map(\.id) == ids ? sequence : nil
            print("QA collection AppKit drag began, ready=\(activeSession != nil)")
            fflush(nil)
        }
        handle.dragDidEnd = { sequence, operation in
            copied = activeSession == sequence && operation == .copy
            activeSession = nil
            print("QA collection AppKit drag ended, matched copy=\(copied)")
            fflush(nil)
        }
        defer { handle.dragDidBegin = nil; handle.dragDidEnd = nil }
        print("READY external collection drop")
        let monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { event in
            if event.window === panel {
                if event.type == .leftMouseDown {
                    print("QA pickup on handle=\(content.hitTest(event.locationInWindow) === handle)")
                } else { print("QA release in panel") }
            }
            return event
        }
        defer { if let monitor { NSEvent.removeMonitor(monitor) } }
        var previousPoint: NSPoint?
        for _ in 0..<900 {
            let point = panel.convertPoint(toScreen: center)
            let hittable = panel.isOnActiveSpace &&
                NSWindow.windowNumber(at: point, belowWindowWithWindowNumber: 0) == panel.windowNumber
            let target = hittable ? point : nil
            if previousPoint != target {
                if hittable {
                    print("QA collection handle x=\(Int(point.x)) y=\(Int(screen.frame.maxY - point.y)) window=\(panel.windowNumber)")
                } else { print("QA collection handle obscured") }
                previousPoint = target
            }
            fflush(nil)
            guard state.presented else { throw ResourceError.failed }
            if copied && !state.dragging && files.indices.allSatisfy({ index in
                let file = files[index], copy = copies[index], source = originals[index]
                let expected = Data(("FileMint QA " + file.deletingPathExtension().lastPathComponent).utf8)
                guard (try? FileMoveItem.capture(file)) == source,
                      let target = try? FileMoveItem.capture(copy),
                      target.device != source.device || target.inode != source.inode,
                      (try? copy.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { return false }
                return (try? Data(contentsOf: copy)) == expected && (try? Data(contentsOf: file)) == expected
            }) {
                guard state.collection.items.map(\.id) == ids else { throw ResourceError.failed }
                return
            }
            try await Task.sleep(for: .milliseconds(200))
        }
        throw ResourceError.failed
    }

    /// Capture only this isolated fixture's own windows and synthetic projects.
    @available(macOS 14.4, *)
    private func captureWebsite(root: URL, favorites: FavoriteLocationsModel, search: QuickSearchPanelController) async throws {
        let output = root.appendingPathComponent("website", isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: false)
        func captureFailure(_ message: String) -> NSError {
            NSError(domain: "FileMintCapture", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
        }
        func capture(_ owner: NSWindow?, _ name: String) async throws {
            try await Task.sleep(for: .milliseconds(400))
            guard let owner, owner.isVisible else { throw captureFailure("Window closed before \(name)") }
            let id = CGWindowID(owner.windowNumber)
            var source: SCWindow?
            for _ in 0..<20 {
                source = try await SCShareableContent.currentProcess.windows.first(where: { $0.windowID == id })
                if source != nil { break }
                try await Task.sleep(for: .milliseconds(50))
            }
            guard let source else { throw captureFailure("Window unavailable to ScreenCaptureKit for \(name)") }
            let config = SCStreamConfiguration()
            config.width = Int(owner.frame.width * 2)
            config.height = Int(owner.frame.height * 2)
            config.ignoreShadowsSingleWindow = true
            config.showsCursor = false
            config.shouldBeOpaque = false
            let image = try await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(desktopIndependentWindow: source),
                                                                   configuration: config)
            guard let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { throw ResourceError.failed }
            try png.write(to: output.appendingPathComponent(name + ".png"))
        }
        for (lang, suffix) in [(AppLanguage.chinese, "zh"), (.english, "en")] {
            let zh = lang == .chinese
            let directory = root.appendingPathComponent(zh ? "海岸手记" : "Coastal Journal", isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
            for name in zh ? ["照片", "印刷版式", "参考资料"] : ["Photographs", "Print Layouts", "References"] {
                try FileManager.default.createDirectory(at: directory.appendingPathComponent(name), withIntermediateDirectories: false)
            }
            let project = zh ? "项目简报" : "Project Brief"
            let other = zh ? ["项目清单.md", "采风笔记.txt", "行程.csv"] : ["Project Checklist.md", "Field Notes.txt", "Schedule.csv"]
            let text = zh ? "# 海岸手记\n\n## 采风计划\n- 确认日落时间\n- 选取三张封面照片" : "# Coastal Journal\n\n## Field trip\n- Check sunset times\n- Choose three cover photos"
            for name in [project + ".md"] + other { try Data(text.utf8).write(to: directory.appendingPathComponent(name)) }
            try FileManager.default.copyItem(at: root.appendingPathComponent("Lake.png"),
                to: directory.appendingPathComponent(zh ? "海岸风景.png" : "Pacific Coast.png"))
            try model.rememberedFileAccess.rememberWriteDirectory(directory, expected: directory)
            var sample = try TemplateCatalog.customTemplate(name: project, fileExtension: "md", content: text,
                id: "sample", in: [], suggestedFileName: project + ".md")
            sample.rank = 1
            model.preferences.templates = [sample] + TemplateCatalog.builtInTemplates
            model.preferences.language = lang
            model.preferences.appearance = .light
            model.preferences.templatePreviewEnabled = true
            var options = FileDrawerPreferences()
            options.enabled = true
            options.shortcut.isEnabled = false
            options.defaultDirectoryPath = directory.path
            options.glass = false
            options.remembersLastLocation = false
            options.foldersFirst = true
            options.fitsDisplayWidth = false
            options.fitsDisplayHeight = false
            options.maximumWidth = 720
            options.width = 656
            options.height = 568
            guard model.setFileDrawer(options) else { throw ResourceError.failed }
            model.selectedPane = .fileTypes
            window.makeKeyAndOrderFront(nil)
            try await capture(window, "templates-" + suffix)
            let panel = CustomFileSavePanelController.shared
            panel.present(in: directory, preferences: model.committedPreferences, templateID: sample.id)
            try await capture(panel.panel, "create-" + suffix)
            panel.panel?.close()
            _ = try await favorites.add([directory.appendingPathComponent(project + ".md"), directory.appendingPathComponent(other[0])])
            // Finish closing the draft before presenting a nonactivating panel.
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            for _ in 0..<100 where !window.isKeyWindow || !NSApp.isActive { try await Task.sleep(for: .milliseconds(20)) }
            guard window.isKeyWindow && NSApp.isActive else { throw captureFailure("Settings did not regain focus") }
            search.show(settings: model, favorites: favorites)
            for _ in 0..<100 where search.panel?.isKeyWindow != true || !(search.panel?.firstResponder is NSTextView) {
                try await Task.sleep(for: .milliseconds(20))
            }
            guard search.panel?.isKeyWindow == true, let editor = search.panel?.firstResponder as? NSTextView else {
                throw captureFailure("Quick Search did not acquire keyboard focus")
            }
            editor.insertText(zh ? "项目" : "Project", replacementRange: editor.selectedRange())
            try await capture(search.panel, "search-" + suffix)
            search.close()
            let board = NSPasteboard.withUniqueName()
            defer { board.releaseGlobally() }
            let drawer = FileDrawerController(settings: model, favorites: favorites, placeHome: root,
                lastLocationKey: UUID().uuidString, pasteboard: board, reduceMotion: { true })
            drawer.show()
            // Keep the same drawer across all three photographs, even if
            // another window temporarily becomes key during capture.
            drawer.model.pinned = true
            for _ in 0..<100 where drawer.model.entries.count != 8 { try await Task.sleep(for: .milliseconds(30)) }
            guard let selected = drawer.model.entries.first(where: { $0.name == project + ".md" }) else { throw ResourceError.failed }
            drawer.model.selection = [selected.url]
            try await capture(drawer.panel, "drawer-" + suffix)
            func children(_ view: NSView) -> [NSView] { [view] + view.subviews.flatMap(children) }
            guard let drawerWindow = drawer.panel, let host = drawerWindow.contentView,
                  let field = children(host).compactMap({ $0 as? NSTextField }).first(where: {
                      $0.accessibilityIdentifier() == "drawer.filter"
                  }) else { throw captureFailure("Missing drawer search field") }
            drawerWindow.makeKeyAndOrderFront(nil)
            guard drawerWindow.makeFirstResponder(field), let filter = field.currentEditor() as? NSTextView,
                  filter === drawerWindow.firstResponder else { throw captureFailure("Cannot focus drawer search") }
            filter.insertText(zh ? "项目" : "Project", replacementRange: filter.selectedRange())
            for _ in 0..<100 where drawer.model.visibleEntries.count != 2 { try await Task.sleep(for: .milliseconds(30)) }
            guard drawer.model.visibleEntries.count == 2 else { throw captureFailure("Expected two filtered entries") }
            try await capture(drawerWindow, "drawer-search-" + suffix)
            drawer.model.selection = [selected.url]
            drawer.model.toggleActionPalette()
            guard drawer.model.actionPalette != nil else { throw captureFailure("Missing selected file actions") }
            try await capture(drawerWindow, "drawer-actions-" + suffix)
            drawer.model.closeActionPalette()
            drawer.model.close()
        }
    }

    private func checkCreationEntry(store: FileMintPreferencesStore, root: URL) async throws {
        func require(_ condition: Bool, _ message: String) throws {
            if !condition { throw NSError(domain: "CreationEntry", code: 1,
                userInfo: [NSLocalizedDescriptionKey: message]) }
        }
        func views(_ view: NSView) -> [NSView] { [view] + view.subviews.flatMap(views) }
        func draftWindow() throws -> NSWindow {
            guard let panel = NSApp.windows.first(where: {
                $0.isVisible && $0.identifier?.rawValue == "io.github.daigua.filemint.custom-file"
            }) else { throw ResourceError.failed }
            return panel
        }
        // A regression into runModal must fail, rather than leave an unattended picker.
        let watchdog = Task { @MainActor in
            try? await Task.sleep(for: .seconds(8))
            if !Task.isCancelled {
                print("FAIL creation entry: operation stalled or opened a preliminary folder picker")
                fflush(nil); exit(1)
            }
        }
        defer { watchdog.cancel() }
        let before = try Data(contentsOf: root.appendingPathComponent("fixture-preferences.json"))
        let initialFiles = try FileManager.default.contentsOfDirectory(atPath: root.path).sorted()
        model.newFile()
        var panel = try draftWindow()
        try require(panel.attachedSheet == nil && NSApp.modalWindow == nil, "New File opened a picker")
        panel.performClose(nil)
        guard let template = model.committedPreferences.templates.first(where: { $0.id == "markdown" && $0.isEnabled }) else {
            throw ResourceError.failed
        }
        model.newFile(templateID: template.id)
        panel = try draftWindow()
        try require(views(panel.contentView!).compactMap { $0 as? NSTextField }
            .contains { $0.isEditable && $0.stringValue == template.suggestedFileName }, "Requested template was not preselected")
        panel.performClose(nil)
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let content = "  clipboard draft 🪴\r\n{{fileName}}  "
        board.setString(content, forType: .string)
        model.presentClipboardText(in: nil, pasteboard: board)
        panel = try draftWindow()
        let controls = views(panel.contentView!)
        guard let editor = controls.compactMap({ $0 as? NSTextView }).first(where: { $0.string == content }),
              let name = controls.compactMap({ $0 as? NSTextField }).first(where: { $0.isEditable && !($0 is NSComboBox) }),
              let create = controls.compactMap({ $0 as? NSButton }).first(where: { $0.action == NSSelectorFromString("createRequestedFile:") }) else {
            throw ResourceError.failed
        }
        board.clearContents()
        model.presentClipboardText(in: nil, pasteboard: board)
        model.newFile(templateID: template.id)
        try require(editor.string == content && (try draftWindow()) === panel, "Repeated creation replaced the active draft")
        try require(try FileManager.default.contentsOfDirectory(atPath: root.path).sorted() == initialFiles,
                    "Opening or cancelling a draft wrote a file")
        name.stringValue = "creation-entry-result.txt"
        create.performClick(nil)
        for _ in 0..<100 where CustomFileSavePanelController.shared.hasActiveDraft {
            try await Task.sleep(for: .milliseconds(30))
        }
        try require(!CustomFileSavePanelController.shared.hasActiveDraft, "Create did not finish")
        try require(try Data(contentsOf: root.appendingPathComponent("creation-entry-result.txt")) == Data(content.utf8),
                    "Create did not preserve exact clipboard bytes")
        let folder = root.appendingPathComponent("clipboard-\(UUID())", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        let captured = try Data(contentsOf: root.appendingPathComponent("Mountain.png"))
        let existing = folder.appendingPathComponent("Photo.v2.JPEG")
        try Data("preserve".utf8).write(to: existing, options: .withoutOverwriting)
        for mode in ["cancel", "jpeg", "png"] {
            board.clearContents()
            try require(board.setData(captured, forType: .png), "Could not seed isolated image pasteboard")
            await model.presentClipboardImage(in: folder, pasteboard: board, showErrorAlert: false)
            panel = try draftWindow()
            let controls = views(panel.contentView!)
            guard let name = controls.compactMap({ $0 as? NSTextField }).first(where: {
                $0.accessibilityIdentifier() == "creation.filename"
            }), let format = controls.compactMap({ $0 as? NSPopUpButton }).first(where: {
                $0.accessibilityIdentifier() == "creation.imageFormat"
            }), let create = controls.compactMap({ $0 as? NSButton }).first(where: {
                $0.action == NSSelectorFromString("createRequestedFile:")
            }), let tab = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                timestamp: 0, windowNumber: panel.windowNumber, context: nil, characters: "\t",
                charactersIgnoringModifiers: "\t", isARepeat: false, keyCode: 48) else { throw ResourceError.failed }
            try require(format.itemTitles == ["PNG", "JPEG"] && format.titleOfSelectedItem == "PNG"
                        && name.stringValue.hasSuffix(".png"), "Image draft did not start with PNG")
            panel.sendEvent(tab)
            try require(panel.firstResponder === format, "Tab skipped the image format")
            board.clearContents()
            board.setString("changed after capture", forType: .string)
            let count = board.changeCount
            name.stringValue = "Photo.v2.png"
            format.selectItem(withTitle: "JPEG")
            try require(format.sendAction(format.action, to: format.target) && name.stringValue == "Photo.v2.jpg",
                        "JPEG choice changed the stem or kept the PNG suffix")
            try require(controls.compactMap { $0 as? NSTextField }.contains {
                $0.stringValue == model.text(.clipboardJPEGHint) && !$0.isHiddenOrHasHiddenAncestor
            }, "Missing JPEG transparency explanation")
            if mode == "cancel" {
                panel.performClose(nil)
                try require(try FileManager.default.contentsOfDirectory(atPath: folder.path) == [existing.lastPathComponent],
                            "Cancelling an image draft wrote output")
                continue
            }
            format.selectItem(withTitle: "PNG")
            try require(format.sendAction(format.action, to: format.target) && name.stringValue == "Photo.v2.png",
                        "Switching back to PNG failed")
            if mode == "jpeg" {
                guard panel.makeFirstResponder(name), let editor = name.currentEditor() as? NSTextView else { throw ResourceError.failed }
                editor.insertText("Photo.v2.JPEG", replacementRange: NSRange(location: 0, length: editor.string.utf16.count))
                try require(format.titleOfSelectedItem == "JPEG", "Typing a JPEG name did not update the image format")
            }
            create.performClick(nil)
            for _ in 0..<100 where CustomFileSavePanelController.shared.hasActiveDraft {
                try await Task.sleep(for: .milliseconds(30))
            }
            let output = folder.appendingPathComponent(mode == "jpeg" ? "Photo.v2 2.JPEG" : "Photo.v2.png")
            guard let source = CGImageSourceCreateWithURL(output as CFURL, nil),
                  let decoded = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw ResourceError.failed }
            try require(CGImageSourceGetType(source) as String? == "public." + mode && decoded.width == 1600 && decoded.height == 1000,
                        "Image format or dimensions did not match the selected output")
            try require(try Data(contentsOf: existing) == Data("preserve".utf8) && board.changeCount == count,
                        "Creating an image changed an existing file or the clipboard")
        }
        try require(try Data(contentsOf: root.appendingPathComponent("fixture-preferences.json")) == before,
                    "Opening a draft changed saved folders or authorization")
        try require(store.load().monitoredFolderURLs == [root], "Creation changed Finder scope")
    }

    private static func updateFixture(body: String?, current: String) throws -> AppUpdate? {
        let base = "https://github.com/FileMintApp/FileMint/releases"
        let name = "FileMint-9.9.9.dmg"
        var release: [String: Any] = [
            "tag_name": "v9.9.9", "html_url": "\(base)/tag/v9.9.9", "draft": false, "prerelease": false,
            "assets": [
                ["name": name, "browser_download_url": "\(base)/download/v9.9.9/\(name)",
                 "size": 512, "state": "uploaded"],
                ["name": "\(name).sha256", "browser_download_url": "\(base)/download/v9.9.9/\(name).sha256",
                 "size": 85, "state": "uploaded"]
            ]
        ]
        if let body { release["body"] = body }
        return try AppUpdatePolicy.availableUpdate(from: JSONSerialization.data(withJSONObject: release),
                                                  currentVersion: current)
    }

    private func checkCreationLayout(root: URL) async throws {
        func require(_ value: Bool, _ message: String) throws {
            if !value { throw NSError(domain: "CreationLayout", code: 1, userInfo: [NSLocalizedDescriptionKey: message]) }
        }
        func descendants(_ view: NSView) -> [NSView] {
            [view] + view.subviews.flatMap(descendants)
        }
        let output = root.appendingPathComponent("creation-layout", isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let png = try Data(contentsOf: root.appendingPathComponent("Mountain.png"))
        let clipboardImage = try await Task.detached { try ClipboardImageEncoder.encode(png) }.value
        let controller = CustomFileSavePanelController.shared
        for language in [AppLanguage.chinese, .english] {
            for kind in ["image", "text", "document"] {
                var preferences = model.preferences
                preferences.language = language
                preferences.creationOpeningEnabled = false
                let document = preferences.templates.first { $0.document != nil }
                try require(document != nil, "Missing Office template fixture")
                controller.present(in: root, preferences: preferences,
                    templateID: kind == "document" ? document?.id : nil,
                    clipboardImage: kind == "image" ? clipboardImage : nil,
                    documentTemplates: model.documentTemplates)
                guard let panel = NSApp.windows.first(where: {
                    $0.isVisible && $0.identifier?.rawValue == "io.github.daigua.filemint.custom-file"
                }), let content = panel.contentView else { throw ResourceError.failed }
                defer { panel.close() }
                var closedHeight: CGFloat?
                for opening in [false, true, false] {
                    preferences.creationOpeningEnabled = opening
                    controller.updateFeatures(preferences)
                    try await Task.sleep(for: .milliseconds(50))
                    content.layoutSubtreeIfNeeded()
                    let views = descendants(content)
                    if kind == "text" {
                        guard let editor = views.compactMap({ $0 as? FileMintTextView }).first,
                              let scroll = editor.enclosingScrollView,
                              let outline = scroll.subviews.first(where: { $0 is MintFocusOutline }) else {
                            throw ResourceError.failed
                        }
                        try require(!scroll.bounds.isEmpty && outline.frame == scroll.bounds,
                                    "The content focus outline must fit the visible editor")
                    }
                    guard let cancel = views.compactMap({ $0 as? NSButton }).first(where: {
                        $0.title == FileMintStrings.text(.cancel, language: language)
                    }), let footer = cancel.superview?.superview else { throw ResourceError.failed }
                    let footerRect = footer.convert(footer.bounds, to: content)
                    try require((18...28).contains(footerRect.minY),
                                "\(language)/\(kind)/opening=\(opening): excessive footer gap \(footerRect.minY)")
                    try require(abs(content.bounds.width - 580) < 1,
                                "Creation width changed while fitting visible content")
                    for control in views where !control.isHiddenOrHasHiddenAncestor &&
                        (control is NSControl || control is NSScrollView) {
                        let rect = control.convert(control.bounds, to: content)
                        try require(rect.minY >= -1 && rect.maxY <= content.bounds.height + 1,
                                    "\(kind): visible control clipped after sizing")
                    }
                    if opening, let closedHeight {
                        try require(content.bounds.height > closedHeight,
                                    "Action controls did not receive additional height")
                    } else if let closedHeight {
                        try require(abs(content.bounds.height - closedHeight) < 1,
                                    "Closing action controls left reserved space")
                    } else { closedHeight = content.bounds.height }
                    print("LAYOUT \(language)/\(kind) opening=\(opening) height=\(content.bounds.height) footerGap=\(footerRect.minY)")
                }
                guard let field = descendants(content).compactMap({ $0 as? NSTextField }).first(where: {
                    $0.isEditable && !($0 is NSComboBox)
                }), let editor = field.currentEditor() as? NSTextView else { throw ResourceError.failed }
                try require(field.bounds.width >= 395, "Filename does not fill the space beside the format selector")
                let filename = field.stringValue as NSString
                let suffix = kind == "document" ? document?.fileExtension ?? "" : kind == "image" ? "png" : "txt"
                if filename.lowercased.hasSuffix("." + suffix) {
                    try require(editor.selectedRange() == NSRange(location: 0, length: filename.length - suffix.utf16.count - 1),
                                "Initial focus did not select only the filename stem")
                }
                guard let bitmap = content.bitmapImageRepForCachingDisplay(in: content.bounds) else { throw ResourceError.failed }
                panel.display(); content.cacheDisplay(in: content.bounds, to: bitmap)
                guard let capture = bitmap.representation(using: .png, properties: [:]) else { throw ResourceError.failed }
                try capture.write(to: output.appendingPathComponent("\(language.rawValue)-\(kind).png"))
            }
        }
        print("CREATION_LAYOUT_CAPTURES \(output.path)")
    }

    private func checkUpdateSummaries(root: URL) async throws {
        func require(_ value: Bool, _ message: String) throws {
            if !value { throw NSError(domain: "UpdateSummaryReview", code: 1, userInfo: [NSLocalizedDescriptionKey: message]) }
        }
        let output = root.appendingPathComponent("update-summary-review", isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: false)
        let notes = updateBody
        let visibleWindows = NSApp.windows.filter(\.isVisible).count
        for (name, body) in [("summary", notes), ("legacy", nil)] {
            updateBody = body
            updater.checkForUpdates()
            for _ in 0..<100 where updater.isBusy { try await Task.sleep(for: .milliseconds(30)) }
            try require(updater.state == .available && updater.canDownload && !updater.isInstalling,
                        "Notes must not prevent an available update or start installation")
            try require(NSApp.windows.filter(\.isVisible).count == visibleWindows,
                        "An update result must not create a new window")
            for (language, appearance) in [(AppLanguage.chinese, AppAppearance.light), (.english, .dark)] {
                model.preferences.language = language
                model.setAppearance(appearance)
                let summary = updater.update?.releaseNotes?.summary(for: language)
                if body != nil {
                    let expected = language == .chinese ? "批量整理文件名，核对文件内容。" :
                        "Organize file names and compare file contents."
                    try require(summary?.headline == expected && summary?.highlights.count == 2,
                                "Changing language must select the matching summary")
                } else {
                    try require(summary == nil, "Missing notes must use the unavailable-summary state")
                }
                for pane in [PreferencesModel.Pane.about, .general] {
                    model.selectedPane = pane
                    window.setContentSize(NSSize(width: 960, height: 680))
                    try await Task.sleep(for: .milliseconds(250))
                    guard let view = window.contentView,
                          let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { throw ResourceError.failed }
                    view.layoutSubtreeIfNeeded(); window.display(); view.cacheDisplay(in: view.bounds, to: bitmap)
                    guard let png = bitmap.representation(using: .png, properties: [:]) else { throw ResourceError.failed }
                    try png.write(to: output.appendingPathComponent("\(name)-\(language.rawValue)-\(pane.rawValue).png"))
                    try require(abs(view.bounds.width - 960) < 1 && abs(view.bounds.height - 680) < 1,
                                "Summary or help content must not grow the minimum-size window")
                }
            }
        }
        print("UPDATE_SUMMARY_CAPTURES \(output.path)")
    }

    @objc private func language() {
        model.preferences.language = model.preferences.language == .chinese ? .english : .chinese
        model.save()
        recordWindowSize("language")
    }
    @objc private func appearance() {
        model.setAppearance(NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .light : .dark)
        recordWindowSize("appearance")
    }
    @objc private func systemAppearance() { model.setAppearance(.system) }
    @objc private func minimum() {
        window.setContentSize(NSSize(width: 960, height: 680))
        recordWindowSize("minimum")
    }
    @objc private func creation() {
        if let folder = model.preferences.monitoredFolderURLs.first {
            CustomFileSavePanelController.shared.present(in: folder, preferences: model.preferences, documentTemplates: model.documentTemplates)
        }
    }
    @objc private func quit() { NSApp.terminate(nil) }

    private func recordWindowSize(_ event: String) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            guard let root = self.fixtureRoot else { return }
            let size = window.contentRect(forFrameRect: window.frame).size
            try? "\(event) \(size.width) \(size.height)".write(
                toFile: root.appendingPathComponent("qa-window-size.txt").path,
                atomically: true, encoding: .utf8)
        }
    }

    private func checkSettingsNavigation() async throws {
        func require(_ value: Bool, _ message: String) throws {
            if !value { throw NSError(domain: "SettingsNavigation", code: 1,
                                     userInfo: [NSLocalizedDescriptionKey: message]) }
        }
        func descendants(_ view: NSView) -> [NSView] {
            [view] + view.subviews.flatMap(descendants)
        }
        // SwiftUI accessibility elements implement the Objective-C getters but
        // do not all declare the full NSAccessibilityProtocol conformance.
        func attribute(_ node: NSObject, _ key: String) -> Any? {
            let getter = key == "accessibilitySelected" ? "isAccessibilitySelected" : key
            guard node.responds(to: NSSelectorFromString(getter)) else { return nil }
            return node.value(forKey: key)
        }
        func accessible(_ node: NSObject, depth: Int = 0) -> [NSObject] {
            guard depth < 30 else { return [] }
            return [node] + (attribute(node, "accessibilityChildren") as? [NSObject] ?? [])
                .flatMap { accessible($0, depth: depth + 1) }
        }
        func post(_ codes: [UInt16]) throws {
            for code in codes {
                let characters = code == 125 ? "\u{F701}" : "\u{F700}"
                guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, characters: characters, charactersIgnoringModifiers: characters,
                    isARepeat: true, keyCode: code) else { throw ResourceError.failed }
                NSApp.postEvent(event, atStart: false)
            }
        }
        window.setContentSize(NSSize(width: 1040, height: 900))
        model.selectedPane = .fileTypes
        try await Task.sleep(for: .milliseconds(150))
        guard let content = window.contentView else {
            throw NSError(domain: "SettingsNavigation", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Settings content view is missing"])
        }
        let nodes = accessible(content)
        guard let first = nodes.first(where: { attribute($0, "accessibilityIdentifier") as? String == "settings.fileTypes" }) else {
            let identifiers = nodes.map { "\(type(of: $0)):\(attribute($0, "accessibilityIdentifier") as? String ?? "nil")" }
            throw NSError(domain: "SettingsNavigation", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "First settings accessibility row is missing: \(identifiers)"])
        }
        let scrollViews = descendants(content).compactMap { $0 as? NSScrollView }
        guard let sidebar = scrollViews.first(where: {
            $0.convert($0.bounds, to: content).maxX <= 203
        }) else {
            let frames = scrollViews.map { "\(type(of: $0)):\($0.convert($0.bounds, to: content))" }
            throw NSError(domain: "SettingsNavigation", code: 3,
                          userInfo: [NSLocalizedDescriptionKey: "Sidebar scroll view is missing: \(frames)"])
        }
        func click(_ button: NSObject) throws {
            guard let frame = (attribute(button, "accessibilityFrame") as? NSValue)?.rectValue else {
                throw NSError(domain: "SettingsNavigation", code: 4,
                              userInfo: [NSLocalizedDescriptionKey: "Sidebar button has no accessibility frame"])
            }
            let point = window.convertPoint(fromScreen: NSPoint(x: frame.midX, y: frame.midY))
            for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                guard let event = NSEvent.mouseEvent(with: kind, location: point, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { throw ResourceError.failed }
                NSApp.sendEvent(event)
            }
        }
        try click(first)
        try await Task.sleep(for: .milliseconds(50))
        let origin = sidebar.contentView.bounds.origin
        // Queue each whole burst before yielding: focus-based navigation used to
        // calculate several successive events from the same previous frame.
        for _ in 0..<3 {
            try post([125, 125, 125, 125, 126, 126])
            try await Task.sleep(for: .milliseconds(150))
            try require(model.selectedPane == .fileTools, "Rapid arrows lost or repeated a page transition")
            try require(sidebar.contentView.bounds.origin == origin,
                        "Arrow navigation scrolled rows that were already visible")
            try post([126, 126, 126])
            try await Task.sleep(for: .milliseconds(100))
            try require(model.selectedPane == .fileTypes, "Up navigation did not clamp to the first page")
        }
        window.setContentSize(NSSize(width: 960, height: 680))
        try await Task.sleep(for: .milliseconds(100))
        try post(Array(repeating: 125, count: 12))
        try await Task.sleep(for: .milliseconds(150))
        try require(model.selectedPane == .about, "Down navigation did not reach the last page at minimum size")
        let last = accessible(content).first { attribute($0, "accessibilityIdentifier") as? String == "settings.about" }
        try require(last.flatMap { attribute($0, "accessibilitySelected") as? Bool } == true,
                    "Visible selected appearance/accessibility state lagged behind navigation")
        // The compact sidebar fits at regular minimum size. Also model a screen
        // whose visible height makes the production window clamp its minimum.
        let minimum = window.contentMinSize
        defer { window.contentMinSize = minimum; window.setContentSize(minimum) }
        window.contentMinSize = NSSize(width: 960, height: 520)
        window.setContentSize(window.contentMinSize)
        try post(Array(repeating: 126, count: 12))
        try await Task.sleep(for: .milliseconds(150))
        try require(model.selectedPane == .fileTypes, "Could not return to the first row at reduced height")
        try post(Array(repeating: 125, count: 12))
        try await Task.sleep(for: .milliseconds(150))
        try require(model.selectedPane == .about && sidebar.contentView.bounds.origin.y > 0,
                    "Offscreen settings row was not revealed at reduced height")
        guard let searchButton = accessible(content).first(where: {
            attribute($0, "accessibilityIdentifier") as? String == "settings.quickSearch"
        }), let quickSearch else { throw ResourceError.failed }
        try click(searchButton)
        defer { quickSearch.close() }
        for _ in 0..<50 where quickSearch.panel?.isVisible != true {
            try await Task.sleep(for: .milliseconds(20))
        }
        try require(quickSearch.panel?.isVisible == true && model.selectedPane == .about,
                    "The fixed sidebar search button did not open Quick Search over the current page")
    }

    private func checkWindowSize() async throws {
        window.setContentSize(NSSize(width: 960, height: 680))
        try await assertWindowSize()
        model.preferences.language = .english
        guard model.save() else { throw ResourceError.failed }
        try await assertWindowSize()
        model.setAppearance(.dark)
        try await assertWindowSize()
    }

    private func assertWindowSize() async throws {
        try await Task.sleep(for: .milliseconds(300))
        let size = window.contentRect(forFrameRect: window.frame).size
        guard abs(size.width - 960) < 1, abs(size.height - 680) < 1 else {
            throw ResourceError.failed
        }
    }

    private func waitForSettingsReady() async throws {
        for _ in 0..<100 where model.isMutatingTemplates || model.templateRecoveryError != nil {
            try await Task.sleep(for: .milliseconds(100))
        }
        guard model.templateMutationAllowed else {
            throw NSError(domain: "SettingsReview", code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Template recovery did not finish"])
        }
    }

    private func checkLauncherAvailability(favorites: FavoriteLocationsModel, root: URL) async throws {
        func require(_ value: Bool, _ message: String) throws {
            if !value { throw NSError(domain: "LauncherAvailability", code: 1,
                                     userInfo: [NSLocalizedDescriptionKey: message]) }
        }
        func attribute(_ node: NSObject, _ key: String) -> Any? {
            let getter = key == "accessibilityEnabled" ? "isAccessibilityEnabled" : key
            guard node.responds(to: NSSelectorFromString(getter)) else { return nil }
            return node.value(forKey: key)
        }
        func accessible(_ node: NSObject, depth: Int = 0) -> [NSObject] {
            guard depth < 30 else { return [] }
            return [node] + (attribute(node, "accessibilityChildren") as? [NSObject] ?? [])
                .flatMap { accessible($0, depth: depth + 1) }
        }
        func expectUnsupported(_ operation: () async throws -> Void) async throws {
            do { try await operation(); try require(false, "Unsupported system admitted launcher work") }
            catch let error as ExternalInvocationError { try require(error == .unsupportedSystemVersion, "Incorrect system requirement error") }
        }
        let originalRuntime = model.externalInvocations, originalState = model.integrationsState
        let originalPreferences = model.preferences
        let owner = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 900),
                             styleMask: [.titled], backing: .buffered, defer: false)
        owner.isReleasedWhenClosed = false
        defer {
            model.integrationsState?.cancelConfiguration()
            owner.close()
            model.externalInvocations = originalRuntime
            model.integrationsState = originalState
            model.preferences = originalPreferences
        }
        var reservations = 0, folderReads = 0
        let request = try ExternalDraftRequest(destination: .directory(root.path))
        for (minor, supported) in [(0, false), (2, false), (3, true)] {
            let runtime = ExternalInvocationCoordinator(model: model, search: quickSearch,
                favorites: { folderReads += 1; return favorites },
                reserveOperation: { reservations += 1; return {} },
                systemVersion: .init(majorVersion: 13, minorVersion: minor, patchVersion: 0))
            model.externalInvocations = runtime
            model.integrationsState = nil
            for language in [AppLanguage.chinese, .english] {
                model.preferences.language = language
                for page in [IntegrationPage.shortcuts, .launchers] {
                let ids = page == .shortcuts
                    ? ["projectNote.shortcuts", "workflowText.shortcuts", "quickSearch.shortcuts", "setupShortcuts", "openShortcuts"]
                    : ["projectNote.raycast", "quickSearch.raycast", "createCommand", "customCommand", "addScript", "globalShortcutSettings"]
                let host = NSHostingView(rootView: IntegrationsPane(settings: model, favorites: favorites, page: page))
                owner.contentView = host
                owner.makeKeyAndOrderFront(nil)
                try await Task.sleep(for: .milliseconds(150))
                let nodes = accessible(host)
                try require(nodes.contains { attribute($0, "accessibilityIdentifier") as? String == "integrations.systemRequirement" } == !supported,
                            "System requirement explanation is missing or shown on a supported system")
                for id in ids {
                    let matches = nodes.filter { attribute($0, "accessibilityIdentifier") as? String == "integrations." + id }
                    try require(!matches.isEmpty, "Missing launcher control: \(id)")
                    try require(matches.allSatisfy { attribute($0, "accessibilityEnabled") as? Bool == (id == "globalShortcutSettings" || supported) },
                                "Incorrect enabled state for \(id) on macOS 13.\(minor)")
                }
                let otherPageID = page == .shortcuts ? "createCommand" : "setupShortcuts"
                try require(!nodes.contains { attribute($0, "accessibilityIdentifier") as? String == "integrations." + otherPageID },
                            "Shortcuts and launcher setup controls were not separated")
                }
                guard !supported, let state = model.integrationsState else { continue }
                for tool in IntegrationTool.allCases {
                    state.start(.projectNote, tool: tool)
                    try require(state.guide == nil && owner.attachedSheet == nil && state.error?.message ==
                                ExternalInvocationError.unsupportedSystemVersion.message(language), "Disabled setup started a session")
                }
                try await expectUnsupported { _ = try state.link() }
                try await expectUnsupported { _ = try await runtime.openDraft(request, source: .shortcuts) }
                try await expectUnsupported { _ = try await runtime.openDraft(request, source: .externalLink) }
                try await expectUnsupported { _ = try await runtime.showSearch() }
                try await expectUnsupported { _ = try await runtime.folderSnapshot() }
                try await expectUnsupported { _ = try await runtime.enabledTemplateSnapshot() }
                try await expectUnsupported { _ = try runtime.reservePreview(ownedSheet: owner, owner: owner) }
                try require(runtime.reserveSettingsOperation() == nil && runtime.pendingRequestCount == 0 &&
                            runtime.lastAcceptedRequestID == nil, "Disabled integration reserved or accepted work")
            }
        }
        try require(reservations == 0 && folderReads == 0 && !CustomFileSavePanelController.shared.hasActiveDraft,
                    "Unsupported launcher work reached creation or directory access")
        print("PASS launcher availability: macOS 13.0/13.2 disabled, 13.3 enabled, bilingual native controls and direct-entry guards")
        model.externalInvocations = originalRuntime
        try await checkLauncherSettings(favorites: favorites, root: root)
    }

    private func checkLauncherSettings(favorites: FavoriteLocationsModel, root: URL) async throws {
        func require(_ value: Bool, _ message: String) throws {
            if !value { throw NSError(domain: "LauncherSettings", code: 1, userInfo: [NSLocalizedDescriptionKey: message]) }
        }
        func nodes(_ node: NSObject, depth: Int = 0) -> [NSObject] {
            guard depth < 30 else { return [] }
            let children = node.responds(to: NSSelectorFromString("accessibilityChildren"))
                ? node.value(forKey: "accessibilityChildren") as? [NSObject] ?? [] : []
            return [node] + children.flatMap { nodes($0, depth: depth + 1) }
        }
        func frame(_ host: NSView, id: String) throws -> NSRect {
            guard let node = nodes(host).first(where: {
                $0.responds(to: NSSelectorFromString("accessibilityIdentifier")) && $0.value(forKey: "accessibilityIdentifier") as? String == id
            }), let frame = node.value(forKey: "accessibilityFrame") as? NSValue else {
                throw NSError(domain: "LauncherSettings", code: 2, userInfo: [NSLocalizedDescriptionKey: "Missing control frame: " + id])
            }
            return frame.rectValue
        }
        let owner = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 800),
                             styleMask: [.titled], backing: .buffered, defer: false)
        owner.isReleasedWhenClosed = false
        owner.contentView = NSHostingView(rootView: IntegrationsPane(settings: model, favorites: favorites))
        owner.makeKeyAndOrderFront(nil)
        guard let state = model.integrationsState else { throw ResourceError.failed }
        state.attachOwner(owner)
        let language = model.preferences.language, appearance = model.preferences.appearance
        defer { state.cancelConfiguration(); owner.close(); model.preferences.language = language; model.setAppearance(appearance) }
        let captures = root.appendingPathComponent("launcher-settings", isDirectory: true)
        try FileManager.default.createDirectory(at: captures, withIntermediateDirectories: true)
        for language in [AppLanguage.chinese, .english] {
            model.preferences.language = language
            model.setAppearance(language == .chinese ? .light : .dark)
            state.start(.custom, tool: .raycast)
            guard let sheet = owner.attachedSheet, let host = sheet.contentView else { throw ResourceError.failed }
            state.config.advanced = true
            for width in [600.0, 680.0] {
                sheet.setContentSize(NSSize(width: width, height: 650))
                for mode in IntegrationBodyMode.allCases {
                    state.config.bodyMode = mode
                    try await Task.sleep(for: .milliseconds(150))
                    host.layoutSubtreeIfNeeded()
                    let template = try frame(host, id: "launcher.template"), content = try frame(host, id: "launcher.contentMode")
                    try require(template.width > 0 && content.width > 0 && abs(template.minX - content.minX) < 2,
                                "Content picker is not leading-aligned for \(mode), \(language), \(width): \(template) / \(content)")
                    if let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                        host.cacheDisplay(in: host.bounds, to: bitmap)
                        try bitmap.representation(using: .png, properties: [:])?.write(to: captures.appendingPathComponent("\(language.rawValue)-\(Int(width))-\(mode.rawValue).png"))
                    }
                }
            }
            state.cancelConfiguration()
            try await Task.sleep(for: .milliseconds(100))
        }
        let file = root.appendingPathComponent("managed-script.sh")
        let identifier = Bundle.main.bundleIdentifier!, scheme = state.scheme
        let request = try ExternalDraftRequest(templateID: "markdown", content: .verbatim("literal {{year}}\n正文\n"), destination: .directory(root.path), requestID: UUID())
        let original = try LauncherCommand(title: "Managed QA", invocation: .draft(request), runtimeName: true)
        try original.exportRaycast(to: file, bundleIdentifier: identifier, scheme: scheme)
        try await state.scripts.register(file)
        guard let record = state.scripts.records.first(where: { $0.url == file.standardizedFileURL }) else {
            throw NSError(domain: "LauncherSettings", code: 3, userInfo: [NSLocalizedDescriptionKey: "Missing managed export reference"])
        }
        try require(try model.launcherScriptStore.load().contains(record), "Export reference was not persisted")
        state.editScript(record)
        for _ in 0..<100 where state.isExporting { try await Task.sleep(for: .milliseconds(30)) }
        try require(owner.attachedSheet != nil && state.config.bodyMode == .text && state.config.text == "literal {{year}}\n正文\n" &&
                    state.config.nameMode == .runtime && state.config.directory?.standardizedFileURL == root.standardizedFileURL && state.editingScript != nil,
                    "Managed script did not restore generator configuration")
        state.config.title = "Updated QA"
        state.exportRaycast()
        for _ in 0..<100 where state.isExporting { try await Task.sleep(for: .milliseconds(30)) }
        let updated = try LauncherScriptSnapshot.read(at: file).contents()
        try require(updated.command.title == "Updated QA" && updated.command.invocation == .draft(request), "Managed save did not update the same script")
        state.returnToEditor()
        try require(state.editingScript != nil && owner.attachedSheet != nil, "Returning to the editor lost the managed script")
        state.config.title = "Updated Twice QA"
        state.exportRaycast()
        for _ in 0..<100 where state.isExporting { try await Task.sleep(for: .milliseconds(30)) }
        try require(try LauncherScriptSnapshot.read(at: file).contents().command.title == "Updated Twice QA", "Second managed save did not update the same script")
        guard let saved = state.scripts.records.first(where: { $0.id == record.id }) else { throw ResourceError.failed }
        try require(try model.launcherScriptStore.load().contains(saved), "Updated reference was not persisted")
        state.cancelConfiguration()
        state.editScript(saved)
        for _ in 0..<100 where state.isExporting { try await Task.sleep(for: .milliseconds(30)) }
        let external = Data("external changes must be preserved\n".utf8)
        try external.write(to: file)
        state.exportRaycast()
        for _ in 0..<100 where state.isExporting { try await Task.sleep(for: .milliseconds(30)) }
        try require(state.error != nil && owner.attachedSheet != nil && (try Data(contentsOf: file)) == external, "Save overwrote an external edit or discarded the editor")
        state.cancelConfiguration()
        state.trashScript(saved)
        for _ in 0..<100 where state.scripts.isWorking { try await Task.sleep(for: .milliseconds(30)) }
        try require(state.scripts.error != nil && (try Data(contentsOf: file)) == external, "Trash removed an externally changed script")
        state.scripts.forget(saved)
        try require(!state.scripts.records.contains { $0.id == saved.id } && (try Data(contentsOf: file)) == external,
                    "Removing a list entry changed the script")
        // Exercise the real file transaction on one uniquely named synthetic
        // script, then restore that exact output so the check leaves no Trash item.
        let disposable = root.appendingPathComponent("FileMint-QA-" + UUID().uuidString + ".sh")
        try original.exportRaycast(to: disposable, bundleIdentifier: identifier, scheme: scheme)
        let trash = try FileManager.default.url(for: .trashDirectory, in: .userDomainMask, appropriateFor: disposable, create: false)
            .appendingPathComponent(disposable.lastPathComponent)
        try require(!FileManager.default.fileExists(atPath: trash.path), "Disposable Trash target is already occupied")
        let disposableSnapshot = try LauncherScriptSnapshot.read(at: disposable)
        defer {
            if let current = try? LauncherScriptSnapshot.read(at: trash), current.data == disposableSnapshot.data {
                try? FileManager.default.moveItem(at: trash, to: disposable)
            }
        }
        try await state.scripts.register(disposable)
        guard let disposableRecord = state.scripts.records.first(where: { $0.url == disposable.standardizedFileURL }) else { throw ResourceError.failed }
        state.trashScript(disposableRecord)
        for _ in 0..<100 where state.scripts.isWorking { try await Task.sleep(for: .milliseconds(30)) }
        try require(state.scripts.error == nil && !FileManager.default.fileExists(atPath: disposable.path) &&
                    !state.scripts.records.contains { $0.id == disposableRecord.id }, "Trash did not remove the script and its entry: \(state.scripts.error ?? "no error")")
        try require(try LauncherScriptSnapshot.read(at: trash).data == disposableSnapshot.data, "Trash did not preserve the exact script bytes")
        try FileManager.default.moveItem(at: trash, to: disposable)
        try require(PreferencesModel.Pane.shortcuts.groupTitle(.english) == FileMintStrings.text(.extensions, language: .english) &&
                    PreferencesModel.Pane.launchers.groupTitle(.english) == FileMintStrings.text(.extensions, language: .english), "Integration pages are outside Extensions")
        print("PASS launcher settings: 12 content-picker layouts, exact script edit/save, persisted references, external-change preservation, list-only removal and recoverable Trash transaction")
        print("LAUNCHER_SETTINGS_CAPTURES \(captures.path)")
    }

    private func checkSettings(store: FileMintPreferencesStore, root: URL) async throws {
        try await checkPreferenceFailureRollback(root: root)
        func require(_ value: Bool, _ message: String) throws {
            if !value { throw NSError(domain: "SettingsReview", code: 1, userInfo: [NSLocalizedDescriptionKey: message]) }
        }
        try await waitForSettingsReady()
        for (language, query, pane) in [(AppLanguage.english, "folder access", PreferencesModel.Pane.fileAccess),
                                        (.chinese, "目录授权", .fileAccess),
                                        (.english, "filename rules", .fileTypes), (.chinese, "文件名规则", .fileTypes)] {
            let results = QuickSearchCatalog.search(query, preferences: model.preferences, favorites: FavoriteLocationsCatalog(),
                settings: QuickSearchSettingsCatalog.entries(language: language), scope: .settings)
            try require(results.contains { $0.id == .settings(pane.rawValue) }, "\(query) is missing from settings search")
        }
        let original = model.preferences
        let templates = [model.preferences.templates.first { $0.document == nil }!,
                         model.preferences.templates.first { $0.document != nil }!]
        for template in templates {
            let index = model.preferences.templates.firstIndex { $0.id == template.id }!
            model.preferences.templates[index].isEnabled = false
            try require(model.save(), "Disable fixture template")
            try await model.saveType(name: template.displayName, suffix: template.fileExtension, content: template.content,
                id: template.id, suggestedFileName: template.suggestedFileName, customMenuIcon: template.customMenuIcon,
                menuPlacement: .main)
            try require(store.load().templateMenuPlacement(for: template.id) == .main &&
                store.load().templates.first { $0.id == template.id }?.isEnabled == false,
                "Editor changed enablement or lost placement")
            model.templatePlacementBinding(for: template.id).wrappedValue = .hidden
            try require(store.load().templateMenuPlacement(for: template.id) == .hidden, "Row/editor persistence differs")
        }
        let copy = TemplateCatalog.copyDraft(templates[0], copySuffix: "QA copy")
        try await model.saveType(name: copy.displayName, suffix: copy.fileExtension, content: copy.content,
            id: nil, customMenuIcon: copy.customMenuIcon, copy: copy, sourceID: templates[0].id)
        try require(store.load().templateMenuPlacement(for: copy.id) == .hidden, "Copy lost placement")
        model.resetTemplates()
        for _ in 0..<100 where model.isMutatingTemplates { try await Task.sleep(for: .milliseconds(50)) }
        try require(templates.allSatisfy { store.load().templateMenuPlacement(for: $0.id) == .submenu } &&
            store.load().templateMenuPlacement(for: copy.id) == .hidden, "Restoration changed custom placement")
        model.removeType(copy.id)
        for _ in 0..<100 where model.isMutatingTemplates { try await Task.sleep(for: .milliseconds(50)) }
        try require(store.load().templateMenuPlacements[copy.id] == nil, "Delete left orphan placement")
        let beforeBusy = model.preferences
        model.isMutatingTemplates = true
        model.templatePlacementBinding(for: templates[0].id).wrappedValue = .main
        model.preferenceBinding(\.resourceTools.isEnabled).wrappedValue.toggle()
        model.isMutatingTemplates = false
        try require(model.preferences == beforeBusy, "Busy edit was committed")
        let blocked = root.appendingPathComponent("blocked-settings-" + UUID().uuidString)
        try Data().write(to: blocked)
        let failed = PreferencesModel(store: FileMintPreferencesStore(fileURL: blocked.appendingPathComponent("settings.json")),
                                      documentTemplates: model.documentTemplates)
        let failedBefore = failed.preferences
        failed.preferenceBinding(\.fileTools.isEnabled).wrappedValue.toggle()
        failed.preferenceBinding(\.resourceTools.isEnabled).wrappedValue.toggle()
        failed.preferenceBinding(\.favoriteLocations.showListInFinder).wrappedValue.toggle()
        failed.templatePlacementBinding(for: templates[0].id).wrappedValue = .hidden
        failed.preferenceBinding(\.accentColor).wrappedValue = .amber
        try require(!failed.setCustomAccentColor(0xFFEE19), "A custom accent was saved over an unwritable preferences file")
        try require(failed.preferences == failedBefore && failed.lastError != nil &&
                    FileMintTheme.shared.accentColor == failedBefore.accentColor, "Failed controls did not roll back")
        model.preferences = original
        try require(model.save(), "Restore isolated preferences")
        try await checkTemplateInspector(store: store)
        let output = root.appendingPathComponent("settings-review", isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: false)
        var sample = try TemplateCatalog.customTemplate(name: "项目简报", fileExtension: "md",
            content: "# 项目简报\n\n## 项目目标\n- 明确交付范围\n- 确认关键节点", id: "qa-project-brief",
            in: original.templates, suggestedFileName: "项目简报.md")
        sample.rank = 1
        model.preferences.templates.insert(sample, at: 0)
        model.preferences.templatePreviewEnabled = true
        defer { model.preferences = original; _ = model.save() }
        model.selectedPane = .general
        try await Task.sleep(for: .milliseconds(100))
        for (language, appearance, width, height) in [(AppLanguage.chinese, AppAppearance.light, 1040.0, 720.0),
                                                     (.english, .dark, 960.0, 680.0)] {
            if let i = model.preferences.templates.firstIndex(where: { $0.id == sample.id }) {
                model.preferences.templates[i].displayName = language == .chinese ? "项目简报" : "Project Brief"
                model.preferences.templates[i].group = language == .chinese ? "项目资料" : "Project documents"
                model.preferences.pinnedTemplateIDs = [sample.id]
                if language == .english {
                    model.preferences.templates[i].content = "# Project Brief\n\n## Scope\n- Define deliverables\n- Confirm milestones"
                    model.preferences.templates[i].suggestedFileName = "Project Brief.md"
                }
            }
            model.preferences.language = language
            try require(model.save(), "Save fixture language")
            model.setAppearance(appearance)
            window.setContentSize(NSSize(width: width, height: height))
            for pane in PreferencesModel.Pane.allCases {
                model.selectedPane = pane
                try await Task.sleep(for: .milliseconds(250))
                guard let view = window.contentView,
                      let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { throw ResourceError.failed }
                view.layoutSubtreeIfNeeded(); window.display(); view.cacheDisplay(in: view.bounds, to: bitmap)
                guard let png = bitmap.representation(using: .png, properties: [:]) else { throw ResourceError.failed }
                try png.write(to: output.appendingPathComponent("\(language.rawValue)-\(pane.rawValue).png"))
                try require(abs(view.bounds.width - width) < 1 && abs(view.bounds.height - height) < 1, "Window grew beyond requested size")
                if pane == .fileTypes {
                    let saved = store.load()
                    try await checkFilenameRuleEditor(templateID: sample.id, language: language, output: output)
                    try require(store.load() == saved, "Cancelling the filename editor changed saved preferences")
                } else if pane == .general {
                    let saved = store.load().firstFileGuideCollapsed
                    try await clickSetting("onboarding.toggle", in: view)
                    try require(store.load().firstFileGuideCollapsed != saved, "Guide visibility did not persist")
                    try await clickSetting("onboarding.toggle", in: view)
                    try require(store.load().firstFileGuideCollapsed == saved, "Guide did not resume")
                    if !saved {
                        for _ in 0..<60 where find("onboarding.authorize", below: view) == nil {
                            try await Task.sleep(for: .milliseconds(25))
                        }
                        try require(find("onboarding.authorize", below: view) != nil, "Folder action missing after grant check")
                        try require(find("onboarding.result", below: view) != nil, "Guide result row missing after resume")
                        if model.firstFileName == nil {
                            try await clickSetting("onboarding.create", in: view)
                            guard let panel = CustomFileSavePanelController.shared.panel, panel.isVisible,
                                  panel.attachedSheet == nil else { throw ResourceError.failed }
                            panel.performClose(nil)
                            try require(model.firstFileName == nil, "Cancelling the guide draft reported success")
                        }
                    }
                } else if pane == .favoriteLocations {
                    try await checkFavoriteSearchFocus(in: view, output: output)
                }
            }
        }
        model.selectedPane = .fileTypes
        print("SETTINGS_REVIEW_CAPTURES \(output.path)")
    }

    private func checkFilenameRuleEditor(templateID: String, language: AppLanguage, output: URL) async throws {
        func failure(_ message: String) -> NSError {
            NSError(domain: "FilenameEditor", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
        }
        func attribute(_ node: NSObject, _ key: String) -> Any? {
            node.responds(to: NSSelectorFromString(key)) ? node.value(forKey: key) : nil
        }
        func nodes(_ node: NSObject, depth: Int = 0) -> [NSObject] {
            guard depth < 30 else { return [] }
            let children = attribute(node, "accessibilityChildren") as? [NSObject] ?? []
            return [node] + children.flatMap { nodes($0, depth: depth + 1) }
        }
        func find(_ id: String, in view: NSView) -> NSObject? {
            nodes(view).first { attribute($0, "accessibilityIdentifier") as? String == id }
        }
        func press(_ id: String, in view: NSView) async throws {
            let action = NSSelectorFromString("accessibilityPerformPress")
            for _ in 0..<50 {
                if let control = find(id, in: view), control.responds(to: action) {
                    _ = control.perform(action)
                    try await Task.sleep(for: .milliseconds(50))
                    return
                }
                try await Task.sleep(for: .milliseconds(20))
            }
            throw failure("Missing template control " + id)
        }
        // Exercise both widths without altering the page fixtures or persisting a gate change.
        let originalPreview = model.preferences.templatePreviewEnabled
        defer { model.preferences.templatePreviewEnabled = originalPreview }
        model.preferences.templatePreviewEnabled = language == .english
        guard let content = window.contentView else { throw ResourceError.failed }
        guard find("templates.search", in: content) != nil, find("templates.groupFilter", in: content) != nil,
              find("templates.pin", in: content) != nil else { throw failure("Library organization controls missing") }
        try await press("templates.projects", in: content)
        for _ in 0..<50 where window.attachedSheet?.isVisible != true { try await Task.sleep(for: .milliseconds(20)) }
        guard let projectSheet = window.attachedSheet, let project = projectSheet.contentView else {
            throw failure("Missing project sheet")
        }
        for _ in 0..<60 where find("project.structureName", in: project) == nil {
            try await Task.sleep(for: .milliseconds(25))
        }
        guard find("project.structureName", in: project) != nil, find("project.path", in: project) != nil,
              find("project.source", in: project) != nil, find("project.save", in: project) != nil else {
            throw failure("Missing project structure controls")
        }
        guard find("project.pattern", in: project) == nil else { throw failure("New structures expanded by default") }
        try await press("project.variables", in: project)
        guard find("project.pattern", in: project) != nil else { throw failure("Project pattern field did not appear") }
        project.layoutSubtreeIfNeeded()
        projectSheet.display()
        guard let image = project.bitmapImageRepForCachingDisplay(in: project.bounds) else { throw ResourceError.failed }
        project.cacheDisplay(in: project.bounds, to: image)
        guard let capture = image.representation(using: .png, properties: [:]) else { throw ResourceError.failed }
        try capture.write(to: output.appendingPathComponent("\(language.rawValue)-project.png"))
        func rowCount() -> Int {
            nodes(project).filter { attribute($0, "accessibilityIdentifier") as? String == "project.path" }.count
        }
        let existingRows = rowCount()
        try await press("project.addRow", in: project)
        guard rowCount() == existingRows + 1 else { throw failure("Add Row did not insert an editable path") }
        try await press("project.cancelEdit", in: project)
        guard projectSheet.isVisible, let close = projectSheet.contentView else { throw failure("Lost project manager") }
        try await press("project.close", in: close)
        for _ in 0..<50 where window.attachedSheet != nil { try await Task.sleep(for: .milliseconds(20)) }
        guard window.attachedSheet == nil else { throw failure("Project sheet did not dismiss") }
        try await press("templates.\(templateID).edit", in: content)
        for _ in 0..<50 where window.attachedSheet?.isVisible != true { try await Task.sleep(for: .milliseconds(20)) }
        guard let sheet = window.attachedSheet, let editor = sheet.contentView else { throw failure("Editor did not open") }
        for token in ["project", "date"] {
            try await press("templateEditor.insert." + token, in: editor)
        }
        try await Task.sleep(for: .milliseconds(180))
        let expected = (language == .chinese ? "项目简报" : "Project Brief") + "-FileMint-2026-01-01.md"
        guard find("templateEditor.group", in: editor) != nil,
              find("templateEditor.defaultProject", in: editor) != nil,
              let example = find("template.filenameExample", in: editor),
              nodes(example).contains(where: { node in
                  ["accessibilityValue", "accessibilityLabel", "accessibilityTitle"].contains {
                      attribute(node, $0) as? String == expected
                  }
              }) else { throw failure("Missing project field or incorrect UTC filename example for " + language.rawValue) }

        editor.layoutSubtreeIfNeeded()
        sheet.display()
        guard let bitmap = editor.bitmapImageRepForCachingDisplay(in: editor.bounds) else { throw ResourceError.failed }
        editor.cacheDisplay(in: editor.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else { throw ResourceError.failed }
        try png.write(to: output.appendingPathComponent("\(language.rawValue)-filename-rule.png"))
        try await press("templateEditor.insert.year", in: editor)
        guard let withYear = find("template.filenameExample", in: editor),
              nodes(withYear).contains(where: { node in
                  ["accessibilityValue", "accessibilityLabel", "accessibilityTitle"].contains {
                      attribute(node, $0) as? String == String(expected.dropLast(3)) + "-2026.md"
                  }
              }) else { throw failure("Year did not precede the suffix") }
        try await press("templateEditor.cancel", in: editor)
        for _ in 0..<50 where window.attachedSheet != nil { try await Task.sleep(for: .milliseconds(20)) }
        guard window.attachedSheet == nil else { throw failure("Editor did not dismiss") }
        print("PASS filename editor insertion, UTC example and cancellation in \(language.rawValue)")
    }

    private func find(_ id: String, below node: NSObject, depth: Int = 0) -> NSObject? {
        func attribute(_ key: String) -> Any? {
            guard node.responds(to: NSSelectorFromString(key)) else { return nil }
            return node.value(forKey: key)
        }
        if attribute("accessibilityIdentifier") as? String == id { return node }
        guard depth < 30, let children = attribute("accessibilityChildren") as? [NSObject] else { return nil }
        return children.lazy.compactMap { self.find(id, below: $0, depth: depth + 1) }.first
    }

    @discardableResult
    private func clickSetting(_ id: String, in view: NSView) async throws -> NSRect {
        guard let item = find(id, below: view), item.responds(to: NSSelectorFromString("accessibilityFrame")),
              let frame = (item.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue else {
            throw NSError(domain: "SettingsReview", code: 1, userInfo: [NSLocalizedDescriptionKey: "Missing \(id) frame"])
        }
        let point = window.convertPoint(fromScreen: NSPoint(x: frame.midX, y: frame.midY))
        // Queue both events so a native editor can track through mouse-up.
        for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            guard let event = NSEvent.mouseEvent(with: kind, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { throw ResourceError.failed }
            NSApp.postEvent(event, atStart: false)
        }
        try await Task.sleep(for: .milliseconds(100))
        return view.convert(window.convertFromScreen(frame), from: nil)
    }

    private func checkFavoriteSearchFocus(in view: NSView, output: URL) async throws {
        func failure(_ message: String) -> NSError {
            NSError(domain: "FavoriteSearchFocus", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        for _ in 0..<50 where !window.isKeyWindow { try await Task.sleep(for: .milliseconds(20)) }
        guard window.isKeyWindow else {
            throw failure("Settings window did not become key (active=\(NSApp.isActive), visible=\(window.isVisible), canKey=\(window.canBecomeKey))")
        }
        let field = try await clickSetting("favorites.search", in: view)
        // The accessibility frame can refer to the inner editor. Include the padding
        // and measure from the neutral outline, independently of the backing scale.
        let area = field.insetBy(dx: -7, dy: -7).integral
        func capture() throws -> NSBitmapImageRep {
            guard let image = view.bitmapImageRepForCachingDisplay(in: area) else { throw ResourceError.failed }
            view.layoutSubtreeIfNeeded(); window.display(); view.cacheDisplay(in: area, to: image)
            return image
        }
        let active = try capture()
        try active.representation(using: .png, properties: [:])?.write(to:
            output.appendingPathComponent("\(model.preferences.language.rawValue)-favorite-focus.png"))
        guard window.isKeyWindow, let editor = window.firstResponder as? NSTextView,
              editor.isEditable, editor.convert(editor.bounds, to: view).intersects(field) else {
            let responder = window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil"
            throw failure("Favorite search editor missing. Key=\(window.isKeyWindow), responder=\(responder)")
        }
        guard window.makeFirstResponder(nil) else {
            throw failure("Could not leave favorite search")
        }
        try await Task.sleep(for: .milliseconds(100))
        let neutral = try capture()
        var accent: NSColor?
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            accent = FileMintTheme.shared.palette.accentNS.usingColorSpace(.sRGB)
        }
        guard let accent, window.firstResponder !== editor else { throw failure("Favorite search retained focus") }
        func distance(_ a: NSColor, _ b: NSColor) -> CGFloat {
            max(abs(a.redComponent - b.redComponent), abs(a.greenComponent - b.greenComponent),
                abs(a.blueComponent - b.blueComponent))
        }
        let w = active.pixelsWide, h = active.pixelsHigh
        let scale = CGFloat(w) / area.width
        let width: CGFloat = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? 2 : 1.5
        for side in ["left", "right", "top", "bottom"] {
            // Stop at the first edge, before the placeholder or insertion point.
            func sample(_ image: NSBitmapImageRep, _ offset: Int) throws -> NSColor {
                let x = side == "left" ? offset : side == "right" ? w - 1 - offset : w * 2 / 3
                let y = side == "top" ? offset : side == "bottom" ? h - 1 - offset : h / 2
                guard let color = image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { throw ResourceError.failed }
                return color
            }
            let outside = try sample(neutral, 0)
            let offsets = 0..<Int(11 * scale)
            guard let edge = try offsets.first(where: { try distance(sample(neutral, $0), outside) > 0.035 }),
                  let start = try offsets.first(where: { try distance(sample(active, $0), accent) < 0.22 }),
                  abs(start - edge) <= 1 else { throw failure("Missing or displaced \(side) search focus outline") }
            let end = try (start..<Int(14 * scale)).first { try distance(sample(active, $0), accent) >= 0.22 }
            guard let end, abs(CGFloat(end - start) - width * scale) <= 1,
                  try distance(sample(neutral, start), sample(active, start)) > 0.05 else {
                throw failure("Wrong or persistent \(side) search outline at pixel \(start), end \(String(describing: end)), scale \(scale)")
            }
        }
        print("PASS favorite search: thin inset accent on all four edges and neutral on blur")
    }

    private func checkTemplateInspector(store: FileMintPreferencesStore) async throws {
        func check(_ condition: Bool, _ message: String) throws {
            guard condition else { throw NSError(domain: "TemplateInspector", code: 1,
                userInfo: [NSLocalizedDescriptionKey: message]) }
        }
        guard let content = window.contentView, model.preferences.templates.count >= 2 else { throw ResourceError.failed }
        let first = model.preferences.templates[0].id
        let second = model.preferences.templates[1].id
        let saved = store.load()
        model.selectedPane = .fileTypes
        try await Task.sleep(for: .milliseconds(200))
        try check(find("templates.\(first).edit", below: content) != nil, "Initial template did not populate the inspector")
        try check(find("templates.fullPreview", below: content) == nil, "Preview control shown with the feature off")
        try await clickSetting("templates.\(second).select", in: content)
        try check(find("templates.\(first).edit", below: content) == nil, "Inspector still offered actions for the old selection")
        try check(find("templates.\(second).placement", below: content) != nil &&
                  find("templates.\(second).edit", below: content) != nil, "Inspector controls did not follow the selected template")
        guard let up = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
            context: nil, characters: "\u{F700}", charactersIgnoringModifiers: "\u{F700}", isARepeat: false, keyCode: 126) else {
            throw ResourceError.failed
        }
        NSApp.postEvent(up, atStart: false)
        try await Task.sleep(for: .milliseconds(100))
        try check(find("templates.\(first).edit", below: content) != nil, "The library lost arrow-key navigation after taking row focus")
        try check(store.load() == saved, "Selecting a template changed preferences")
        try await clickSetting("templates.pin", in: content)
        try check(store.load().pinnedTemplateIDs == [first], "Pin button did not persist the selected template")
        try await clickSetting("templates.pin", in: content)
        try check(store.load() == saved, "Pin/unpin changed template ranks or another setting")
        try await clickSetting("templates.search", in: content)
        guard let search = window.firstResponder as? NSTextView else { throw ResourceError.failed }
        search.insertText(".md", replacementRange: NSRange(location: 0, length: 0))
        try await Task.sleep(for: .milliseconds(120))
        try check(find("templates.markdown.edit", below: content) != nil &&
                  find("templates.\(first).select", below: content) == nil, "Search did not filter and reselect")
        search.selectAll(nil)
        search.deleteBackward(nil)
        try await Task.sleep(for: .milliseconds(120))
        try check(find("templates.\(first).select", below: content) != nil && store.load() == saved,
                  "Clearing a search did not restore the unmodified library")
        try await clickSetting("templates.\(first).select", in: content)
        model.setCreationFeature(preview: true)
        try await Task.sleep(for: .milliseconds(120))
        try check(find("templates.fullPreview", below: content) != nil, "Enabling previews did not update the inspector")
        model.setCreationFeature(preview: false)
        print("PASS template inspector: selection-scoped edits and preview gating")
    }

    private func checkPreferenceFailureRollback(root: URL) async throws {
        func require(_ value: Bool, _ message: String) throws {
            if !value { throw NSError(domain: "SettingsRollback", code: 1, userInfo: [NSLocalizedDescriptionKey: message]) }
        }
        let directory = root.appendingPathComponent("settings-rollback-" + UUID().uuidString, isDirectory: true)
        let retained = directory.appendingPathComponent("retained", isDirectory: true)
        let added = directory.appendingPathComponent("added", isDirectory: true)
        let second = directory.appendingPathComponent("second", isDirectory: true)
        for folder in [retained, added, second] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        let store = FileMintPreferencesStore(fileURL: directory.appendingPathComponent("preferences.json"))
        var initial = FileMintPreferences.default
        initial.monitoredFolderURLs = [retained]
        initial.launchAtLogin = false
        initial.automaticallyChecksForUpdates = true
        initial.monitoredFolderBookmarks[retained.path] = try retained.bookmarkData(options: .withSecurityScope,
            includingResourceValuesForKeys: nil, relativeTo: nil)
        try store.save(initial)
        let settings = PreferencesModel(store: store,
            documentTemplates: DocumentTemplateStore(directory: directory.appendingPathComponent("assets")))
        for _ in 0..<100 where settings.templateRecoveryError != nil || settings.isMutatingTemplates {
            try await Task.sleep(for: .milliseconds(20))
        }
        try require(settings.templateRecoveryError == nil && !settings.isMutatingTemplates,
                    "Rollback fixture did not finish startup recovery")
        try require(settings.rememberMonitoredFolders([added, second]), "Folder additions did not save")
        try require(store.load() == settings.preferences && settings.preferences.monitoredFolderURLs == [retained, added, second],
                    "Successful folder additions lost the complete selection")
        try require(settings.preferences.monitoredFolderBookmarks == initial.monitoredFolderBookmarks,
                    "Adding menu locations must not add authorization")
        settings.removeFolder(added)
        settings.removeFolder(second)
        try require(store.load() == settings.preferences && settings.preferences.monitoredFolderURLs == [retained],
                    "Successful folder removal did not persist")
        settings.removeFolder(retained)
        try require(settings.preferences.monitoredFolderURLs.isEmpty && settings.preferences.monitoredFolderBookmarks == initial.monitoredFolderBookmarks,
                    "Removing a menu location must keep its legacy grant")
        try require(settings.rememberMonitoredFolders([retained]), "Restoring a menu location did not save")
        try require(settings.forgetDirectoryWriteAccess(path: retained.path, legacy: true)
                    && store.load().monitoredFolderBookmarks.isEmpty && store.load().monitoredFolderURLs == [retained],
                    "Removing a legacy grant must keep the Finder menu location")
        let savedMenuLocations = try Data(contentsOf: store.location!)
        try settings.rememberedFileAccess.rememberWriteDirectory(added)
        let addedPath = added.resolvingSymlinksInPath().standardizedFileURL.path
        try require(try settings.rememberedFileAccess.directoryWritePaths() == [addedPath], "Saved directory is missing from the grant list")
        try require(settings.forgetDirectoryWriteAccess(path: addedPath, legacy: false)
                    && (try settings.rememberedFileAccess.directoryWritePaths()).isEmpty,
                    "Settings did not remove the saved write grant")
        try require(try Data(contentsOf: store.location!) == savedMenuLocations, "Grant changes rewrote menu preferences")

        var started = false
        var cancelled = false
        let automatic = UpdateModel(preferencesModel: settings, automaticCheckStartupDelay: 0.01) { _ in
            started = true
            do { try await Task.sleep(for: .seconds(30)) }
            catch { cancelled = true; throw error }
            return nil
        }
        automatic.startAutomaticChecks()
        defer { automatic.cancel() }
        for _ in 0..<100 where !started { try await Task.sleep(for: .milliseconds(20)) }
        try require(started && automatic.state == .checking, "Automatic rollback fixture did not start")
        let previous = settings.preferences
        // Simulate a settings file becoming damaged while the app is running.
        // The production store rejects every mutation without replacing bytes.
        let damaged = Data("{damaged".utf8)
        try damaged.write(to: store.location!)
        try require(!settings.recordUpdateCheckAttempt(Date(timeIntervalSince1970: 1234)) &&
                    settings.preferences.lastUpdateCheckAttempt == previous.lastUpdateCheckAttempt,
                    "A failed attempt-time write started a cooldown without a request")
        settings.removeFolder(retained)
        try require(settings.preferences == previous && settings.committedPreferences == previous,
                    "Failed folder removal changed settings or saved authority")
        try require(!settings.rememberMonitoredFolders([added, second]) && settings.preferences == previous,
                    "Failed folder additions retained a partial or unsaved selection")
        settings.setShowMenuBar(!previous.showMenuBar)
        settings.setAutomaticallyChecksForUpdates(false)
        try require(settings.preferences == previous, "Failed startup choices did not roll back")
        try await Task.sleep(for: .milliseconds(100))
        try require(automatic.state == .checking && !cancelled,
                    "A rejected automatic-update choice cancelled the active check")
        try require(settings.lastError != nil && (try Data(contentsOf: store.location!)) == damaged,
                    "Failed preference saves hid the error or changed damaged bytes")
        print("PASS settings rollback: complete folder edits, menu bar, update choice and active-check preservation")
    }

    private func checkAppearance(store: FileMintPreferencesStore, root: URL) throws {
        let original = model.preferences
        for choice in [AppAppearance.dark, .light, .system] {
            print("CHECK appearance \(choice.rawValue)"); fflush(nil)
            model.setAppearance(choice)
            guard store.load().appearance == choice else { throw ResourceError.failed }
            if choice == .system {
                guard NSApp.appearance == nil else { throw ResourceError.failed }
            } else {
                let expected: NSAppearance.Name = choice == .dark ? .darkAqua : .aqua
                guard window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == expected else { throw ResourceError.failed }
            }
        }
        // Loading a stored choice must take effect before any new window is shown.
        model.setAppearance(.dark)
        NSApp.appearance = nil
        let reloaded = PreferencesModel(store: store, documentTemplates: model.documentTemplates)
        guard reloaded.preferences.appearance == .dark, NSApp.appearance?.name == .darkAqua else { throw ResourceError.failed }
        // A failed save restores the visible choice as well as the model value.
        let blocked = root.appendingPathComponent("not-a-directory")
        try Data().write(to: blocked)
        let failed = PreferencesModel(store: FileMintPreferencesStore(fileURL: blocked.appendingPathComponent("preferences.json")),
                                      documentTemplates: model.documentTemplates)
        failed.setAppearance(.dark)
        guard failed.preferences.appearance == .system, failed.lastError != nil, NSApp.appearance == nil else { throw ResourceError.failed }
        model.preferences = original
        // The temporary model above changed the process override; restore via the
        // production setter even when the original fixture was already dark.
        model.setAppearance(original.appearance == .light ? .dark : .light)
        model.setAppearance(original.appearance)
        print("PASS appearance: immediate window update, system reset, persistence, reload and failed-save rollback")
    }

    private func checkAccentColor(store: FileMintPreferencesStore, root: URL) async throws {
        func require(_ condition: Bool, _ message: String) throws {
            guard condition else {
                throw NSError(domain: "AccentColorQA", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
            }
        }
        func views(_ view: NSView) -> [NSView] { [view] + view.subviews.flatMap(views) }
        let selection = model.preferenceBinding(\.accentColor)
        let original = model.preferences
        let originalPane = model.selectedPane
        defer {
            model.preferences = original
            model.save()
            model.selectedPane = originalPane
        }

        model.selectedPane = .general
        window.setContentSize(NSSize(width: 1040, height: 720))
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let draft = "Draft text to preserve"
        board.setString(draft, forType: .string)
        model.presentClipboardText(in: root, pasteboard: board)
        guard let panel = NSApp.windows.first(where: {
            $0.isVisible && $0.identifier?.rawValue == "io.github.daigua.filemint.custom-file"
        }), let content = panel.contentView else { throw ResourceError.failed }
        defer { panel.close() }
        let controls = views(content)
        guard let button = controls.compactMap({ $0 as? NSButton }).first(where: {
            $0.action == NSSelectorFromString("createRequestedFile:")
        }), let editor = controls.compactMap({ $0 as? NSTextView }).first(where: {
            $0.string == draft
        }) else { throw ResourceError.failed }

        func requireActiveAccent(_ expected: UInt32, choice: AppAccentColor, appearance: AppAppearance) throws {
            var colors: [UInt32] = []
            panel.effectiveAppearance.performAsCurrentDrawingAppearance {
                colors = [button.bezelColor, editor.insertionPointColor, FileMintTheme.shared.palette.accentNS].compactMap {
                    $0.flatMap(FileMintStyle.srgbValue)
                }
            }
            try require(colors == [expected, expected, expected] && panel.isVisible && editor.string == draft,
                        "Accent \(choice.rawValue) did not update the open draft and SwiftUI in \(appearance.rawValue)")
            let saved = store.load()
            try require(saved.accentColor == choice && saved.appearance == appearance,
                        "Saving an accent changed the appearance or did not persist")
        }

        let output = root.appendingPathComponent("accent-review", isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let choices: [(AppAccentColor, UInt32, UInt32)] = [
            (.blue, 0x285E9D, 0x9DBFEC), (.purple, 0x694898, 0xC9AFE9),
            (.amber, 0x93521E, 0xEDB784), (.mint, 0x3A8067, 0x98CBB0)
        ]
        for (appearance, dark) in [(AppAppearance.light, false), (.dark, true)] {
            model.setAppearance(appearance)
            for (choice, lightRGB, darkRGB) in choices {
                selection.wrappedValue = choice
                try requireActiveAccent(dark ? darkRGB : lightRGB, choice: choice, appearance: appearance)

                if (choice == .blue && !dark) || (choice == .purple && dark) {
                    try await Task.sleep(for: .milliseconds(150))
                    for (name, target) in [("settings", window!), ("creation", panel)] {
                        guard let view = target.contentView,
                              let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { throw ResourceError.failed }
                        view.layoutSubtreeIfNeeded(); target.display(); view.cacheDisplay(in: view.bounds, to: bitmap)
                        guard let png = bitmap.representation(using: .png, properties: [:]) else { throw ResourceError.failed }
                        try png.write(to: output.appendingPathComponent("\(name)-\(choice.rawValue)-\(appearance.rawValue).png"))
                    }
                }
            }

            let teal = AppAccentPalette(rgb: 0x087D86, dark: dark)
            selection.wrappedValue = .teal
            try requireActiveAccent(teal.accent, choice: .teal, appearance: appearance)
            let lastCustom: UInt32 = 0xA657D8
            for rgb in [0xFFEE19, lastCustom] {
                try require(model.setCustomAccentColor(rgb), "Could not save a custom accent")
                try require(store.load().customAccentRGB == rgb, "The saved swatch was changed while deriving the accent")
                try requireActiveAccent(AppAccentPalette(rgb: rgb, dark: dark).accent, choice: .custom, appearance: appearance)
            }
            selection.wrappedValue = .mint
            try require(store.load().customAccentRGB == lastCustom, "A preset replaced the remembered custom color")
            selection.wrappedValue = .custom
            try requireActiveAccent(AppAccentPalette(rgb: lastCustom, dark: dark).accent, choice: .custom, appearance: appearance)
        }
        print("PASS accent colors: preset and custom light/dark colors, open draft, exact swatch and reuse")
        print("ACCENT_CAPTURES \(output.path)")
    }
    @objc private func clipboardImage() {
        guard let root = model.preferences.monitoredFolderURLs.first,
              let data = try? Data(contentsOf: root.appendingPathComponent("Mountain.png")) else { return }
        let clipboard = NSPasteboard(name: NSPasteboard.Name("FileMint-QA-\(UUID())"))
        clipboard.setData(data, forType: .png)
        Task {
            await model.presentClipboardImage(in: root, pasteboard: clipboard)
            clipboard.releaseGlobally()
            print("READY clipboard image draft using isolated pasteboard")
        }
    }

    @objc private func clipboardText() {
        guard let root = model.preferences.monitoredFolderURLs.first else { return }
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.clearContents()
        let expected = "  中文 🪴\r\n{{fileName}}  "
        guard board.setString(expected, forType: .string) else { return }
        model.presentClipboardText(in: root, pasteboard: board)
        board.clearContents()
        _ = board.setString("Changed after capture", forType: .string)
        print("READY clipboard text draft using isolated pasteboard: \(root.path)")
    }

    private func checkBackgroundSearch(favorites: FavoriteLocationsModel) async throws {
        let preferences = model.committedPreferences
        let destinations = QuickSearchSettingsCatalog.entries(language: preferences.language)
        let catalog = favorites.catalog
        for query in ["path bar", "navigation bar", "路径栏", "导航条"] {
            let results = QuickSearchCatalog.search(query, preferences: preferences, favorites: catalog,
                                                    settings: destinations, scope: .settings)
            guard results.map(\.id) == [.settings("fileTools")] else { throw ResourceError.failed }
        }
        for (query, tool) in [("OCR", ResourceTool.ocr), ("压缩图片", .compress), ("EXIF", .removeMetadata)] {
            let matches = QuickSearchCatalog.search(query, preferences: preferences, favorites: catalog,
                                                    settings: destinations)
            guard matches.first?.id == .imageTool(tool) else { throw ResourceError.failed }
        }
        let results = QuickSearchCatalog.search("OCR", preferences: preferences, favorites: catalog, settings: destinations)
        guard results.map(\.id) == [.imageTool(.ocr), .settings("resourceTools")] else { throw ResourceError.failed }
        var selection = QuickSearchSelection()
        selection.reconcile(results, reset: true)
        guard selection.id == .imageTool(.ocr) else { throw ResourceError.failed }
        let empty = QuickSearchCatalog.search("zzz", preferences: preferences, favorites: catalog, settings: destinations)
        selection.reconcile(empty, reset: true)
        guard empty.isEmpty && selection.id == nil else { throw ResourceError.failed }
        var openedPicker = false
        let search = QuickSearchPanelController(chooseImages: { _ in openedPicker = true; return true })
        do {
            try await search.execute(.imageTool(.removeMetadata), settings: model, favorites: favorites)
            throw ResourceError.failed
        } catch QuickSearchExecutionError.unavailable {}
        guard !openedPicker && search.panel == nil && preferences == model.committedPreferences else { throw ResourceError.failed }
        print("PASS background Quick Search: app settings catalog, bilingual actions and stale picker rejection")
    }

    private func fixture(_ url: URL, variant: Int) throws {
        guard let context = CGContext(data: nil, width: 1600, height: 1000, bitsPerComponent: 8, bytesPerRow: 6400,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw ResourceError.failed }
        context.setFillColor(CGColor(red: variant == 0 ? 0.87 : 0.82, green: 0.91, blue: 0.86, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 1600, height: 1000))
        context.setFillColor(CGColor(red: 0.4, green: 0.55, blue: variant == 0 ? 0.47 : 0.61, alpha: 1))
        context.move(to: CGPoint(x: 0, y: 0)); context.addLine(to: CGPoint(x: 590, y: 850))
        context.addLine(to: CGPoint(x: 1200, y: 0)); context.closePath(); context.fillPath()
        context.setFillColor(CGColor(red: 0.24, green: 0.42, blue: 0.34, alpha: 1))
        context.move(to: CGPoint(x: 500, y: 0)); context.addLine(to: CGPoint(x: 1200, y: 560))
        context.addLine(to: CGPoint(x: 1600, y: 100)); context.addLine(to: CGPoint(x: 1600, y: 0)); context.closePath(); context.fillPath()
        let value = NSAttributedString(string: "FILEMINT 2026", attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Helvetica" as CFString, 42, nil),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0.2, alpha: 1)])
        context.textPosition = CGPoint(x: 80, y: 900)
        CTLineDraw(CTLineCreateWithAttributedString(value), context)
        guard let image = context.makeImage(), let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else { throw ResourceError.failed }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw ResourceError.failed }
    }
}
