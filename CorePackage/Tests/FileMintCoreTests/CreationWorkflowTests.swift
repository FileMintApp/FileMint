import Darwin
import Foundation
import Testing
@testable import FileMintCore

struct CreationWorkflowTests {
    @Test func translatedGroupsPreserveLiteralNamesAndStoredKeys() throws {
        var settings = FileMintPreferences.default
        settings.language = .chinese
        #expect(settings.libraryGroupNames["Basic"] == "基础")
        #expect(settings.libraryGroupNames["Writing"] == "写作")
        #expect(settings.libraryGroupNames["Office"] == "办公")
        var custom = try TemplateCatalog.customTemplate(name: "Draft", fileExtension: "md",
            content: "", id: "personal", in: settings.templates)
        settings.templates.append(custom)
        #expect(settings.libraryGroupNames["Custom"] == "自定义")
        custom.group = "写作"
        settings.templates[settings.templates.count - 1] = custom
        let saved = try FileMintPreferencesStore.decode(JSONEncoder().encode(settings))
        #expect(saved.libraryGroupNames["写作"] == "写作")
        #expect(saved.libraryGroupNames["Writing"] == "Writing")
        #expect(saved.libraryTemplates(group: "写作").map(\.id) == ["personal"])
        #expect(saved.libraryTemplates(group: "Writing").map(\.id) == ["markdown"])
        settings.language = .english
        #expect(settings.libraryGroupNames["Basic"] == "Basic")
        #expect(settings.libraryGroupNames["写作"] == "写作")
    }

    @Test func libraryFiltersPinsAndFinderOrderAreIndependent() throws {
        var settings = FileMintPreferences.default
        var work = try TemplateCatalog.customTemplate(name: "工作简报", fileExtension: "md", content: "unindexed",
                                                        id: "brief", in: settings.templates)
        work.group = "Work"
        settings.templates.append(work)
        settings.defaultTemplateIDs["md"] = "markdown"
        let ranks = settings.templates
        settings.togglePin(for: "brief")
        settings.togglePin(for: "plain-text")
        settings.togglePin(for: "csv")
        #expect(settings.pinnedTemplateIDs == ["brief", "plain-text"])
        #expect(settings.libraryTemplates(query: " .MD ").map(\.id) == ["brief", "markdown"])
        #expect(settings.libraryTemplates(query: "简报", group: "Work", enabled: true).map(\.id) == ["brief"])
        #expect(settings.libraryTemplates(query: "txt", group: "Work").isEmpty)
        #expect(settings.libraryTemplates(query: "unindexed").isEmpty)
        #expect(settings.libraryTemplates(query: "CSV", enabled: false).map(\.id) == ["csv"])
        #expect(settings.libraryTemplates(query: "纯文本").map(\.id) == ["plain-text"])
        let unpinByDragging = settings.moveLibraryTemplate("brief", to: "markdown")
        let pinByDragging = settings.moveLibraryTemplate("markdown", to: "brief")
        let movedPin = settings.moveLibraryTemplate("plain-text", to: "brief")
        #expect(!unpinByDragging && !pinByDragging && movedPin)
        #expect(settings.templates == ranks)
        #expect(settings.defaultTemplateIDs["md"] == "markdown")
        let reloaded = try FileMintPreferencesStore.decode(JSONEncoder().encode(settings))
        #expect(reloaded.libraryTemplates().prefix(2).map(\.id) == ["plain-text", "brief"])
        #expect(reloaded.templates.last?.group == "Work")
        #expect(TemplateCatalog.enabledTemplates(from: reloaded.templates).first?.id == "plain-text")
        settings.togglePin(for: "brief")
        let movedRow = settings.moveLibraryTemplate("brief", to: "markdown")
        #expect(movedRow)
        #expect(settings.templates[1].id == "brief")
        #expect(settings.pinnedTemplateIDs == ["plain-text"])
    }

    @Test func migrationAndCorruptionDoNotLoseOtherSettings() throws {
        var value = FileMintPreferences.default
        #expect(!value.firstFileGuideCollapsed)
        value.pinnedTemplateIDs = ["markdown", "missing", "csv", "plain-text", "markdown"]
        value.templates.removeAll { $0.id == "plain-text" }
        value.removedBuiltInTemplateIDs = ["plain-text"]
        value.language = .chinese
        let bytes = try JSONEncoder().encode(value)
        let current = try FileMintPreferencesStore.decode(bytes)
        #expect(current.pinnedTemplateIDs == ["markdown"])
        #expect(!current.firstFileGuideCollapsed)
        var json = try #require(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        for key in ["firstFileGuideCollapsed", "projectTemplates", "pinnedTemplateIDs"] { json.removeValue(forKey: key) }
        let prior = try FileMintPreferencesStore.decode(JSONSerialization.data(withJSONObject: json))
        #expect(prior.firstFileGuideCollapsed && prior.pinnedTemplateIDs.isEmpty && prior.projectTemplates.isEmpty)
        #expect(prior.language == .chinese && prior.templates == value.templates)
        json["projectTemplates"] = [["name": "broken"]]
        let damaged = try JSONSerialization.data(withJSONObject: json)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("settings.json")
        try damaged.write(to: file)
        let store = FileMintPreferencesStore(fileURL: file)
        #expect(store.loadWithStatus().requiresRecovery)
        #expect(throws: FileMintPreferencesStoreError.recoveryRequired) { try store.save(.default) }
        #expect(try Data(contentsOf: file) == damaged)
    }

    @Test func creationIssuesPreserveSpecificRemediesInBothLanguages() {
        let cases: [(Int32, SavedFolderAccess, CreationRecovery)] = [
            (EACCES, .none, .authorize), (EPERM, .needsRenewal, .renew), (EACCES, .restored, .denied),
            (EPERM, .unreadable, .grantStore), (ENOENT, .needsRenewal, .unavailable), (ENOTDIR, .restored, .unavailable),
            (EROFS, .restored, .readOnly), (ENOSPC, .none, .space), (EDQUOT, .none, .space),
            (EEXIST, .none, .conflict), (ENAMETOOLONG, .none, .invalidName), (EIO, .restored, .write)
        ]
        for (code, saved, expected) in cases {
            let error = NSError(domain: NSPOSIXErrorDomain, code: Int(code))
            #expect(CreationRecovery.issue(for: error, access: saved) == expected)
            #expect(!expected.message(.english).isEmpty)
            #expect(expected.message(.english) != expected.message(.chinese))
        }
        #expect(CreationRecovery.issue(for: CocoaError(.fileWriteVolumeReadOnly)) == .readOnly)
        #expect(CreationRecovery.issue(for: CocoaError(.fileWriteNoPermission), access: .needsRenewal) == .renew)
        #expect(CreationRecovery.issue(for: CocoaError(.fileWriteOutOfSpace)) == .space)
        #expect(CreationRecovery.issue(for: FileMintError.outsideFinderScope) == .outsideScope)
        #expect(CreationRecovery.issue(for: FileMintError.destinationChanged) == .changed)
        #expect(CreationRecovery.issue(for: FileMintError.replacementChanged) == nil)
        #expect(CreationRecovery.issue(for: FileMintError.replacementRecoveryRequired(URL(fileURLWithPath: "/"))) == nil)
        #expect(CreationRecovery.issue(for: DocumentTemplateError.unavailable) == nil)
    }

    @Test func missingFinderDestinationIsConsumedOnceWithoutWriting() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let gone = root.appendingPathComponent("gone", isDirectory: true)
        let store = QuickCreationTicketStore(directory: root.appendingPathComponent("tickets"))
        var settings = FileMintPreferences.default
        settings.monitoredFolderURLs = [root]
        let ticket = try store.enqueue(directory: gone, templateID: "markdown")
        do {
            _ = try store.consume(ticket, preferences: settings)
            Issue.record("The missing folder should be diagnosable")
        } catch { #expect(CreationRecovery.issue(for: error) == .unavailable) }
        #expect(try store.consume(ticket, preferences: settings) == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path) == ["tickets"])
    }

    @Test func guideDoesNotInferSuccessFromSetup() {
        #expect(FirstFileStep.next(extensionEnabled: false, writableGrant: true, created: false) == .enableFinder)
        #expect(FirstFileStep.next(extensionEnabled: true, writableGrant: false, created: false) == .authorizeFolder)
        #expect(FirstFileStep.next(extensionEnabled: true, writableGrant: true, created: false) == .createFile)
        #expect(FirstFileStep.next(extensionEnabled: false, writableGrant: false, created: true) == .created)
    }
}
