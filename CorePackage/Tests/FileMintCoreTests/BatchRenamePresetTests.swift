import FileMintCore
import Foundation
import os
import Testing

@Suite("Local batch rename presets")
struct BatchRenamePresetTests {
    private func fixture(_ body: (BatchRenamePresetStore) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("rename-presets-\(UUID())")
        defer { try? FileManager.default.removeItem(at: root) }
        try body(.init(file: root.appendingPathComponent("presets.json")))
    }

    @Test("The private library round-trips rules and order, independently of the names in a selection")
    func roundTrip() throws {
        try fixture { store in
            #expect(try store.load().isEmpty)
            #expect(!FileManager.default.fileExists(atPath: store.file.path))
            let web = BatchRenamePreset(name: "  Web  ", rules: [
                .replace(search: "e\u{301}", replacement: "e"), .lowercase,
                .replace(search: " ", replacement: "-"), .prepend("v"), .append("-web"),
                .number(.init(start: 9, step: 2, width: 2, separator: "_", position: .before))
            ], order: .descending)
            let photos = BatchRenamePreset(name: "照片", rules: [
                .number(.init(separator: "-", body: .unified("photo"))), .uppercase,
                .removeCharacters(count: 2, from: .start), .removeCharacters(count: 1, from: .end)
            ])
            try store.save([web, photos], replacing: [])
            let fresh = try BatchRenamePresetStore(file: store.file).load()
            #expect(fresh == [web, photos])
            #expect(fresh[0].name == "Web")
            #expect(try FileManager.default.attributesOfItem(atPath: store.file.path)[.posixPermissions] as? Int == 0o600)
            let batch = try BatchRenameBatch(id: UUID(), sources: ["Cafe\u{301} 2.JPG", "Café 10.JPG"].map {
                .init(id: UUID(), originalName: $0, kind: .file)
            })
            let preview = try BatchRenamePlanner.preview(batch: batch, revision: 1, mode: .rules(fresh[0].rules),
                                                        order: fresh[0].order, caseSensitivity: .insensitive)
            #expect(preview.rows.map(\.proposedName) == ["09_vcafé-10-web.JPG", "11_vcafe-2-web.JPG"])
            #expect(!preview.canFreeze)
            try store.save([photos], replacing: fresh)
            #expect(try store.load() == [photos])
            #expect(throws: BatchRenamePresetError.changed) { try store.save([], replacing: fresh) }
            #expect(try store.load() == [photos])
        }
    }

    @Test("Independent writers cannot both replace the same version of the library")
    func concurrentEdits() throws {
        try fixture { store in
            for _ in 0..<8 {
                let initial = try store.load()
                let candidates = ["A", "B"].map { [BatchRenamePreset(name: $0, rules: [.prepend($0)])] }
                let winners = OSAllocatedUnfairLock(initialState: [Int]())
                let rejected = OSAllocatedUnfairLock(initialState: 0)
                DispatchQueue.concurrentPerform(iterations: 2) { index in
                    do {
                        try BatchRenamePresetStore(file: store.file).save(candidates[index], replacing: initial)
                        winners.withLock { $0.append(index) }
                    } catch BatchRenamePresetError.changed {
                        rejected.withLock { $0 += 1 }
                    } catch { Issue.record(error) }
                }
                let saved = winners.withLock { $0 }
                try #require(saved.count == 1)
                #expect(rejected.withLock { $0 } == 1)
                #expect(try store.load() == candidates[saved[0]])
            }
        }
    }

    @Test("An untrusted lock file is not followed, written or removed")
    func redirectedLock() throws {
        try fixture { store in
            let parent = store.file.deletingLastPathComponent()
            let lock = parent.appendingPathComponent(".presets.json.lock")
            let other = parent.appendingPathComponent("other")
            try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: false)
            try Data([42]).write(to: other)
            try FileManager.default.createSymbolicLink(at: lock, withDestinationURL: other)
            #expect(throws: BatchRenamePresetError.unavailable) { try store.save([], replacing: []) }
            #expect(try FileManager.default.destinationOfSymbolicLink(atPath: lock.path) == other.path)
            #expect(try Data(contentsOf: other) == Data([42]))
            #expect(!FileManager.default.fileExists(atPath: store.file.path))
        }
    }

    @Test("Invalid parameters, ambiguous names and excess data preserve previously saved bytes")
    func constraints() throws {
        try fixture { store in
            let original = BatchRenamePreset(name: "Café", rules: [.uppercase])
            try store.save([original], replacing: [])
            let before = try Data(contentsOf: store.file)
            for name in ["", "  \n ", "one\ntwo", String(repeating: "中", count: 43)] {
                #expect(throws: BatchRenamePresetError.invalidName) {
                    try store.save([.init(name: name, rules: [.lowercase])], replacing: [original])
                }
            }
            #expect(throws: BatchRenamePresetError.duplicateName) {
                try store.save([original, .init(name: "CAFE\u{301}", rules: [.uppercase])], replacing: [original])
            }
            let invalid: [[BatchRenameRule]] = [[], [.replace(search: "", replacement: "x")],
                [.removeCharacters(count: 0, from: .end)],
                [.number(.init(start: Int64.max))], [.append(String(repeating: "x", count: 1025))],
                Array(repeating: .uppercase, count: 33)]
            for rules in invalid {
                #expect(throws: BatchRenamePresetError.invalidRules) {
                    try store.save([.init(name: "New", rules: rules)], replacing: [original])
                }
            }
            let many = (0...32).map { BatchRenamePreset(name: "\($0)", rules: [.lowercase]) }
            #expect(throws: BatchRenamePresetError.full) { try store.save(many, replacing: [original]) }
            let large = (0..<32).map { index in
                BatchRenamePreset(name: "\(index)", rules: Array(repeating: .append(String(repeating: "\0", count: 1024)), count: 32))
            }
            #expect(throws: BatchRenamePresetError.full) { try store.save(large, replacing: [original]) }
            #expect(try Data(contentsOf: store.file) == before)
        }
    }

    @Test("A damaged, newer, oversized or redirected library is never silently reset")
    func damaged() throws {
        try fixture { store in
            try store.save([], replacing: [])
            for data in [Data(), Data(#"{"version":2,"presets":[]}"#.utf8),
                         Data(repeating: 0, count: BatchRenamePresetStore.maximumBytes + 1)] {
                try data.write(to: store.file)
                #expect(throws: BatchRenamePresetError.unavailable) { try store.load() }
                #expect(throws: BatchRenamePresetError.unavailable) { try store.save([], replacing: []) }
                #expect(try Data(contentsOf: store.file) == data)
            }
            let other = store.file.appendingPathExtension("other")
            try FileManager.default.moveItem(at: store.file, to: other)
            try FileManager.default.createSymbolicLink(at: store.file, withDestinationURL: other)
            #expect(throws: BatchRenamePresetError.unavailable) { try store.save([], replacing: []) }
            #expect(try FileManager.default.destinationOfSymbolicLink(atPath: store.file.path) == other.path)
        }
    }
}
