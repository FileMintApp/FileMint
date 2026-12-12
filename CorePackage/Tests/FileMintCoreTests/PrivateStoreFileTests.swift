import Darwin
import Foundation
import Testing
@testable import FileMintCore

@Suite("Private file publication")
struct PrivateStoreFileTests {
    @Test("a mode failure keeps the previous store and leaves the repository usable")
    func permissionsBeforeReplacement() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = FavoriteLocationsStore(file: root.appendingPathComponent("favorites.json"))
        try store.save(FavoriteLocationsCatalog())
        let repository = FavoriteLocationsRepository(store: store)
        let before = try await repository.snapshot()
        let bytes = try Data(contentsOf: store.file)
        #expect(throws: NSError.self) {
            try PrivateStoreFile.write(Data("uncommitted".utf8), to: store.file, setMode: { _, mode in
                fchmod(-1, mode)
            })
        }
        #expect(try Data(contentsOf: store.file) == bytes)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path) == ["favorites.json"])
        let item = FavoriteLocation(url: root.appendingPathComponent("note"), bookmark: Data([1]),
                                    device: 1, inode: 2, kind: .file, name: "note")
        let (_, after) = try await repository.update { try $0.add([item]) }
        #expect(after.revision == before.revision + 1)
        #expect(try store.load().items.map(\.id) == [item.id])
    }

    @Test("favorites, pending moves and alias grants replace files with private permissions")
    func privatePermissions() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let favorites = FavoriteLocationsStore(file: root.appendingPathComponent("favorites"))
        let aliases = DesktopAliasAccessStore(file: root.appendingPathComponent("aliases"))
        let pending = PendingFileMoveStore(file: root.appendingPathComponent("pending"))
        for _ in 0..<2 {
            try favorites.save(FavoriteLocationsCatalog())
            try aliases.save([root.path: Data([1])])
            try pending.save(nil)
            for file in [favorites.file, aliases.file, pending.file] {
                var info = stat()
                #expect(lstat(file.path, &info) == 0)
                #expect(info.st_mode & 0o777 == 0o600)
            }
        }
        let oversized = PendingFileMove(items: [], bookmarks: [root.path: Data(count: PendingFileMoveStore.maximumBytes)])
        #expect(throws: NSError.self) { try pending.save(oversized) }
        #expect(try pending.load() == nil)
    }
}
