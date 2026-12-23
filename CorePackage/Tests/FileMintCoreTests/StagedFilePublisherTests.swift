@testable import FileMintCore
import Darwin
import Foundation
import Testing

extension StagedFilePublisher {
    static var withoutExclusiveRename: Self {
        var publisher = Self()
        publisher.rename = { _, _, _, _ in throw NSError(domain: NSPOSIXErrorDomain, code: Int(ENOTSUP)) }
        return publisher
    }

    static var withoutAtomicPublication: Self {
        var publisher = withoutExclusiveRename
        publisher.link = { _, _, _, _ in throw NSError(domain: NSPOSIXErrorDomain, code: Int(EOPNOTSUPP)) }
        return publisher
    }
}

@Suite("Exclusive publication on limited volumes")
struct StagedFilePublisherTests {
    private func workspace(_ body: (URL) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        try body(root)
    }

    private func create(in root: URL, publisher: StagedFilePublisher, collision: NameCollisionStrategy = .increment,
                        bytes: (String) throws -> Data = { Data($0.utf8) }) throws -> FileCreationResult {
        try PinnedCreationWriter.create(in: root, expected: .capture(root), name: "note.d.ts", fileExtension: "d.ts",
            collision: collision, kind: .text, contentDependsOnName: true, publisher: publisher, bytes: bytes)
    }

    @Test("Link and descriptor paths preserve existing names, links and receipts", arguments: [true, false])
    func collisions(link: Bool) throws {
        try workspace { root throws in
            var publisher = link ? StagedFilePublisher.withoutExclusiveRename : .withoutAtomicPublication
            if link { publisher.copy = { _, _, _ in Issue.record("Unnecessary copy") } }
            let first = root.appendingPathComponent("note.d.ts")
            let second = root.appendingPathComponent("note 2.d.ts")
            let third = root.appendingPathComponent("note 3.d.ts")
            try Data([99]).write(to: first)
            try FileManager.default.createSymbolicLink(atPath: second.path, withDestinationPath: "absent")
            try FileManager.default.createDirectory(at: third, withIntermediateDirectories: false)
            do {
                _ = try create(in: root, publisher: publisher, collision: .fail)
                Issue.record("Expected conflict")
            } catch FileMintError.fileAlreadyExists(let url, _) { #expect(url == first) }
            let result = try create(in: root, publisher: publisher)
            #expect(result.usedCollisionFallback)
            #expect(result.createdURL.lastPathComponent == "note 4.d.ts")
            #expect(try Data(contentsOf: result.createdURL) == Data("note 4.d.ts".utf8))
            #expect(try CreatedFileIdentity.capture(result.createdURL) == result.identity)
            #expect(try Data(contentsOf: first) == Data([99]))
            #expect(try FileManager.default.destinationOfSymbolicLink(atPath: second.path) == "absent")
            #expect(try FileManager.default.contentsOfDirectory(atPath: third.path).isEmpty)
            #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).count == 4)
        }
    }

    @Test("Concurrent exclusive creators keep every distinct payload")
    func simultaneousCreators() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        try await withThrowingTaskGroup(of: FileCreationResult.self) { group in
            for index in 0..<8 {
                group.addTask {
                    try create(in: root, publisher: .withoutAtomicPublication) { _ in Data([UInt8(index)]) }
                }
            }
            var payloads = Set<Data>()
            for try await result in group {
                payloads.insert(try Data(contentsOf: result.createdURL))
                #expect(try CreatedFileIdentity.capture(result.createdURL) == result.identity)
            }
            #expect(payloads == Set((0..<8).map { Data([UInt8($0)]) }))
            #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).count == 8)
        }
    }

    @Test("A replacement during a descriptor copy is never written, removed or retried", arguments: [true, false])
    func replacementDuringCopy(fail: Bool) throws {
        try workspace { root throws in
            let target = root.appendingPathComponent("note.d.ts")
            var publisher = StagedFilePublisher.withoutAtomicPublication
            let copy = publisher.copy
            publisher.copy = { input, output, flags in
                try Data([42]).write(to: target, options: .atomic)
                try copy(input, output, flags)
                if fail { throw NSError(domain: NSPOSIXErrorDomain, code: Int(EEXIST)) }
            }
            #expect(throws: PublicationFailure.incomplete) { try create(in: root, publisher: publisher) }
            #expect(try Data(contentsOf: target) == Data([42]))
            #expect(try FileManager.default.contentsOfDirectory(atPath: root.path) == ["note.d.ts"])
        }
    }

    @Test("Unsupported rename is distinct from permission, disk and invalid name failures")
    func classifiedFailures() throws {
        for code in [ENOTSUP, EOPNOTSUPP, ENOSYS] {
            let failure = NSError(domain: NSPOSIXErrorDomain, code: Int(code))
            #expect(CreationRecovery.issue(for: failure) == .publication(.unsupported))
        }
        #expect(CreationRecovery.issue(for: PublicationFailure.incomplete) == .publication(.incomplete))
        try workspace { root throws in
            for code in [EPERM, EACCES, ENOSPC, EINVAL, EIO] {
                var publisher = StagedFilePublisher.withoutAtomicPublication
                publisher.rename = { _, _, _, _ in throw NSError(domain: NSPOSIXErrorDomain, code: Int(code)) }
                do {
                    _ = try create(in: root, publisher: publisher)
                    Issue.record("Unexpected fallback")
                } catch { #expect((error as NSError).code == Int(code)) }
            }
            #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)
        }
    }
}
