import Foundation
import Testing
@testable import FileMintCore

@Suite("Native Finder path bar")
struct FinderPathBarTests {
    private let root = URL(fileURLWithPath: "/Users/example/Work", isDirectory: true)

    private var enabled: FileMintPreferences {
        var settings = FileMintPreferences.default
        settings.monitoredFolderURLs = [root]
        settings.fileTools.isEnabled = true
        for tool in FileTool.allCases { settings.fileTools.setEnabled(tool == .finderPathBar, for: tool) }
        return settings
    }

    @Test("the path bar defaults off independently of hidden files and retains its settings")
    func preferences() throws {
        #expect(!FileToolsPreferences().finderPathBar)
        for json in [
            #"{"isEnabled":true,"fileVisibility":true,"mainMenuTools":["fileVisibility"]}"#,
            #"{"isEnabled":true,"fileVisibility":true,"finderPathBar":"yes","mainMenuTools":["fileVisibility"]}"#
        ] {
            let tools = try JSONDecoder().decode(FileToolsPreferences.self, from: Data(json.utf8))
            #expect(!tools.isToolEnabled(.finderPathBar))
            #expect(tools.allows(.fileVisibility) && tools.mainMenuTools == [.fileVisibility])
        }
        let slot = FileTool.finderPathBar.menuIconSlot
        #expect(slot == .finderPathBar && slot.defaultSymbolName == "rectangle.split.3x1")
        #expect(FileMintStrings.text(FileTool.finderPathBar.title, language: .english) == "Show/Hide Path Bar")
        #expect(FileMintStrings.text(FileTool.finderPathBar.title, language: .chinese) == "显示/隐藏路径栏")
        let icon = try #require(MenuIconCustomization(symbolName: "folder", primaryHex: "#113355", secondaryHex: "#664422"))
        var settings = enabled
        settings.fileTools.mainMenuTools = [.finderPathBar]
        settings.fileTools.isEnabled = false
        settings.menuIcons[slot.rawValue] = icon
        let restored = try FileMintPreferencesStore.decode(JSONEncoder().encode(settings))
        #expect(!restored.fileTools.allows(.finderPathBar) && restored.fileTools.finderPathBar)
        #expect(!restored.fileTools.fileVisibility && restored.fileTools.mainMenuTools == [.finderPathBar])
        #expect(restored.menuIcons["finderPathBar"] == icon && restored.menuIcons["fileVisibility"] == nil)
    }

    @Test("background and item menus capture the window folder once without carrying selected items")
    func capture() {
        let file = root.appendingPathComponent("report.txt", isDirectory: false)
        let folder = root.appendingPathComponent("Notes", isDirectory: true)
        let stale = URL(fileURLWithPath: "/elsewhere/stale.txt", isDirectory: false)
        let settings = enabled
        let expected = FileMenuAction(directory: root, tool: .finderPathBar, target: .directory(root))
        for (directory, items, background) in [(root, [stale], true), (root, [file], false),
                                                (folder, [folder], false), (folder, [file, folder], false)] {
            let actions = FileToolsPolicy.menuActions(directory: directory, selection: items, isItemMenu: !background,
                                                     isContainer: background, preferences: settings)
            #expect(actions == [expected])
            #expect(actions.first?.selection.isEmpty == true)
        }
        #expect(FileToolsPolicy.availableTools(selection: [file], isItemMenu: true, preferences: settings).isEmpty)
        #expect(FileToolsPolicy.clipboardText(for: .finderPathBar, target: .directory(root)) == nil)
    }

    @Test("unrelated, mixed, empty, unscoped and nonlocal selections cannot redirect a window action")
    func rejectMismatches() throws {
        let settings = enabled
        let folder = root.appendingPathComponent("Folder", isDirectory: true)
        let file = root.appendingPathComponent("report.txt", isDirectory: false)
        let nested = folder.appendingPathComponent("child.txt", isDirectory: false)
        let remote = try #require(URL(string: "file://server/Users/example/Work/other.txt"))
        let outside = URL(fileURLWithPath: "/Users/example/Work-old", isDirectory: true)
        for (directory, items) in [(root, []), (root, [nested]), (folder, [file]), (root, [file, nested]),
                                   (root, [file, remote]), (root, [root]), (outside, [file])] {
            #expect(FileToolsPolicy.menuActions(directory: directory, selection: items, isItemMenu: true,
                                                isContainer: false, preferences: settings).isEmpty)
        }
        #expect(FileToolsPolicy.menuActions(directory: root, selection: [file], isItemMenu: false,
                                            isContainer: false, preferences: settings).isEmpty)
        for directory in [outside, remote.deletingLastPathComponent()] {
            #expect(!FileToolsPolicy.allowsFinderPathBarToggle(in: directory, preferences: settings))
            #expect(FileToolsPolicy.menuActions(directory: directory, selection: [], isItemMenu: false,
                                                isContainer: true, preferences: settings).isEmpty)
        }
    }

    @Test("placement and admission use current switches and scope")
    func placement() {
        var settings = enabled
        func layout() -> FileToolsMenuLayout {
            let actions = FileToolsPolicy.menuActions(directory: root, selection: [], isItemMenu: false,
                                                     isContainer: true, preferences: settings)
            return FileToolsMenuLayout(tools: actions.compactMap(\.tool), hasMoveDestination: false,
                                       preferences: settings.fileTools)
        }
        #expect(layout().main.isEmpty && layout().submenu == [.finderPathBar])
        settings.fileTools.mainMenuTools.insert(.finderPathBar)
        #expect(layout().main == [.finderPathBar] && !layout().showsSubmenu)
        settings.fileTools.setEnabled(false, for: .finderPathBar)
        #expect(layout().main.isEmpty && !layout().showsSubmenu)
        #expect(!FileToolsPolicy.allowsFinderPathBarToggle(in: root, preferences: settings))
        settings.fileTools.setEnabled(true, for: .finderPathBar)
        settings.fileTools.isEnabled = false
        #expect(!FileToolsPolicy.allowsFinderPathBarToggle(in: root, preferences: settings))
        settings.fileTools.isEnabled = true
        #expect(layout().main == [.finderPathBar])
        settings.monitoredFolderURLs = []
        #expect(!FileToolsPolicy.allowsFinderPathBarToggle(in: root, preferences: settings))
    }

    @Test("Finder file URLs match the exact captured path and decode escaped text only once")
    func finderURL() {
        for value in ["file:///Users/example/Work/", "file://localhost/Users/example/Work", "file:/Users/example/Work"] {
            #expect(FileToolsPolicy.finderPathBarTarget(value, matches: root))
        }
        let folder = root.appendingPathComponent("文稿 #1 %2F", isDirectory: true)
        #expect(FileToolsPolicy.finderPathBarTarget("file:///Users/example/Work/%E6%96%87%E7%A8%BF%20%231%20%252F/", matches: folder))
        #expect(FileToolsPolicy.finderPathBarTarget("file:///", matches: URL(fileURLWithPath: "/", isDirectory: true)))
        let composed = root.appendingPathComponent("café", isDirectory: true)
        #expect(FileToolsPolicy.finderPathBarTarget("file:///Users/example/Work/cafe%CC%81/", matches: composed))
    }

    @Test("malformed URLs and alternative interpretations never match the menu folder")
    func invalidFinderURL() {
        for value in [
            "/Users/example/Work", "https://localhost/Users/example/Work", "file://server/Users/example/Work",
            "file://user@localhost/Users/example/Work", "file://localhost:42/Users/example/Work",
            "file:///Users/example/Work?x=1", "file:///Users/example/Work#part", "file:////Users/example/Work",
            "file:///Users/example%2FWork", "file:///Users%2fexample/Work", "file:///Users/example/Work%00",
            "file:///Users/example/./Work", "file:///Users/example/A/%2e%2e/Work", "file:///Users/example/Work/child",
            "file:///Users/example/Work-old", "file:///Users/example/work", "file:///Users/example/Work//"
        ] {
            #expect(!FileToolsPolicy.finderPathBarTarget(value, matches: root))
        }
        for value in ["file://server/Users/example/Work", "file:///Users/example/Work?query",
                      "file:///Users/example/Other/../Work", "file:///Users/example%2FWork"] {
            let directory = URL(string: value)!
            #expect(!FileToolsPolicy.finderPathBarTarget(value, matches: directory))
            #expect(!FileToolsPolicy.allowsFinderPathBarToggle(in: directory, preferences: enabled))
        }
    }

    @Test("a private one-use ticket binds the Finder process, window, folder and volume to its own route")
    func tickets() throws {
        let storage = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: storage) }
        let store = FileOperationTicketStore(directory: storage)
        let mount = URL(fileURLWithPath: "/Volumes/Work", isDirectory: true)
        let volume = try #require(FinderExternalVolume(root: mount, uuid: UUID(), device: "disk42s1", isInternal: false,
                                                      isNetwork: false, connection: "USB"))
        let request = FileOperationRequest.toggleFinderPathBar(directory: mount, processID: 274, windowNumber: 89)
        let now = Date()
        let url = try store.enqueue(request, now: now, finderVolumes: [volume])
        #expect(url.host == "toggle-finder-path-bar" && FileOperationTicketStore.handlesRoute(url))
        #expect(FileOperationTicketStore.isToggleFinderPathBarURL(url) && !FileOperationTicketStore.isToggleHiddenFilesURL(url))
        #expect(!url.absoluteString.contains("Volumes"))
        let ticket = try #require(try store.consumeTicket(url, now: now))
        #expect(ticket.request == request && ticket.finderVolumes == [volume])
        #expect(try store.consume(url, now: now) == nil)
        let expired = try store.enqueue(request, now: now)
        #expect(try store.consume(expired, now: now.addingTimeInterval(61)) == nil)
        #expect(try store.consume(expired, now: now) == nil)
        let wrong = try store.enqueue(request, now: now)
        var parts = try #require(URLComponents(url: wrong, resolvingAgainstBaseURL: false))
        parts.host = "toggle-hidden-files"
        let disguised = try #require(parts.url)
        #expect(!FileOperationTicketStore.isToggleFinderPathBarURL(disguised))
        #expect(try store.consume(disguised, now: now) == nil)
        #expect(try store.consume(wrong, now: now) == nil)
        let direct = try #require(URL(string: "filemint://toggle-finder-path-bar?folder=/Volumes/Work"))
        #expect(!FileOperationTicketStore.isToggleFinderPathBarURL(direct))
        #expect(try store.consume(direct, now: now) == nil)
    }
}
