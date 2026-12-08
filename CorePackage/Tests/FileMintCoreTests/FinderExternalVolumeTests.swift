import Foundation
import Testing
@testable import FileMintCore

struct FinderExternalVolumeTests {
    private let root = URL(fileURLWithPath: "/Volumes/External Test", isDirectory: true)

    private func volume(at root: URL, uuid: UUID = UUID(), device: String = "disk46s1") throws -> FinderExternalVolume {
        try #require(FinderExternalVolume(root: root, uuid: uuid, device: device, isInternal: false,
                                           isNetwork: false, connection: "USB"))
    }

    @Test func onlyKnownExternalHardwareMountsWithIdentityAreEligible() {
        let uuid = UUID()
        func candidate(_ connection: String?, internalBus: Bool? = false, network: Bool? = false,
                       identity: UUID? = UUID(), root: URL? = nil) -> FinderExternalVolume? {
            FinderExternalVolume(root: root ?? self.root, uuid: identity, device: "disk46s1", isInternal: internalBus,
                                 isNetwork: network, connection: connection)
        }
        #expect(candidate("USB") != nil)
        #expect(candidate("Thunderbolt") != nil)
        #expect(candidate("PCI-Express") != nil)
        #expect(candidate("USB", internalBus: true) == nil)
        #expect(candidate("USB", internalBus: nil) == nil)
        #expect(candidate("USB", network: true) == nil)
        #expect(candidate("Disk Image") == nil)
        #expect(candidate("Virtual Interface") == nil)
        #expect(candidate(nil) == nil)
        #expect(candidate("USB", identity: nil) == nil)
        #expect(candidate("USB", identity: uuid, root: URL(fileURLWithPath: "/")) == nil)
    }

    @Test func preferencesKeepMountedRootsOutOfSettingsAndDefaultToOff() throws {
        let mount = try volume(at: root)
        let manual = URL(fileURLWithPath: "/Users/testing/Work", isDirectory: true)
        var preferences = FileMintPreferences.default
        preferences.monitoredFolderURLs = [manual]
        #expect(preferences.withFinderVolumes([mount]).finderFolderURLs == [manual])

        preferences.showsFinderMenusOnExternalDisks = true
        let snapshot = preferences.withFinderVolumes([mount, mount])
        #expect(snapshot.finderFolderURLs == [manual, root])
        #expect(snapshot.monitoredFolderURLs == [manual])
        let saved = try JSONEncoder().encode(snapshot)
        let restored = try FileMintPreferencesStore.decode(saved)
        #expect(restored == preferences)
        #expect(restored.finderFolderURLs == [manual])

        var oldDocument = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
        oldDocument.removeValue(forKey: "showsFinderMenusOnExternalDisks")
        let old = try FileMintPreferencesStore.decode(JSONSerialization.data(withJSONObject: oldDocument))
        #expect(!old.showsFinderMenusOnExternalDisks)
        oldDocument["showsFinderMenusOnExternalDisks"] = "yes"
        let invalid = try FileMintPreferencesStore.decode(JSONSerialization.data(withJSONObject: oldDocument))
        #expect(invalid == old)
        oldDocument["showsFinderMenusOnExternalDisks"] = true
        oldDocument["monitoredFolderURLs"] = "broken"
        let damaged = try FileMintPreferencesStore.decode(JSONSerialization.data(withJSONObject: oldDocument))
        #expect(!damaged.showsFinderMenusOnExternalDisks && damaged.finderFolderURLs.isEmpty)
    }

    @Test func menuBindingsUseTheActualVolumeAndKeepExplicitLocationsIndependent() throws {
        let external = try volume(at: root)
        let other = try volume(at: URL(fileURLWithPath: "/Volumes/Another Disk", isDirectory: true), device: "disk47s1")
        let work = root.appendingPathComponent("Work", isDirectory: true)
        let selected = work.appendingPathComponent("selected.txt")
        let nearName = URL(fileURLWithPath: root.path + " Backup/selected.txt")
        #expect(FinderExternalVolume.bindings(for: [selected, selected, nearName], manualRoots: [], mounted: [external, other]) == [external])
        #expect(FinderExternalVolume.bindings(for: [selected], manualRoots: [work], mounted: [external]).isEmpty)
        #expect(FinderExternalVolume.bindings(for: [selected], manualRoots: [root.deletingLastPathComponent()], mounted: [external]) == [external])

        var registry = FileMenuActionRegistry()
        let layout = CreationMenuLayout(preferences: .default)
        let menu = registry.registerCreationMenu(layout, directory: work, finderVolumes: [external])
        let tag = try #require((menu.main + menu.submenu).compactMap(\.tag).first)
        #expect(registry.takeAction(for: tag)?.finderVolumes == [external])
        #expect(registry.takeAction(for: tag) == nil)
    }

    @Test func replacedUnmountedOrDisabledVolumeCannotReuseItsRequest() throws {
        let original = try volume(at: root)
        let replacement = try volume(at: root)
        let folder = root.appendingPathComponent("Current", isDirectory: true)
        var settings = FileMintPreferences.default
        settings.monitoredFolderURLs = []
        settings.showsFinderMenusOnExternalDisks = true
        let fresh = settings.validatingFinderVolumes([original], areCurrent: { $0 == [original] })
        #expect(FileMenuDestination.directory(target: folder, isContainer: true, targetIsDirectory: true,
                                              monitoredFolders: fresh.finderFolderURLs) == folder)

        settings.monitoredFolderURLs = [folder]
        for available in [[replacement], []] {
            let stale = settings.validatingFinderVolumes([original], areCurrent: { $0.allSatisfy(available.contains) })
            #expect(stale.finderFolderURLs.isEmpty)
        }
        settings.showsFinderMenusOnExternalDisks = false
        #expect(settings.validatingFinderVolumes([original], areCurrent: { _ in true }).finderFolderURLs.isEmpty)
        #expect(settings.validatingFinderVolumes([]).finderFolderURLs == [folder])
    }

    @Test func requestsAndPendingMovePreserveBindingsAndConsumeOnlyOnce() throws {
        let temporary = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: temporary) }
        let source = temporary.appendingPathComponent("source.txt")
        try Data("keep".utf8).write(to: source)
        let mount = try volume(at: temporary)
        let tickets = FileOperationTicketStore(directory: temporary.appendingPathComponent("tickets"))
        let request = try FileOperationRequest.prepare([source])
        let url = try tickets.enqueue(request, finderVolumes: [mount])
        let consumed = try tickets.consumeTicket(url)
        let ticket = try #require(consumed)
        #expect(ticket.request == request)
        #expect(ticket.finderVolumes == [mount])
        #expect(try tickets.consumeTicket(url) == nil)
        #expect(try tickets.consumeTicket(tickets.enqueue(request))?.finderVolumes == nil)

        let store = PendingFileMoveStore(file: temporary.appendingPathComponent("pending.json"))
        var pending = try PendingFileMove.capture(selection: [source])
        try store.save(pending)
        #expect(try store.load()?.finderVolumes == nil)
        var settings = FileMintPreferences.default
        settings.monitoredFolderURLs = []
        settings.showsFinderMenusOnExternalDisks = true
        settings.fileTools.isEnabled = true
        #expect(!FileMovePolicy.isEnabled(settings.withFinderVolumes(pending.finderVolumes ?? []), pending: pending))
        pending.finderVolumes = [mount]
        try store.save(pending)
        #expect(try store.load() == pending)
        #expect(FileMovePolicy.isEnabled(settings.withFinderVolumes(pending.finderVolumes ?? []), pending: pending))
    }

    @Test func partialMoveKeepsOnlyTheMountBindingForUnfinishedItems() throws {
        let temporary = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: temporary) }
        let completedRoot = temporary.appendingPathComponent("first", isDirectory: true)
        let pendingRoot = temporary.appendingPathComponent("second", isDirectory: true)
        let destination = temporary.appendingPathComponent("destination", isDirectory: true)
        for directory in [completedRoot, pendingRoot, destination] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        }
        let first = completedRoot.appendingPathComponent("first.txt")
        let second = pendingRoot.appendingPathComponent("second.txt")
        try Data("first".utf8).write(to: first)
        try Data("second".utf8).write(to: second)
        let completedVolume = try volume(at: completedRoot)
        let pendingVolume = try volume(at: pendingRoot, device: "disk47s1")
        let store = PendingFileMoveStore(file: temporary.appendingPathComponent("pending.json"))
        var pending = try PendingFileMove.capture(selection: [first, second])
        pending.finderVolumes = [completedVolume, pendingVolume]
        try store.save(pending)

        #expect(throws: FileMoveError.disabled) {
            try FileMoveService().performPerItem(batchID: pending.id, to: destination, store: store) { $0.source == first }
        }
        #expect(try store.load()?.items.map(\.source) == [second])
        #expect(try store.load()?.finderVolumes == [pendingVolume])
        #expect(try String(contentsOf: destination.appendingPathComponent("first.txt"), encoding: .utf8) == "first")
        #expect(try String(contentsOf: second, encoding: .utf8) == "second")
    }

    @Test func unmountedBindingCannotOpenDraftOrPublishAFile() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let mount = try volume(at: folder)
        let tickets = QuickCreationTicketStore(directory: folder.appendingPathComponent("tickets"))
        let url = try tickets.enqueueDraft(directory: folder, finderVolumes: [mount])
        var preferences = FileMintPreferences.default
        preferences.showsFinderMenusOnExternalDisks = true
        preferences.monitoredFolderURLs = [folder]
        #expect(try tickets.consume(url, preferences: preferences) == nil)

        let template = try #require(preferences.templates.first { $0.id == "plain-text" })
        let request = FileCreationRequest(destinationDirectory: folder, template: template,
            requestedFileName: "rejected.txt", finderRoots: [folder], finderVolumes: [mount])
        #expect(throws: FileMintError.self) { try FileCreationService().createFile(request) }
        #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("rejected.txt").path))
    }

    private func temporaryFolder() throws -> URL {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: path, withIntermediateDirectories: false)
        return path
    }
}
