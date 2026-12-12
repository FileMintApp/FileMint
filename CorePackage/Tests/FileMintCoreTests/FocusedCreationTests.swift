@testable import FileMintCore
import Darwin
import Foundation
import Testing

@Suite("Focused creation")
struct FocusedCreationTests {
    @Test("background menus preserve the container even when directory metadata is unavailable")
    func backgroundMenuDestination() {
        let desktop = URL(fileURLWithPath: "/Users/test/Desktop", isDirectory: true)
        let downloads = URL(fileURLWithPath: "/Users/test/Downloads", isDirectory: true)
        for target in [desktop, downloads, downloads.appendingPathComponent("中文", isDirectory: true)] {
            #expect(FileMenuDestination.directory(target: target, isContainer: true,
                targetIsDirectory: false, monitoredFolders: [desktop, downloads]) == target)
        }
    }

    @Test("missing or out-of-scope menu targets never guess a destination")
    func missingMenuDestination() {
        let desktop = URL(fileURLWithPath: "/Users/test/Desktop", isDirectory: true)
        for isContainer in [true, false] {
            #expect(FileMenuDestination.directory(target: nil, isContainer: isContainer,
                targetIsDirectory: false, monitoredFolders: [desktop]) == nil)
        }
        for folders in [[], [URL(fileURLWithPath: "/Users/test/Desk", isDirectory: true)]] {
            #expect(FileMenuDestination.directory(target: desktop, isContainer: true,
                targetIsDirectory: false, monitoredFolders: folders) == nil)
        }
        #expect(FileMenuDestination.directory(target: URL(string: "https://example.com"), isContainer: true,
            targetIsDirectory: false, monitoredFolders: [desktop]) == nil)
        let file = desktop.appendingPathComponent("note.txt")
        #expect(FileMenuDestination.directory(target: file, isContainer: false,
            targetIsDirectory: false, monitoredFolders: [desktop]) == desktop)
    }

    @Test("observing the parent of protected folders does not expand menu scope")
    func protectedFolderObservation() {
        let home = URL(fileURLWithPath: "/Users/test", isDirectory: true)
        let desktop = home.appendingPathComponent("Desktop", isDirectory: true)
        let documents = home.appendingPathComponent("Documents", isDirectory: true)
        let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
        let pictures = home.appendingPathComponent("Pictures", isDirectory: true)
        let folders = [desktop, documents, downloads]
        #expect(FolderScope.observationRoots(for: folders, home: home) == Set(folders + [home]))
        #expect(FolderScope.observationRoots(for: [downloads], home: home) == [downloads])
        #expect(FolderScope.observationRoots(for: [], home: home).isEmpty)
        #expect(FolderScope.observationRoots(for: [desktop], home: home) == [desktop, home])
        #expect(FileMenuDestination.directory(target: documents, isContainer: true,
            targetIsDirectory: false, monitoredFolders: [desktop]) == nil)
        for target in [home, pictures, home.appendingPathComponent("Documents 2", isDirectory: true)] {
            #expect(!FolderScope.contains(target, in: folders))
            #expect(FileMenuDestination.directory(target: target, isContainer: true,
                targetIsDirectory: false, monitoredFolders: folders) == nil)
        }
        #expect(FolderScope.contains(documents.appendingPathComponent("Work", isDirectory: true), in: folders))
        #expect(!FolderScope.contains(documents, in: [URL(string: "https://example.com/")!]))
    }

    @Test("execution scope rejects symlinked parent escapes but allows the link itself")
    func resolvedFolderScope() throws {
        let root = try workspace()
        defer { try? FileManager.default.removeItem(at: root) }
        let allowed = root.appendingPathComponent("allowed", isDirectory: true)
        let outside = root.appendingPathComponent("outside", isDirectory: true)
        try FileManager.default.createDirectory(at: allowed, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        let link = allowed.appendingPathComponent("escape", isDirectory: true)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: outside)
        let escapedFile = link.appendingPathComponent("file.txt")
        try Data("keep".utf8).write(to: outside.appendingPathComponent("file.txt"))

        #expect(FolderScope.contains(escapedFile, in: [allowed]))
        #expect(!FolderScope.containsResolvedDirectory(link, in: [allowed]))
        #expect(!FolderScope.containsResolvedItem(escapedFile, in: [allowed]))
        #expect(FolderScope.containsResolvedItem(link, in: [allowed]))

        var preferences = FileMintPreferences.default
        preferences.monitoredFolderURLs = [allowed]
        let store = QuickCreationTicketStore(directory: root.appendingPathComponent("requests"))
        let ticket = try store.enqueue(directory: link, templateID: "plain-text")
        #expect(try store.consume(ticket, preferences: preferences) == nil)
        let template = TemplateCatalog.builtInTemplates[0]
        #expect(throws: FileMintError.self) {
            try FileCreationService().createFile(.init(destinationDirectory: link, template: template, finderRoots: [allowed]))
        }
        #expect(!FileManager.default.fileExists(atPath: outside.appendingPathComponent(template.suggestedFileName).path))
        let explicit = try FileCreationService().createFile(.init(destinationDirectory: link, template: template))
        #expect(FileManager.default.fileExists(atPath: explicit.createdURL.path))
    }

    @Test("a staging failure keeps a newly arrived user directory at the intended name")
    func failedStagingPreservesDestinationEntry() throws {
        let root = try workspace()
        defer { try? FileManager.default.removeItem(at: root) }
        let target = root.appendingPathComponent("report.txt")
        let child = target.appendingPathComponent("owned-by-user")
        #expect(throws: CocoaError.self) {
            try PinnedCreationWriter.create(in: root, expected: nil, name: "report.txt", fileExtension: "txt",
                collision: .replace, kind: .text, contentDependsOnName: false) { _ in
                    try FileManager.default.createDirectory(at: target, withIntermediateDirectories: false)
                    try Data("keep".utf8).write(to: child)
                    throw CocoaError(.fileWriteOutOfSpace)
                }
        }
        #expect(try Data(contentsOf: child) == Data("keep".utf8))
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path) == ["report.txt"])
    }

    @Test("collision retries stage fixed bytes once and preserve compound template suffixes")
    func compoundSuffixCollision() throws {
        let root = try workspace()
        defer { try? FileManager.default.removeItem(at: root) }
        for name in ["types.d.ts", "types 2.d.ts"] {
            try Data("original".utf8).write(to: root.appendingPathComponent(name))
        }
        let template = FileTemplate(id: "declaration", displayName: "Declaration", suggestedFileName: "types.d.ts",
            group: "Custom", content: "{{fileName}}", rank: 0, fileExtension: "d.ts")
        let declaration = try FileCreationService().createFile(.init(destinationDirectory: root, template: template))
        #expect(declaration.createdURL.lastPathComponent == "types 3.d.ts")
        #expect(try String(contentsOf: declaration.createdURL, encoding: .utf8) == "types 3.d.ts")
        #expect(FilenamePolicy.fileName("types.d.ts", applyingFileExtension: "ts", replacingFileExtension: "d.ts") == "types.ts")

        try Data("original".utf8).write(to: root.appendingPathComponent("Document.docx"))
        var renders = 0
        let bytes = Data("fixed bytes".utf8)
        let result = try PinnedCreationWriter.create(in: root, expected: .capture(root),
            name: "Document.docx", fileExtension: "docx", collision: .increment, kind: .officeDocument,
            contentDependsOnName: false) { _ in renders += 1; return bytes }
        #expect(renders == 1)
        #expect(result.createdURL.lastPathComponent == "Document 2.docx")
        #expect(try Data(contentsOf: result.createdURL) == bytes)
    }

    @Test("a desktop background action creates in Desktop through the existing single-use ticket flow")
    func desktopMenuCreation() throws {
        let parent = try workspace()
        defer { try? FileManager.default.removeItem(at: parent) }
        let desktop = parent.appendingPathComponent("Desktop", isDirectory: true)
        try FileManager.default.createDirectory(at: desktop, withIntermediateDirectories: true)
        var preferences = FileMintPreferences.default
        preferences.monitoredFolderURLs = [desktop]
        let destination = try #require(FileMenuDestination.directory(target: desktop, isContainer: true,
            targetIsDirectory: false, monitoredFolders: preferences.monitoredFolderURLs))
        let store = QuickCreationTicketStore(directory: parent.appendingPathComponent("requests"))
        let template = TemplateCatalog.builtInTemplates[0]
        let route = try store.enqueue(directory: destination, templateID: template.id)
        let ticket = try #require(try store.consume(route, preferences: preferences))
        let result = try FileCreationService().createFile(.init(destinationDirectory: ticket.directory, template: template,
                                                               finderRoots: preferences.monitoredFolderURLs))
        #expect(result.createdURL.deletingLastPathComponent() == desktop)
        #expect(FileManager.default.fileExists(atPath: result.createdURL.path))
        #expect(try store.consume(route, preferences: preferences) == nil)
        #expect(!FileManager.default.fileExists(atPath: parent.appendingPathComponent(template.suggestedFileName).path))
    }

    private func workspace() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("FileMint-\(UUID())")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test("template expansion preserves Unicode and never expands substituted filenames")
    func templateExpansionIsSinglePass() throws {
        var template = TemplateCatalog.builtInTemplates[0]
        template.content = "\u{FEFF}中文 👩🏽‍💻 e\u{301}\r\n{{fileName}}{{year}} / {{date}} / {{isoDate}} / {{unknown}} / {{year}\n尾 🌱"
        let value = try TemplateRenderer.render(template, context: .init(
            fileName: "资料-{{year}}-{{fileName}}.md", createdAt: Date(timeIntervalSince1970: 1_704_067_200)))
        let expected = "\u{FEFF}中文 👩🏽‍💻 e\u{301}\r\n资料-{{year}}-{{fileName}}.md2024 / 2024-01-01 / 2024-01-01T00:00:00Z / {{unknown}} / {{year}\n尾 🌱"
        #expect(Data(value.utf8) == Data(expected.utf8))
    }

    @Test("large templates preserve every growing replacement and surrounding text")
    func largeRepeatedTemplateTokens() throws {
        let count = 160_000
        let fileName = "A much longer file name to exercise string growth.txt"
        var template = TemplateCatalog.builtInTemplates[0]
        template.content = "开始\n" + String(repeating: "{{fileName}} ", count: count) + "\n结束"
        let value = try TemplateRenderer.render(template, context: .init(
            fileName: fileName, createdAt: Date(timeIntervalSince1970: 1_704_067_200)))
        let expected = "开始\n" + String(repeating: fileName + " ", count: count) + "\n结束"
        #expect(value == expected)
    }

    @Test("template expansion limits the complete UTF-8 result and never publishes a truncated file")
    func templateExpansionBudget() throws {
        let folder = try workspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        let fileName = String(repeating: "文", count: 83) + ".txt"
        var template = TemplateCatalog.builtInTemplates[0]
        template.suggestedFileName = fileName
        template.content = String(repeating: "{{fileName}}", count: 140_000)
        let excerpt = try TemplateRenderer.excerpt(template)
        #expect(excerpt.utf8.count <= 4_096 && excerpt.hasPrefix(fileName))
        #expect(String(repeating: fileName, count: 17).hasPrefix(excerpt))
        #expect(throws: TemplateRenderError.tooLarge) {
            try FileCreationService().createFile(.init(destinationDirectory: folder, template: template))
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
        let literal = try CreationContentResolver.text(template: template, fileName: fileName, mode: .verbatim, capturedAt: .now)
        #expect(literal == template.content)
        template.content = String(repeating: "a", count: 4_095) + "😀" + "{{year}}"
        #expect(try TemplateRenderer.excerpt(template) == String(repeating: "a", count: 4_095))
    }

    @Test("pasted text is byte-for-byte literal, including placeholders and CRLF")
    func literalContent() throws {
        let folder = try workspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        var template = TemplateCatalog.builtInTemplates[0]
        template.content = "  中文 🌱\r\n{{fileName}} {{year}}\n\t"
        let result = try FileCreationService().createFile(.init(
            destinationDirectory: folder, template: template, contentMode: .verbatim
        ))
        #expect(try Data(contentsOf: result.createdURL) == Data(template.content.utf8))
    }

    @Test("simultaneous requests never overwrite and all receive unique names")
    func concurrentCreation() async throws {
        let folder = try workspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        let urls = try await withThrowingTaskGroup(of: URL.self) { group in
            for index in 0..<40 {
                group.addTask {
                    var template = TemplateCatalog.builtInTemplates[0]
                    template.content = "payload-\(index)"
                    return try FileCreationService().createFile(.init(
                        destinationDirectory: folder, template: template
                    )).createdURL
                }
            }
            var results: [URL] = []
            for try await url in group { results.append(url) }
            return results
        }
        #expect(Set(urls).count == 40)
        let contents = try Set(urls.map { try String(contentsOf: $0, encoding: .utf8) })
        #expect(contents == Set((0..<40).map { "payload-\($0)" }))
    }

    @Test("dangling symlinks and existing directories occupy their names")
    func occupiedNames() throws {
        let folder = try workspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        let target = folder.appendingPathComponent("missing.txt")
        try FileManager.default.createSymbolicLink(at: folder.appendingPathComponent("Untitled.txt"), withDestinationURL: target)
        let template = TemplateCatalog.builtInTemplates[0]
        let result = try FileCreationService().createFile(.init(destinationDirectory: folder, template: template))
        #expect(result.createdURL.lastPathComponent == "Untitled 2.txt")
        #expect(!FileManager.default.fileExists(atPath: target.path))
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("directory.txt"), withIntermediateDirectories: true)
        #expect(throws: FileMintError.self) {
            try FileCreationService().createFile(.init(destinationDirectory: folder, template: template,
                requestedFileName: "directory.txt", collisionStrategy: .replace))
        }
    }

    @Test("a confirmed replacement replaces the link, never its target")
    func replaceSymlink() throws {
        let folder = try workspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        let target = folder.appendingPathComponent("original.txt")
        try Data("keep".utf8).write(to: target)
        let link = folder.appendingPathComponent("Untitled.txt")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
        let service = FileCreationService()
        var request = FileCreationRequest(destinationDirectory: folder,
            template: TemplateCatalog.builtInTemplates[0], collisionStrategy: .fail)
        do {
            _ = try service.createFile(request)
            Issue.record("Expected a confirmation for the existing link")
            return
        } catch FileMintError.fileAlreadyExists(_, let replacement?) {
            request.replacement = replacement
        }
        request.collisionStrategy = .replace
        _ = try service.createFile(request)
        #expect(try String(contentsOf: target, encoding: .utf8) == "keep")
        #expect(try String(contentsOf: link, encoding: .utf8) == "")
    }

    @Test("replacement consent cannot overwrite a different object at the same name")
    func changedReplacement() throws {
        let folder = try workspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        let target = folder.appendingPathComponent("note.txt")
        let original = folder.appendingPathComponent("original.txt")
        let manager = FileManager.default
        let service = FileCreationService()
        try Data("original".utf8).write(to: target)
        var request = FileCreationRequest(destinationDirectory: folder, template: TemplateCatalog.builtInTemplates[0],
                                          requestedFileName: target.lastPathComponent, collisionStrategy: .fail)
        let confirmation: FileReplacementTarget
        do {
            _ = try service.createFile(request)
            Issue.record("Expected a collision")
            return
        } catch FileMintError.fileAlreadyExists(_, let replacement?) {
            confirmation = replacement
        }
        try manager.moveItem(at: target, to: original)
        try Data("new entry".utf8).write(to: target)
        request.collisionStrategy = .replace
        request.replacement = confirmation
        do {
            _ = try service.createFile(request)
            Issue.record("Replaced an entry the user did not confirm")
        } catch FileMintError.replacementChanged {}
        #expect(try String(contentsOf: target, encoding: .utf8) == "new entry")
        #expect(try String(contentsOf: original, encoding: .utf8) == "original")
        #expect(try Set(manager.contentsOfDirectory(atPath: folder.path)) == ["note.txt", "original.txt"])
    }

    @Test("replacement consent becomes stale on in-place edits", arguments: [true, false])
    func editedReplacement(append: Bool) throws {
        let folder = try workspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        let target = folder.appendingPathComponent("note.txt")
        try Data("before".utf8).write(to: target)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_000)], ofItemAtPath: target.path)
        var request = FileCreationRequest(destinationDirectory: folder, template: TemplateCatalog.builtInTemplates[0],
                                          requestedFileName: target.lastPathComponent, collisionStrategy: .fail)
        let service = FileCreationService()
        do {
            _ = try service.createFile(request)
            Issue.record("Expected a collision")
            return
        } catch FileMintError.fileAlreadyExists(_, let confirmation?) {
            request.replacement = confirmation
        }
        let editor = try FileHandle(forWritingTo: target)
        if append { try editor.seekToEnd() }
        try editor.write(contentsOf: Data("edited".utf8))
        try editor.close()
        request.collisionStrategy = .replace
        do {
            _ = try service.createFile(request)
            Issue.record("An in-place edit must require renewed consent")
        } catch FileMintError.replacementChanged {}
        #expect(try Data(contentsOf: target) == Data((append ? "beforeedited" : "edited").utf8))
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["note.txt"])
    }

    @Test("an edit through an open descriptor after claiming is restored exclusively")
    func changedClaim() throws {
        let folder = try workspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        let staging = folder.appendingPathComponent("private")
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: false)
        let target = folder.appendingPathComponent("note.txt")
        try Data("before".utf8).write(to: target)
        try Data("draft".utf8).write(to: staging.appendingPathComponent("output"))
        let editor = try FileHandle(forWritingTo: target)
        defer { try? editor.close() }
        let parent = open(folder.path, O_SEARCH), stage = open(staging.path, O_SEARCH)
        defer { close(parent); close(stage) }
        let version = try #require(try ReplacementVersion.at(target.lastPathComponent, in: parent))
        do {
            try PinnedCreationWriter.replace(version, at: target.lastPathComponent, parent: parent, stage: stage,
                                              stageURL: staging) {
                if try ReplacementVersion.at("previous", in: stage) != nil {
                    try editor.seekToEnd()
                    try editor.write(contentsOf: Data("-edited".utf8))
                }
            }
            Issue.record("Changed claim was discarded")
        } catch FileMintError.replacementChanged {}
        #expect(try Data(contentsOf: target) == Data("before-edited".utf8))
        #expect(try FileManager.default.contentsOfDirectory(atPath: staging.path) == ["output"])
    }

    @Test("a name that changes during staging is preserved even after confirmation")
    func replacementChangesWhileWriting() throws {
        let folder = try workspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        let target = folder.appendingPathComponent("note.txt")
        let original = folder.appendingPathComponent("original.txt")
        let manager = FileManager.default
        try Data("original".utf8).write(to: target)
        do {
            _ = try PinnedCreationWriter.create(in: folder, expected: nil, name: target.lastPathComponent,
                fileExtension: "txt", collision: .replace, kind: .text, contentDependsOnName: false) { _ in
                    try manager.moveItem(at: target, to: original)
                    try Data("new entry".utf8).write(to: target)
                    return Data("draft".utf8)
                }
            Issue.record("Overwrote a replacement after staging")
        } catch FileMintError.replacementChanged {}
        #expect(try String(contentsOf: target, encoding: .utf8) == "new entry")
        #expect(try String(contentsOf: original, encoding: .utf8) == "original")
        #expect(try Set(manager.contentsOfDirectory(atPath: folder.path)) == ["note.txt", "original.txt"])
    }

    @Test("path traversal and control characters cannot become file paths")
    func validNames() {
        for name in [".", "..", "\u{0}", "a\nb", "a\\b"] {
            let safe = FilenamePolicy.sanitizedFileName(name)
            #expect(safe != "." && safe != "..")
            #expect(!safe.contains("\u{0}") && !safe.contains("\n") && !safe.contains("\\"))
        }
        for suffix in ["", ".", "..", "a..b", "txt.", "x\u{0}", "a/b", "a:b", "a\\b", "x\ny"] {
            #expect(FilenamePolicy.normalizedFileExtension(suffix) == nil)
        }
        #expect(FilenamePolicy.fileName("types.d.ts", applyingFileExtension: "md", replacingFileExtension: "d.ts") == "types.md")
    }

    @Test("quick tickets are single-use, expire, and cannot target unconfigured folders")
    func quickTickets() throws {
        let folder = try workspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = QuickCreationTicketStore(directory: folder.appendingPathComponent("requests"))
        var prefs = FileMintPreferences.default
        prefs.monitoredFolderURLs = [folder]
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let good = try store.enqueue(directory: folder, templateID: "plain-text", now: now)
        #expect(try store.consume(good, preferences: prefs, now: now)?.directory == folder)
        #expect(try store.consume(good, preferences: prefs, now: now) == nil)
        let expired = try store.enqueue(directory: folder, templateID: "plain-text", now: now)
        #expect(try store.consume(expired, preferences: prefs, now: now.addingTimeInterval(61)) == nil)
        let outside = try store.enqueue(directory: folder.deletingLastPathComponent(), templateID: "plain-text", now: now)
        #expect(try store.consume(outside, preferences: prefs, now: now) == nil)
        #expect(try store.consume(URL(string: "filemint://quick?id=../preferences")!, preferences: prefs, now: now) == nil)
    }

    @Test("quick routes never consume directories or symlinked requests")
    func malformedTicketFiles() throws {
        let folder = try workspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = QuickCreationTicketStore(directory: folder)
        let id = UUID().uuidString
        let path = folder.appendingPathComponent("\(id).json")
        let route = URL(string: "filemint://quick?id=\(id)")!
        try FileManager.default.createDirectory(at: path, withIntermediateDirectories: false)
        #expect(try store.consume(route, preferences: .default) == nil)
        #expect(FileManager.default.fileExists(atPath: path.path))
        try FileManager.default.removeItem(at: path)
        let destination = folder.appendingPathComponent("keep.json")
        try Data("keep".utf8).write(to: destination)
        try FileManager.default.createSymbolicLink(at: path, withDestinationURL: destination)
        #expect(try store.consume(route, preferences: .default) == nil)
        #expect(try Data(contentsOf: destination) == Data("keep".utf8))
    }

    @Test("Finder action tags keep their original destination across later menus")
    func menuActionSnapshots() throws {
        let a = FileMenuAction(directory: URL(fileURLWithPath: "/tmp/a"), templateID: "json")
        let b = FileMenuAction(directory: URL(fileURLWithPath: "/tmp/b"), templateID: "plain-text")
        var registry = FileMenuActionRegistry(retainingMenus: 2)
        let aTag = registry.register([a])[0]
        let bTag = registry.register([b])[0]
        #expect(registry.takeAction(for: aTag) == a)
        #expect(registry.takeAction(for: aTag) == nil)
        #expect(registry.takeAction(for: bTag) == b)
        let stale = registry.register([a])[0]
        _ = registry.register([b]); _ = registry.register([b])
        #expect(registry.takeAction(for: stale) == nil)
    }

    @Test("reopening the Finder menu after creation keeps creating distinct files")
    func repeatedMenuCreation() throws {
        let folder = try workspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = QuickCreationTicketStore(directory: folder.appendingPathComponent("requests"))
        var preferences = FileMintPreferences.default
        preferences.monitoredFolderURLs = [folder]
        let template = try #require(TemplateCatalog.template(withID: "plain-text", in: preferences.templates))
        var registry = FileMenuActionRegistry(retainingMenus: 2)

        for attempt in 1...5 {
            let tags = registry.register([FileMenuAction(directory: folder, templateID: template.id)])
            let selectedAction = registry.takeAction(for: tags[0])
            let action = try #require(selectedAction)
            let route = try store.enqueue(directory: action.directory, templateID: try #require(action.templateID))
            let ticket = try #require(try store.consume(route, preferences: preferences))
            let created = try FileCreationService().createFile(.init(
                destinationDirectory: ticket.directory, template: template))
            #expect(created.createdURL.lastPathComponent == (attempt == 1 ? "Untitled.txt" : "Untitled \(attempt).txt"))
            #expect(try Data(contentsOf: created.createdURL).isEmpty)
            #expect(registry.takeAction(for: tags[0]) == nil)
            #expect(try store.consume(route, preferences: preferences) == nil)
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.appendingPathComponent("requests").path).isEmpty)
    }

    @Test("Finder routes preserve Unicode locations and cannot contain write instructions")
    func route() throws {
        let directory = URL(fileURLWithPath: "/tmp/工作 & notes #1", isDirectory: true)
        let route = try #require(CreationRoute.url(for: directory))
        #expect(CreationRoute.directory(from: route)?.path == directory.path)
        #expect(CreationRoute.directory(from: URL(string: "filemint://new?directory=/tmp&content=bad")!) == nil)
        #expect(CreationRoute.directory(from: URL(string: "filemint://new?directory=relative")!) == nil)
        #expect(CreationRoute.directory(from: URL(string: "https://new?directory=/tmp")!) == nil)
    }

    @Test("a user-entered demo.js is saved with exactly that name and extension")
    func explicitFilename() throws {
        let folder = try workspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        let suffix = try #require(FilenamePolicy.inferredFileExtension(from: "demo.js"))
        #expect(suffix == "js")
        let name = try #require(FilenamePolicy.fileName("demo.js", applyingFileExtension: suffix))
        #expect(name == "demo.js")
        var template = TemplateCatalog.builtInTemplates[0]
        template.content = "console.log('demo');\n"
        let result = try FileCreationService().createFile(.init(destinationDirectory: folder,
            template: template, requestedFileName: name, contentMode: .verbatim))
        #expect(result.createdURL.lastPathComponent == "demo.js")
        #expect(try String(contentsOf: result.createdURL, encoding: .utf8) == template.content)
        #expect(FilenamePolicy.inferredFileExtension(from: "demo.custom") == "custom")
        #expect(FilenamePolicy.inferredFileExtension(from: "types.d.ts", knownExtensions: ["ts", "d.ts"]) == "d.ts")
        #expect(FilenamePolicy.inferredFileExtension(from: "demo") == nil)
    }

    @Test("saved custom templates are searchable and allow independent same-suffix entries")
    func customTypes() throws {
        var types = TemplateCatalog.builtInTemplates
        let type = try TemplateCatalog.customTemplate(name: "Config", fileExtension: " .TOML ", content: "key = 1\n", in: types)
        types.append(type)
        #expect(type.suggestedFileName == "Untitled.toml")
        #expect(FileFormatCatalog.matching("config", in: FileFormatCatalog.options(from: types)).first?.fileExtension == "toml")
        #expect(CustomFileDraft(extensionInput: "toml", templates: types).content == "key = 1\n")
        let other = try TemplateCatalog.customTemplate(name: "Other config", fileExtension: "TOML", content: "other", in: types)
        #expect(other.id != type.id && other.fileExtension == type.fileExtension)
        #expect(throws: TemplateValidationError.self) {
            try TemplateCatalog.customTemplate(name: "", fileExtension: "conf", content: "", in: types)
        }
        var draft = CustomFileDraft(templates: types)
        draft.updateContent("{{year}}")
        draft.updateExtensionInput("toml", templates: types)
        #expect(draft.content == "{{year}}")
    }

    @Test("separate stores observe saved settings and preserve custom types on disk")
    func preferenceStorage() throws {
        let folder = try workspace()
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("nested/preferences.json")
        let writer = FileMintPreferencesStore(fileURL: url)
        let reader = FileMintPreferencesStore(fileURL: url)
        var preferences = FileMintPreferences.default
        preferences.language = .chinese
        let custom = try TemplateCatalog.customTemplate(name: "Config", fileExtension: "toml", content: "key = 1", in: preferences.templates)
        preferences.templates.append(custom)
        try writer.save(preferences)
        #expect(reader.load() == preferences)
        #expect(try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int == 0o600)
    }

    @Test("legacy preferences preserve custom types and reject replace as a quick default")
    func migrationAndRoundtrip() throws {
        var original = FileMintPreferences.default
        original.templates = Array(original.templates.prefix(2))
        original.templates[0].isEnabled = false
        let custom = try TemplateCatalog.customTemplate(name: "Config", fileExtension: "conf", content: "sample", in: original.templates)
        original.templates.append(custom)
        original.language = .chinese
        original.collisionStrategy = .replace
        original.monitoredFolderBookmarks = ["/tmp/example": Data([1, 2, 3])]
        let decoded = try JSONDecoder().decode(FileMintPreferences.self, from: JSONEncoder().encode(original))
        #expect(decoded.templates.contains(custom))
        #expect(decoded.templates[0].isEnabled == false)
        #expect(decoded.collisionStrategy == .increment)
        #expect(decoded.language == .chinese)
        #expect(decoded.monitoredFolderBookmarks == original.monitoredFolderBookmarks)
        #expect(Set(decoded.templates.map(\.id)).count == decoded.templates.count)
        #expect(TemplateCatalog.restoringBuiltIns(in: decoded.templates).contains { $0.id == custom.id })
    }
}
