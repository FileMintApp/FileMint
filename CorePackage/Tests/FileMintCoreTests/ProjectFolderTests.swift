import Darwin
import Foundation
import Testing
@testable import FileMintCore

struct ProjectFolderTests {
    private func fixture(_ run: (URL) throws -> Void) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Project-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: url) }
        try run(url)
    }

    private func preferences() throws -> FileMintPreferences {
        var settings = FileMintPreferences.default
        settings.templates.append(FileTemplate(id: "brief", displayName: "Brief", suggestedFileName: "Unused.md",
            group: "Work", content: "# {{fileName}} · {{date}}\n", rank: 200))
        try settings.saveProjectTemplate(.init(name: "Journal", entries: [
            .init(path: "Notes/计划.md", templateID: "brief"),
            .init(path: "Notes"),
            .init(path: "Assets/Originals"),
            .init(path: "Budget.xlsx", templateID: "excel-workbook")
        ]))
        return settings
    }

    private func preview(_ settings: FileMintPreferences, in parent: URL, name: String = "Coast") throws -> ProjectFolderPreview {
        try ProjectFolderPreview(structure: settings.projectTemplates[0], rootName: name, parent: parent,
            templates: settings.templates, capturedAt: Date(timeIntervalSince1970: 1_767_225_600))
    }

    @Test func savedTreeMatchesPreviewAndVerifiedOfficeBytes() throws {
        try fixture { parent in
            let store = FileMintPreferencesStore(fileURL: parent.appendingPathComponent("prefs.json"))
            let original = try preferences()
            try store.save(original)
            let settings = store.load()
            #expect(settings.projectTemplates == original.projectTemplates)
            let plan = try preview(settings, in: parent)
            #expect(plan.items.map(\.path) == ["Notes", "Notes/计划.md", "Assets", "Assets/Originals", "Budget.xlsx"])
            #expect(try FileManager.default.contentsOfDirectory(atPath: parent.path) == ["prefs.json"])
            let url = try plan.create(in: settings)
            #expect(url.lastPathComponent == "Coast")
            #expect(try FileManager.default.contentsOfDirectory(atPath: url.path).sorted() == ["Assets", "Budget.xlsx", "Notes"])
            #expect(try FileManager.default.contentsOfDirectory(atPath: url.appendingPathComponent("Assets/Originals").path).isEmpty)
            #expect(try Data(contentsOf: url.appendingPathComponent("Notes/计划.md")) == Data("# 计划.md · 2026-01-01\n".utf8))
            let office = try #require(settings.templates.first { $0.id == "excel-workbook" }?.document)
            let originalBytes = try DocumentTemplateStore().data(for: office)
            #expect(try Data(contentsOf: url.appendingPathComponent("Budget.xlsx")) == originalBytes)
            #expect(plan.byteCount == originalBytes.count + Data("# 计划.md · 2026-01-01\n".utf8).count)
            #expect(throws: ProjectFolderError.occupied) { try plan.create(in: settings) }
            #expect(throws: ProjectFolderError.occupied) { try preview(settings, in: parent) }
            try Data("edited".utf8).write(to: url.appendingPathComponent("Budget.xlsx"))
            #expect(try DocumentTemplateStore().data(for: office) == originalBytes)
        }
    }

    @Test func rejectAmbiguousPathsAndInvalidSourcesBeforeMutation() throws {
        let settings = try preferences()
        for name in ["  ", "bad\nname", String(repeating: "字", count: 86)] {
            let structure = ProjectFolderTemplate(name: name, entries: [.init(path: "Files")])
            #expect(throws: ProjectFolderError.invalidStructureName) {
                try structure.validate(templates: settings.templates)
            }
        }
        func validate(_ entries: [ProjectFolderTemplate.Entry]) throws {
            try ProjectFolderTemplate(name: "Example", entries: entries).validate(templates: settings.templates)
        }
        for bad in ["", ".", "..", "../x", "/x", "x//y", "x/", "x/./y", "App.app/Contents", "B.bundle",
                    "trailing ", " leading", "x\\y", "a:b", "a\u{0}b", "a\nb", String(repeating: "界", count: 86)] {
            #expect(throws: ProjectFolderError.invalidPath) { try validate([.init(path: bad)]) }
        }
        for pair in [["Docs", "Docs"], ["Docs/a", "docs/b"], ["é/a", "e\u{301}/b"]] {
            #expect(throws: ProjectFolderError.conflictingPaths) { try validate(pair.map { .init(path: $0) }) }
        }
        let file = ProjectFolderTemplate.Entry(path: "Readme.md", templateID: "brief")
        let child = ProjectFolderTemplate.Entry(path: "Readme.md/nested")
        #expect(throws: ProjectFolderError.conflictingPaths) { try validate([file, child]) }
        #expect(throws: ProjectFolderError.conflictingPaths) { try validate([child, file]) }
        #expect(throws: ProjectFolderError.wrongExtension) { try validate([.init(path: "Draft.txt", templateID: "brief")]) }
        for id in ["missing", "csv"] {
            #expect(throws: ProjectFolderError.unavailableTemplate) { try validate([.init(path: "A.csv", templateID: id)]) }
        }
        #expect(throws: ProjectFolderError.tooLarge) { try validate([]) }
        #expect(throws: ProjectFolderError.tooLarge) { try validate([.init(path: String(repeating: "a/", count: 12) + "b")]) }
        #expect(throws: ProjectFolderError.tooLarge) { try validate((1...65).map { .init(path: "\($0)/a") }) }
        try validate((1...64).map { .init(path: "\($0)/a") })
    }

    @Test func parentLinkChangeAndStalePreviewNeverRedirect() throws {
        try fixture { base in
            let manager = FileManager.default
            let parent = base.appendingPathComponent("selected", isDirectory: true)
            let other = base.appendingPathComponent("other", isDirectory: true)
            try manager.createDirectory(at: parent, withIntermediateDirectories: false)
            let settings = try preferences()
            for root in [".", "..", ".hidden", "a/b", "../Coast", "Example.app"] {
                #expect(throws: ProjectFolderError.invalidName) { try preview(settings, in: parent, name: root) }
            }
            let plan = try preview(settings, in: parent)
            var modified = settings
            modified.templates[modified.templates.count - 1].content = "changed"
            #expect(throws: ProjectFolderError.stalePreview) { try plan.create(in: modified) }
            modified = settings
            modified.templates[modified.templates.count - 1].isEnabled = false
            #expect(throws: ProjectFolderError.stalePreview) { try plan.create(in: modified) }
            modified = settings
            modified.projectTemplates = []
            #expect(throws: ProjectFolderError.stalePreview) { try plan.create(in: modified) }
            try manager.moveItem(at: parent, to: other)
            try manager.createSymbolicLink(at: parent, withDestinationURL: other)
            #expect(throws: ProjectFolderError.unsupportedParent) { try plan.create(in: settings) }
            try manager.removeItem(at: parent)
            try manager.createDirectory(at: parent, withIntermediateDirectories: false)
            #expect(throws: ProjectFolderError.destinationChanged) { try plan.create(in: settings) }
            #expect(try manager.contentsOfDirectory(atPath: parent.path).isEmpty)
            #expect(try manager.contentsOfDirectory(atPath: other.path).isEmpty)
        }
    }

    @Test func cancellationWriteFailureAndRacingOutputPreserveOriginals() throws {
        try fixture { parent in
            let manager = FileManager.default
            let settings = try preferences()
            let plan = try preview(settings, in: parent)
            #expect(throws: CancellationError.self) {
                try plan.create(in: settings) { if $0.lastPathComponent == "计划.md" { throw CancellationError() } }
            }
            #expect(try manager.contentsOfDirectory(atPath: parent.path).isEmpty)
            #expect(throws: POSIXError(.ENOSPC)) {
                try plan.create(in: settings) { if $0.lastPathComponent == "Budget.xlsx" { throw POSIXError(.ENOSPC) } }
            }
            #expect(try manager.contentsOfDirectory(atPath: parent.path).isEmpty)
            let existing = parent.appendingPathComponent("Coast")
            #expect(throws: ProjectFolderError.occupied) {
                try plan.create(in: settings) { item in
                    if item.lastPathComponent == "Budget.xlsx" {
                        try Data("winner".utf8).write(to: existing, options: .withoutOverwriting)
                    }
                }
            }
            #expect(try Data(contentsOf: existing) == Data("winner".utf8))
            #expect(try manager.contentsOfDirectory(atPath: parent.path) == ["Coast"])
        }
    }

    @Test func concurrentProjectsPublishExactlyOneCompleteTree() async throws {
        let parent = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: parent) }
        let settings = try preferences()
        let plan = try preview(settings, in: parent)
        let winners = try await withThrowingTaskGroup(of: Int.self) { group in
            for _ in 0..<6 {
                group.addTask {
                    do { _ = try plan.create(in: settings); return 1 }
                    catch ProjectFolderError.occupied { return 0 }
                }
            }
            var winners = 0
            for try await count in group { winners += count }
            return winners
        }
        #expect(winners == 1)
        #expect(try FileManager.default.contentsOfDirectory(atPath: parent.path) == ["Coast"])
        #expect(try Data(contentsOf: parent.appendingPathComponent("Coast/Notes/计划.md")) == Data("# 计划.md · 2026-01-01\n".utf8))
    }

    @Test func cancellingAfterLastItemStillStopsPublication() async throws {
        let parent = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: parent) }
        let settings = try preferences()
        let plan = try preview(settings, in: parent)
        let worker = Task.detached {
            try plan.create(in: settings) { item in
                if item.lastPathComponent == "Budget.xlsx" { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
        do {
            _ = try await worker.value
            Issue.record("Cancellation before rename published the tree")
        } catch is CancellationError {}
        #expect(try FileManager.default.contentsOfDirectory(atPath: parent.path).isEmpty)
    }

    @Test func replacedChildNeverRedirectsAWriteOrCleanup() throws {
        try fixture { parent in
            let manager = FileManager.default
            let protected = parent.appendingPathComponent("Original", isDirectory: true)
            try manager.createDirectory(at: protected, withIntermediateDirectories: false)
            let original = protected.appendingPathComponent("计划.md")
            try Data("do not change".utf8).write(to: original)
            let settings = try preferences()
            let plan = try preview(settings, in: parent)
            do {
                _ = try plan.create(in: settings) { entry in
                    if entry.lastPathComponent == "Notes" {
                        try manager.moveItem(at: entry, to: entry.deletingLastPathComponent().appendingPathComponent("Moved"))
                        try manager.createSymbolicLink(at: entry, withDestinationURL: protected)
                    }
                }
                Issue.record("Published a symlink instead of a folder")
            } catch ProjectFolderError.cleanupRequired(let name) {
                let link = parent.appendingPathComponent(name + "/Notes")
                #expect(try manager.destinationOfSymbolicLink(atPath: link.path) == protected.path)
            }
            #expect(!manager.fileExists(atPath: parent.appendingPathComponent("Coast").path))
            #expect(try Data(contentsOf: original) == Data("do not change".utf8))
        }
    }

    @Test func changedOrUnexpectedStagedEntriesSurviveCleanup() throws {
        for change in ["edit", "replace", "add"] {
            try fixture { parent in
                let settings = try preferences()
                let plan = try preview(settings, in: parent)
                var kept: URL?
                do {
                    _ = try plan.create(in: settings) { item in
                        guard item.lastPathComponent == "计划.md" else { return }
                        let file = change == "add" ? item.deletingLastPathComponent().appendingPathComponent("unexpected") : item
                        kept = file
                        try Data("preserved".utf8).write(to: file, options: change == "replace" ? .atomic : [])
                    }
                    Issue.record("A modified project must never be published")
                } catch ProjectFolderError.cleanupRequired(let name) {
                    #expect(name.hasPrefix(".FileMint-project-"))
                    #expect(try FileManager.default.contentsOfDirectory(atPath: parent.path) == [name])
                }
                let file = try #require(kept)
                #expect(try Data(contentsOf: file) == Data("preserved".utf8))
            }
        }
    }
}
