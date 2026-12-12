import FileMintCore
import Foundation
import Testing

@Suite("Open with App")
struct OpenWithTests {
    private let root = URL(fileURLWithPath: "/Users/example/Work", isDirectory: true)

    private func app(_ name: String = "Visual Studio Code", placement: OpenWithMenuPlacement = .submenu) -> OpenWithApplication {
        OpenWithApplication(name: name, bundleIdentifier: "example.\(name)",
            url: URL(fileURLWithPath: "/Applications/\(name).app"), bookmark: Data([1, 2, 3]), placement: placement)
    }

    private func preferences(_ apps: [OpenWithApplication]) -> FileMintPreferences {
        var preferences = FileMintPreferences.default
        preferences.monitoredFolderURLs = [root]
        preferences.openWith.applications = apps
        return preferences
    }

    @Test("old preferences start empty and new entries default to submenu without changing other modules")
    func defaultsAndPersistence() throws {
        let old = try JSONDecoder().decode(FileMintPreferences.self,
            from: Data(#"{"language":"zh-Hans","revealAfterCreation":false,"fileTools":{"isEnabled":true}}"#.utf8))
        #expect(old.openWith.applications.isEmpty)
        #expect(old.language == .chinese && !old.revealAfterCreation && old.fileTools.isEnabled)
        var value = old
        let added = app()
        #expect(added.placement == .submenu)
        value.openWith.add(added)
        value.openWith.add(app("Preview", placement: .main))
        let saved = try JSONDecoder().decode(FileMintPreferences.self, from: JSONEncoder().encode(value))
        #expect(saved.openWith == value.openWith)
        #expect(saved.fileTools == old.fileTools && saved.resourceTools == old.resourceTools)
        #expect(saved.templates == old.templates && saved.monitoredFolderURLs == old.monitoredFolderURLs)
    }

    @Test("all placements partition apps exactly once and hide only an empty submenu")
    func placement() {
        let empty = OpenWithMenuLayout(applications: [])
        #expect(empty.main.isEmpty && empty.submenu.isEmpty && !empty.showsSubmenu)
        for mask in 0..<8 {
            let apps = (0..<3).map { app("App \($0)", placement: mask & (1 << $0) == 0 ? .submenu : .main) }
            let layout = OpenWithMenuLayout(applications: apps)
            #expect(layout.main == apps.filter { $0.placement == .main })
            #expect(layout.submenu == apps.filter { $0.placement == .submenu })
            #expect(layout.main.count + layout.submenu.count == apps.count)
            #expect(Set((layout.main + layout.submenu).map(\.id)).count == apps.count)
            #expect(layout.showsSubmenu == (mask != 7))
        }
    }

    @Test("reordering persists and sets relative order at both Finder menu levels")
    func reorderedMenu() throws {
        var value = preferences([app("A", placement: .main), app("B"),
                                 app("C", placement: .main), app("D")])
        let ids = value.openWith.applications.map(\.id)
        value.openWith.move(ids[3], to: ids[0])
        value.openWith.move(ids[0], to: ids[2])
        #expect(value.openWith.applications.map(\.name) == ["D", "B", "C", "A"])
        value.openWith.move(ids[1], by: -1)
        #expect(value.openWith.applications.map(\.name) == ["B", "D", "C", "A"])
        value.openWith.move(ids[1], by: -1)
        value.openWith.move(ids[3], to: UUID())
        let saved = try JSONDecoder().decode(FileMintPreferences.self, from: JSONEncoder().encode(value))
        let available = OpenWithPolicy.availableApplications(selection: [root.appendingPathComponent("sample.txt")],
            isItemMenu: true, preferences: saved)
        let layout = OpenWithMenuLayout(applications: available)
        #expect(saved.openWith.applications.map(\.name) == ["B", "D", "C", "A"])
        #expect(layout.main.map(\.name) == ["C", "A"])
        #expect(layout.submenu.map(\.name) == ["B", "D"])
        #expect(saved.openWith.applications.map(\.id) == [ids[1], ids[3], ids[2], ids[0]])
    }

    @Test("files, folders and mixed selections are allowed only for a complete local in-scope item menu")
    func selectionScope() {
        let preferences = preferences([app()])
        let file = root.appendingPathComponent("文档 % 🪴.txt")
        let folder = root.appendingPathComponent("Folder", isDirectory: true)
        for selection in [[file], [folder], [file, folder]] {
            #expect(OpenWithPolicy.availableApplications(selection: selection, isItemMenu: true,
                preferences: preferences).count == 1)
            #expect(OpenWithPolicy.availableApplications(selection: selection, isItemMenu: false,
                preferences: preferences).isEmpty)
        }
        #expect(OpenWithPolicy.availableApplications(selection: [], isItemMenu: true, preferences: preferences).isEmpty)
        for outsider in [URL(fileURLWithPath: "/Users/example/Work-other/a.txt"),
                         URL(string: "https://example.com/a.txt")!,
                         URL(string: "file://server/Users/example/Work/a.txt")!,
                         URL(string: "file:///Users/example/Work/a.txt?launch=1")!] {
            #expect(OpenWithPolicy.availableApplications(selection: [file, outsider], isItemMenu: true,
                preferences: preferences).isEmpty)
        }
    }

    @Test("duplicate apps refresh their access and location, retaining order, ID and placement")
    func duplicates() {
        var preferences = OpenWithPreferences()
        let first = app(placement: .main)
        let second = app("Preview")
        preferences.add(first)
        preferences.add(second)
        var moved = first
        moved.url = URL(fileURLWithPath: "/Users/example/Applications/Code.app")
        moved.bookmark = Data([4, 5, 6])
        moved.placement = .submenu
        preferences.add(moved)
        #expect(preferences.applications.map(\.id) == [first.id, second.id])
        #expect(preferences.applications[0].placement == .main)
        #expect(preferences.applications[0].url == moved.url && preferences.applications[0].bookmark == moved.bookmark)
        let replacement = OpenWithApplication(name: "Replacement", bundleIdentifier: "example.replacement",
            url: moved.url, bookmark: Data([7]))
        preferences.add(replacement)
        #expect(preferences.applications.count == 2)
        #expect(preferences.applications[0].id == first.id && preferences.applications[0].placement == .main)
        #expect(preferences.applications[0].bundleIdentifier == "example.replacement")
    }

    @Test("a different app at the same location gets its own directory mode")
    func replacedTerminalMode() throws {
        let path = URL(fileURLWithPath: "/Applications/Example.app")
        var settings = OpenWithPreferences()
        let terminal = OpenWithApplication(name: "Terminal", bundleIdentifier: "com.apple.Terminal",
            url: path, bookmark: Data([1]), placement: .main, terminalOpenMode: .newWindow)
        settings.add(terminal)
        let editor = OpenWithApplication(name: "Editor", bundleIdentifier: "example.editor", url: path, bookmark: Data([2]))
        settings.add(editor)
        #expect(settings.applications.count == 1)
        #expect(settings.applications[0].id == terminal.id && settings.applications[0].placement == .main)
        #expect(settings.applications[0].terminalOpenMode == .applicationDefault)
        // Also repair a previously persisted hidden mode.
        settings.applications[0].terminalOpenMode = .newWindow
        let repaired = try JSONDecoder().decode(OpenWithPreferences.self, from: JSONEncoder().encode(settings))
        #expect(repaired.applications[0].terminalOpenMode == .applicationDefault)
        settings.add(OpenWithApplication(name: "Otty", bundleIdentifier: "io.appmakes.otty", url: path, bookmark: Data([3])))
        #expect(settings.applications[0].terminalOpenMode == .newTab)
        var moved = settings.applications[0]
        settings.applications[0].terminalOpenMode = .applicationDefault
        moved.url = root.appendingPathComponent("Moved.app")
        settings.add(moved)
        #expect(settings.applications.count == 1 && settings.applications[0].terminalOpenMode == .applicationDefault)
    }

    @Test("an application moving onto another saved path keeps its own settings", arguments: [true, false])
    func twoMatches(terminalFirst: Bool) throws {
        let old = app("Old")
        let terminal = OpenWithApplication(name: "Terminal", bundleIdentifier: "com.apple.Terminal",
            url: root.appendingPathComponent("Terminal.app"), bookmark: Data([1]), placement: .main, terminalOpenMode: .newWindow)
        var settings = OpenWithPreferences()
        settings.applications = terminalFirst ? [terminal, old] : [old, terminal]
        settings.add(OpenWithApplication(name: "Moved", bundleIdentifier: terminal.bundleIdentifier,
            url: old.url, bookmark: Data([2])))
        #expect(settings.applications.count == 1)
        let moved = try #require(settings.applications.first)
        #expect(moved.id == terminal.id && moved.placement == .main && moved.terminalOpenMode == .newWindow)
        #expect(moved.url == old.url && moved.bookmark == Data([2]))
    }

    @Test("malformed records are isolated and invalid placement safely defaults to submenu")
    func malformedRecords() throws {
        let first = app()
        let last = app("Preview", placement: .main)
        let encode: (OpenWithApplication) throws -> [String: Any] = {
            try JSONSerialization.jsonObject(with: JSONEncoder().encode($0)) as! [String: Any]
        }
        var badPlacement = try encode(first)
        badPlacement["placement"] = "unknown"
        var remote = try encode(app("Remote"))
        remote["url"] = "https://example.com/Remote.app"
        var emptyName = try encode(app("Blank"))
        emptyName["name"] = " "
        let json: [String: Any] = ["applications": [badPlacement, NSNull(), ["name": "partial"], remote,
                                                  emptyName, try encode(first), try encode(last)]]
        let value = try JSONDecoder().decode(OpenWithPreferences.self,
            from: JSONSerialization.data(withJSONObject: json))
        #expect(value.applications.map(\.id) == [first.id, last.id])
        #expect(value.applications[0].placement == .submenu && value.applications[1].placement == .main)
    }

    @Test("menu snapshots keep their original selection and reject removed, replaced or out-of-scope apps")
    func staleMenu() throws {
        let app = app()
        var preferences = preferences([app])
        var selection = [root.appendingPathComponent("first.txt"), root.appendingPathComponent("Folder")]
        var registry = FileMenuActionRegistry()
        let tag = registry.register([FileMenuAction(directory: root, openWithApplication: app.reference, selection: selection)])[0]
        selection = [root.appendingPathComponent("later.txt")]
        _ = registry.register([FileMenuAction(directory: root, openWithApplication: app.reference, selection: selection)])
        let snapshot = registry.takeAction(for: tag)
        let action = try #require(snapshot)
        #expect(action.selection.map(\.lastPathComponent) == ["first.txt", "Folder"])
        let consumed = registry.takeAction(for: tag)
        #expect(consumed == nil)
        let reference = try #require(action.openWithApplication)
        #expect(OpenWithPolicy.application(for: reference, selection: action.selection, preferences: preferences) == app)
        preferences.openWith.applications[0].placement = .main
        #expect(OpenWithPolicy.application(for: reference, selection: action.selection, preferences: preferences) != nil)
        preferences.openWith.applications[0].url = URL(fileURLWithPath: "/Applications/Other.app")
        #expect(OpenWithPolicy.application(for: reference, selection: action.selection, preferences: preferences) == nil)
        preferences.openWith.applications = []
        #expect(OpenWithPolicy.application(for: reference, selection: action.selection, preferences: preferences) == nil)
        preferences.openWith.applications = [app]
        preferences.monitoredFolderURLs = []
        #expect(OpenWithPolicy.application(for: reference, selection: action.selection, preferences: preferences) == nil)
    }

    @Test("opening uses private single-use expiring tickets, preserving literal paths and app identity")
    func transport() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = FileOperationTicketStore(directory: directory)
        let request = FileOperationRequest.openWith(application: app().reference,
            selection: [root.appendingPathComponent("资料 % & #.txt"), root.appendingPathComponent("a folder")])
        let now = Date()
        let url = try store.enqueue(request, now: now)
        #expect(!url.absoluteString.contains(".app") && !url.absoluteString.contains("txt"))
        #expect(try store.consume(url, now: now) == request)
        #expect(try store.consume(url, now: now) == nil)
        let expired = try store.enqueue(request, now: now)
        #expect(try store.consume(expired, now: now.addingTimeInterval(61)) == nil)
        #expect(try store.consume(URL(string: "filemint://move?app=/Applications/Code.app&file=/tmp/a")!) == nil)
    }

    @Test("menu wording is localized and app names are literal, not format strings")
    func labels() {
        let app = app("Code %@ 资料")
        #expect(app.menuTitle(language: .chinese) == "使用「Code %@ 资料」打开")
        #expect(app.menuTitle(language: .english) == "Open with Code %@ 资料")
        for key in [FileMintTextKey.openWithApps, .openWithAppsHint, .addApplication, .openWithEmptyTitle,
                    .openWithEmptyHint, .openWithSubmenu, .openWithMenuHint, .openWithUnavailableApp,
                    .openWithChanged, .openWithMissingSelection, .openWithFailed, .openWithReorderHint,
                    .openWithAuthorizeFolder, .openWithFolderAccessHint, .openWithFolderSettings, .openWithFolderAccessFailed] {
            #expect(FileMintStrings.text(key, language: .english) != key.rawValue)
            #expect(FileMintStrings.text(key, language: .english) != FileMintStrings.text(key, language: .chinese))
        }
    }

    @Test("folder background shares the configured app list and terminal mode survives updates")
    func directoryAndModes() throws {
        let terminal = OpenWithApplication(name: "Terminal", bundleIdentifier: "com.apple.Terminal",
            url: URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app"), bookmark: Data([1]))
        #expect(terminal.terminalOpenMode == .newTab)
        #expect(TerminalAdapter(bundleIdentifier: "com.googlecode.iterm2") == .iterm2)
        #expect(TerminalAdapter(bundleIdentifier: "com.mitchellh.ghostty") == .ghostty)
        #expect(TerminalAdapter(bundleIdentifier: "dev.warp.Warp-Stable") == .warp)
        #expect(TerminalAdapter(bundleIdentifier: "io.appmakes.otty") == .otty)
        #expect(TerminalAdapter(bundleIdentifier: "example.terminal") == nil)

        var settings = OpenWithPreferences()
        settings.add(terminal)
        settings.applications[0].terminalOpenMode = .newWindow
        var refreshed = terminal
        refreshed.bookmark = Data([9])
        settings.add(refreshed)
        #expect(settings.applications[0].terminalOpenMode == .newWindow)
        let restored = try JSONDecoder().decode(OpenWithPreferences.self, from: JSONEncoder().encode(settings))
        #expect(restored == settings)

        var legacy = try JSONSerialization.jsonObject(with: JSONEncoder().encode(terminal)) as! [String: Any]
        legacy.removeValue(forKey: "terminalOpenMode")
        let old = try JSONDecoder().decode(OpenWithApplication.self,
            from: JSONSerialization.data(withJSONObject: legacy))
        #expect(old.terminalOpenMode == .applicationDefault)

        let preferences = preferences([terminal])
        #expect(OpenWithPolicy.availableApplications(target: .directory(root), preferences: preferences) == [terminal])
        #expect(OpenWithPolicy.availableApplications(target: .directory(URL(fileURLWithPath: "/Users/example/Outside")),
            preferences: preferences).isEmpty)
        #expect(OpenWithTargetPolicy.target(directory: root, selection: [], isContainer: true,
            selectedIsOrdinaryDirectory: false) == .directory(root))
        let folder = root.appendingPathComponent("Folder", isDirectory: true)
        #expect(OpenWithTargetPolicy.target(directory: folder, selection: [folder], isContainer: false,
            selectedIsOrdinaryDirectory: true) == .directory(folder))
        #expect(OpenWithTargetPolicy.target(directory: root, selection: [folder], isContainer: false,
            selectedIsOrdinaryDirectory: false) == .selection([folder]))
        #expect(OpenWithTargetPolicy.target(directory: root, selection: [], isContainer: false,
            selectedIsOrdinaryDirectory: false) == nil)
        #expect(terminal.menuTitle(target: .directory(root), language: .english).contains("New Tab"))
        #expect(terminal.menuTitle(target: .selection([folder]), language: .english) ==
            terminal.menuTitle(language: .english))
    }

    @Test("Ghostty and Otty use their bundle identities and supported directory modes")
    func terminalCapabilities() throws {
        for (identifier, adapter) in [("com.mitchellh.ghostty", TerminalAdapter.ghostty),
                                      ("io.appmakes.otty", .otty)] {
            let terminal = OpenWithApplication(name: "Custom name", bundleIdentifier: identifier,
                url: URL(fileURLWithPath: "/Applications/Test.app"), bookmark: Data([1]))
            #expect(TerminalAdapter(bundleIdentifier: terminal.bundleIdentifier) == adapter)
            #expect(terminal.terminalOpenMode == .newTab)
            #expect(adapter.supports(.applicationDefault))
            #expect(adapter.supports(.newTab))
            #expect(adapter.supports(.newWindow) == (adapter == .ghostty))
            #expect(terminal.menuTitle(target: .directory(root), language: .chinese).contains("新标签页"))
            #expect(terminal.menuTitle(target: .selection([root]), language: .chinese) == terminal.menuTitle(language: .chinese))

            var legacy = try JSONSerialization.jsonObject(with: JSONEncoder().encode(terminal)) as! [String: Any]
            legacy.removeValue(forKey: "terminalOpenMode")
            let restored = try JSONDecoder().decode(OpenWithApplication.self,
                from: JSONSerialization.data(withJSONObject: legacy))
            #expect(restored.terminalOpenMode == .applicationDefault)
        }
        #expect(TerminalAdapter(bundleIdentifier: "io.appmakes.other") == nil)
        let lookalike = OpenWithApplication(name: "Otty", bundleIdentifier: "example.otty",
            url: URL(fileURLWithPath: "/Applications/Otty.app"), bookmark: Data([1]))
        #expect(lookalike.terminalOpenMode == .applicationDefault)
    }

    @Test("directory ticket keeps target and requested mode, expires and cannot replay")
    func directoryTransport() throws {
        let storage = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: storage) }
        let store = FileOperationTicketStore(directory: storage)
        let request = FileOperationRequest.openDirectory(application: app().reference,
            directory: root.appendingPathComponent("空格 # % ?", isDirectory: true), mode: .newWindow)
        let now = Date()
        let url = try store.enqueue(request, now: now)
        #expect(try store.consume(url, now: now) == request)
        #expect(try store.consume(url, now: now) == nil)
        let expired = try store.enqueue(request, now: now)
        #expect(try store.consume(expired, now: now.addingTimeInterval(61)) == nil)
    }
}
