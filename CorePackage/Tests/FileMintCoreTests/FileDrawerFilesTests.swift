@testable import FileMintCore
import Darwin
import Foundation
import Testing

@Suite("File drawer filesystem boundaries")
struct FileDrawerFilesTests {
    private func workspace(_ body: (URL, FileDrawerDirectory) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        try body(root, FileDrawerDirectory(root: root))
    }

    @Test func descriptorCopyPreservesOriginalAndDuplicateNames() throws {
        try workspace { root, drawer in
            let source = root.appendingPathComponent("note.txt")
            let existing = root.appendingPathComponent("note 2.txt")
            try Data([1]).write(to: source)
            try Data([2]).write(to: existing)
            let entry = try #require(try drawer.list().first { $0.name == "note.txt" })
            try drawer.transfer(entry, to: drawer, move: false, publisher: .withoutAtomicPublication, beforeClaim: {})
            #expect(try Data(contentsOf: source) == Data([1]))
            #expect(try Data(contentsOf: existing) == Data([2]))
            #expect(try Data(contentsOf: root.appendingPathComponent("note 3.txt")) == Data([1]))
            #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).count == 3)
        }
    }

    @Test func failedDirectoryCopyLeavesUnrelatedStagingFilesAlone() throws {
        try workspace { root, drawer in
            let folder = try drawer.createFolder(named: "Folder")
            try Data([1]).write(to: folder.appendingPathComponent("owned"))
            let entry = try #require(try drawer.list().first { $0.name == "Folder" })
            var publisher = StagedFilePublisher()
            publisher.rename = { source, name, _, _ in
                let fd = openat(source, name + "/foreign", O_WRONLY | O_CREAT | O_EXCL, 0o600)
                guard fd >= 0 else { throw renamePOSIXError() }
                close(fd)
                throw POSIXError(.ENOTSUP)
            }
            #expect(throws: POSIXError.self) {
                try drawer.transfer(entry, to: drawer, move: false, publisher: publisher, beforeClaim: {})
            }
            let fm = FileManager.default
            let stageName = try #require(try fm.contentsOfDirectory(atPath: root.path).first { $0.hasPrefix(".FileMint-drawer-") })
            let staged = root.appendingPathComponent(stageName).appendingPathComponent("Folder")
            #expect(try fm.contentsOfDirectory(atPath: staged.path) == ["foreign"])
            #expect(try Data(contentsOf: folder.appendingPathComponent("owned")) == Data([1]))
            #expect(!fm.fileExists(atPath: root.appendingPathComponent("Folder 2").path))
        }
    }

    @Test func directDragValidatesTheEntireSelectionWithoutCollectionLimits() throws {
        try workspace { root, drawer in
            let fm = FileManager.default
            let folder = try drawer.createFolder(named: "Drafts")
            for index in 0..<100 {
                try Data([UInt8(index)]).write(to: root.appendingPathComponent("Report \(index).txt"))
            }
            let selection = try drawer.list()
            #expect(selection.count == 101)
            #expect(try drawer.canExportDrag(selection))
            #expect(try !drawer.canExportDrag([]))
            let package = try drawer.createFolder(named: "Example.app")
            let bundle = try #require(try drawer.list().first { $0.url == package })
            #expect(try !drawer.canExportDrag(selection + [bundle]))
            let target = try drawer.child(named: "Drafts")
            try drawer.validateTransfer([bundle], to: target, move: true)
            let link = root.appendingPathComponent("Link")
            try fm.createSymbolicLink(at: link, withDestinationURL: folder)
            let alias = try #require(try drawer.list().first(where: \.isLink))
            #expect(throws: FileInfoError.unsupported) { try drawer.canExportDrag(selection + [alias]) }
            let file = root.appendingPathComponent("Report 99.txt")
            try Data([255]).write(to: file, options: .atomic)
            #expect(throws: FileMoveError.sourceChanged) { try drawer.canExportDrag(selection) }
            #expect(try Data(contentsOf: file) == Data([255]))
            #expect(try target.list().isEmpty)
        }
    }

    @Test func collectionRetainsOrderAndRejectsReplacementsWithoutWriting() throws {
        try workspace { root, drawer in
            var collected = FileDrawerCollection<Void>()
            let destination = try FileDrawerDirectory(root: drawer.createFolder(named: "Output"))
            for (index, name) in ["Report.txt", "Photo.jpg", "Notes.md"].enumerated() {
                let url = try drawer.createFolder(named: "Source-\(index)")
                try Data([UInt8(index)]).write(to: url.appendingPathComponent(name))
                let folder = try FileDrawerDirectory(root: url)
                let entries = try folder.list()
                let count = try collected.add(entries, from: folder, grant: ())
                let repeated = try collected.add(entries, from: folder, grant: ())
                #expect(count == 1 && repeated == 0)
            }
            try collected.validate()
            #expect(collected.items.map(\.entry.name) == ["Report.txt", "Photo.jpg", "Notes.md"])
            try collected.validate(forCopyTo: destination)
            let first = try #require(collected.items.first)
            #expect(throws: FileDrawerCollectionError.sameFolder) { try collected.validate(forCopyTo: first.directory) }
            let original = root.appendingPathComponent("original")
            try FileManager.default.moveItem(at: first.entry.url, to: original)
            try Data([99]).write(to: first.entry.url)
            #expect(throws: FileDrawerCollectionError.staleEntry) { try collected.validate() }
            #expect(throws: FileDrawerCollectionError.staleEntry) { try collected.validate(forCopyTo: destination) }
            let replacement = try first.directory.list()
            #expect(throws: FileDrawerCollectionError.staleEntry) {
                try collected.add(replacement, from: first.directory, grant: ())
            }
            #expect(collected.items.count == 3)
            collected.remove { $0.id == first.entry.url }
            try collected.validate(forCopyTo: destination)
            #expect(try destination.list().isEmpty)
            #expect(try Data(contentsOf: first.entry.url) == Data([99]))
            #expect(try Data(contentsOf: original) == Data([0]))
        }
    }

    @Test func collectionOrderingKeepsOriginalCapturesAndSurvivingAdditionOrder() throws {
        try workspace { _, drawer in
            var collection = FileDrawerCollection<Int>()
            let names = ["Report 10.PDF", "A.txt", "Report 2.pdf", "B.md", "A.txt"]
            for (index, name) in names.enumerated() {
                let source = try FileDrawerDirectory(root: drawer.createFolder(named: "Source-\(index)"))
                try Data([UInt8(index)]).write(to: source.url.appendingPathComponent(name))
                try collection.add(source.list(), from: source, grant: index)
                if index == 2 { collection.order(by: .kind) }
            }
            #expect(collection.items.map(\.grant) == [3, 2, 0, 1, 4])
            let snapshot = collection
            collection.order(by: .name)
            #expect(collection.items.map(\.grant) == [1, 4, 3, 2, 0])
            collection.remove { $0.grant == 1 || $0.grant == 3 }
            #expect(collection.items.map(\.grant) == [4, 2, 0])
            collection.order(by: .added)
            #expect(collection.items.map(\.grant) == [0, 2, 4])
            #expect(snapshot.items.map(\.grant) == [3, 2, 0, 1, 4])
            try snapshot.validate()
            for item in snapshot.items {
                #expect(item.entry.name == names[item.grant])
                #expect(try Data(contentsOf: item.id) == Data([UInt8(item.grant)]))
            }
            collection.order(by: .name)
            collection.remove { _ in true }
            #expect(collection.items.isEmpty && collection.sort == .added)
        }
    }

    @Test func collectionUsesTheSourceAndDestinationVolumesNameRules() throws {
        try workspace { root, drawer in
            let fm = FileManager.default
            let source = try FileDrawerDirectory(root: drawer.createFolder(named: "Source"))
            let destination = try FileDrawerDirectory(root: drawer.createFolder(named: "Target"))
            let sensitive = try #require(root.resourceValues(forKeys: [.volumeSupportsCaseSensitiveNamesKey])
                .volumeSupportsCaseSensitiveNames as Bool?)
            let photo = source.url.appendingPathComponent("Photo.jpg")
            let uppercase = source.url.appendingPathComponent("PHOTO.jpg")
            let link = source.url.appendingPathComponent("Other.jpg")
            try Data([7]).write(to: photo)
            var collection = FileDrawerCollection<Void>()
            let first = try collection.add(source.list(), from: source, grant: ())
            #expect(first == 1)
            if sensitive {
                try Data([8]).write(to: uppercase, options: .withoutOverwriting)
            } else {
                try fm.moveItem(at: photo, to: uppercase)
            }
            let reopened = try FileDrawerDirectory(root: source.url)
            let added = try collection.add(reopened.list(), from: reopened, grant: ())
            #expect(added == (sensitive ? 1 : 0))
            try fm.linkItem(at: uppercase, to: link)
            let linked = try collection.add(source.list(), from: source, grant: ())
            #expect(linked == 1)
            #expect(collection.items.count == (sensitive ? 3 : 2))
            try collection.validate()
            try collection.validate(forCopyTo: destination)
            try Data([42]).write(to: uppercase, options: .atomic)
            #expect(throws: FileDrawerCollectionError.staleEntry) {
                try collection.add(reopened.list(), from: reopened, grant: ())
            }
            #expect(throws: FileDrawerCollectionError.staleEntry) { try collection.validate() }
            #expect(try destination.list().isEmpty)
            #expect(try Data(contentsOf: link) == Data([sensitive ? 8 : 7]))
        }
    }

    @Test func collectionCopyPreflightsEveryParentAndName() throws {
        try workspace { _, drawer in
            var collection = FileDrawerCollection<Void>()
            let one = try FileDrawerDirectory(root: drawer.createFolder(named: "one"))
            let two = try FileDrawerDirectory(root: drawer.createFolder(named: "two"))
            let destination = try FileDrawerDirectory(root: drawer.createFolder(named: "deliver"))
            let sourceFolder = try one.createFolder(named: "Notes")
            let child = try FileDrawerDirectory(root: sourceFolder)
            try collection.add(one.list(), from: one, grant: ())
            #expect(throws: FileMoveError.invalidDestination) { try collection.validate(forCopyTo: child) }
            try Data([3]).write(to: two.url.appendingPathComponent("NOTES"))
            try collection.add(two.list(), from: two, grant: ())
            try collection.validate()
            if try destination.url.resourceValues(forKeys: [.volumeSupportsCaseSensitiveNamesKey]).volumeSupportsCaseSensitiveNames == true {
                try collection.validate(forCopyTo: destination)
            } else {
                #expect(throws: FileDrawerCollectionError.duplicateNames) { try collection.validate(forCopyTo: destination) }
            }
            #expect(try destination.list().isEmpty)
            collection.remove { $0.entry.isDirectory }
            try Data([4]).write(to: destination.url.appendingPathComponent("NOTES"))
            #expect(throws: FileMoveError.destinationExists) { try collection.validate(forCopyTo: destination) }
            try FileManager.default.moveItem(at: two.url, to: drawer.url.appendingPathComponent("old"))
            _ = try drawer.createFolder(named: "two")
            #expect(throws: FileDrawerCollectionError.staleEntry) { try collection.validate() }
        }
    }

    @Test func collectionLimitsRejectWholeBatchesAndSpecialEntries() throws {
        try workspace { root, drawer in
            var collection = FileDrawerCollection<Void>()
            for i in 0...100 { try Data([1]).write(to: root.appendingPathComponent("item\(i)")) }
            let entries = try drawer.list()
            #expect(throws: FileDrawerCollectionError.full) { try collection.add(entries, from: drawer, grant: ()) }
            #expect(collection.items.isEmpty)
            try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("link"), withDestinationURL: entries[0].url)
            let link = try #require(try drawer.list().first(where: \.isLink))
            #expect(throws: FileDrawerCollectionError.unsupported) { try collection.add([entries[0], link], from: drawer, grant: ()) }
            #expect(collection.items.isEmpty)
            let count = try collection.add(Array(entries.prefix(100)), from: drawer, grant: ())
            #expect(count == 100)
            #expect(throws: FileDrawerCollectionError.full) { try collection.add(entries, from: drawer, grant: ()) }
            #expect(collection.items.map(\.entry) == Array(entries.prefix(100)))
        }
    }

    @Test func metadataAndIdentity() throws {
        try workspace { root, drawer in
            let file = root.appendingPathComponent("brief.md")
            try Data("draft".utf8).write(to: file)
            _ = try drawer.createFolder(named: "Assets")
            try Data([0]).write(to: root.appendingPathComponent("Assets/inside"))
            try Data([1]).write(to: root.appendingPathComponent(".hidden"))
            let rows = try drawer.list()
            #expect(Set(rows.map(\.name)) == ["brief.md", "Assets"])
            #expect(try drawer.list(showHidden: true).count == 3)
            let selected = try #require(rows.first { $0.name == "brief.md" })
            #expect(selected.canPreview && selected.size == 5)
            let writer = try FileHandle(forWritingTo: file)
            try writer.truncate(atOffset: 51_000_000)
            try writer.close()
            let updated = try drawer.refreshed(selected)
            #expect(updated.size == 51_000_000 && updated.isSameItem(as: selected))
            try FileManager.default.moveItem(at: file, to: root.appendingPathComponent("old.md"))
            try Data([2]).write(to: file)
            let replacement = try #require(drawer.list().first { $0.name == "brief.md" })
            #expect(!replacement.isSameItem(as: selected))
            #expect(throws: (any Error).self) { try drawer.rename(selected, to: "renamed") }
            #expect(try Data(contentsOf: file) == Data([2]))
        }
    }

    @Test func searchMatchesPreparedNamesInFolderSortOrder() throws {
        try workspace { root, drawer in
            _ = try drawer.createFolder(named: "Résumé ＱＡ")
            for name in ["Résumé 10 ＱＡ.PDF", "Résumé 2 ＱＡ.PDF", "Résumé.md", "会议纪要.txt"] {
                let file = root.appendingPathComponent(name)
                try Data(name.utf8).write(to: file)
                let second = name.hasSuffix(".md") ? 20.0 : 10.0
                try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: second)],
                                                      ofItemAtPath: file.path)
            }
            try Data().write(to: root.appendingPathComponent("Résumé ＱＡ/nested-only.pdf"))
            let index = try FileDrawerSearchIndex(drawer.list(), sort: .name, ascending: true, foldersFirst: true)
            let matches = try index.matching("  qa    resuME ")
            #expect(matches.entries.map(\.name) == ["Résumé ＱＡ", "Résumé 2 ＱＡ.PDF", "Résumé 10 ＱＡ.PDF"])
            #expect(matches.index(of: matches.entries[1].url) == 1)
            #expect(try index.matching("PDF 10 RESUME").entries.map(\.name) == ["Résumé 10 ＱＡ.PDF"])
            #expect(try index.matching("纪 txt").entries.map(\.name) == ["会议纪要.txt"])
            #expect(try index.matching("nested-only").entries.isEmpty)
            #expect(try index.matching(" \t").entries.count == 5)
            let sizeIndex = try index.ordered(by: .size, ascending: false)
            #expect(try sizeIndex.matching("qa").entries.map(\.name) == ["Résumé ＱＡ", "Résumé 10 ＱＡ.PDF", "Résumé 2 ＱＡ.PDF"])
            let reverseName = try index.ordered(by: .name, ascending: false)
            #expect(try reverseName.matching("qa").entries.map(\.name) == ["Résumé ＱＡ", "Résumé 10 ＱＡ.PDF", "Résumé 2 ＱＡ.PDF"])
            let byKind = try index.ordered(by: .kind, ascending: false)
            #expect(byKind.all.entries.map(\.name) == [
                "Résumé ＱＡ", "会议纪要.txt", "Résumé 2 ＱＡ.PDF", "Résumé 10 ＱＡ.PDF", "Résumé.md"
            ])
            let newest = try index.ordered(by: .date, ascending: false)
            #expect(try newest.matching("résumé").entries.map(\.name) == [
                "Résumé ＱＡ", "Résumé.md", "Résumé 2 ＱＡ.PDF", "Résumé 10 ＱＡ.PDF"
            ])
            // Querying an existing snapshot never reads the filesystem again.
            try FileManager.default.removeItem(at: root.appendingPathComponent("会议纪要.txt"))
            #expect(try index.matching("会议").entries.map(\.name) == ["会议纪要.txt"])
        }
    }

    @Test func searchFiltersByCapturedKindAndExactFinalExtension() throws {
        try workspace { root, drawer in
            _ = try drawer.createFolder(named: "Annual.pdf")
            for name in ["Annual 2.PDF", "Annual 10.pdf", "Annual.pdf.txt", "Annual.pdfx", "kind:other", "ext:", "note:1"] {
                try Data().write(to: root.appendingPathComponent(name))
            }
            try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("Annual link.pdf"),
                                                       withDestinationURL: root.appendingPathComponent("Annual 2.PDF"))
            let index = try FileDrawerSearchIndex(drawer.list(), sort: .name, ascending: false)
            try FileManager.default.removeItem(at: root.appendingPathComponent("Annual 10.pdf"))
            #expect(index.suggestedExtensions == ["pdf", "pdfx", "txt"])
            let matches = try index.matching("annual EXT:pdf")
            #expect(matches.entries.map(\.name) == ["Annual 10.pdf", "Annual 2.PDF"])
            #expect(matches.index(of: matches.entries[1].url) == 1)
            #expect(try index.matching("扩展名：．ＰＤＦ 类型：文件 2").entries.map(\.name) == ["Annual 2.PDF"])
            #expect(try index.matching("kind:folder annual").entries.map(\.name) == ["Annual.pdf"])
            #expect(try index.matching("类型:文件夹 ext:pdf").entries.isEmpty)
            #expect(try index.matching("kind:file annual").entries.count == 4)
            #expect(try index.matching("annual pdf").entries.count == 6)
            for literal in ["kind:other", "ext:", "note:1"] {
                #expect(try index.matching(literal).entries.map(\.name) == [literal])
            }
            let query = FileDrawerSearchQuery("Résumé kind:file 会议 扩展名：PDF kind:other")
            #expect(query.replacingFilters(with: .folder, chinese: false) == "Résumé 会议 kind:other kind:folder")
            #expect(query.replacingFilters(with: .fileExtension("md"), chinese: true) == "Résumé 会议 kind:other 扩展名:md")
            #expect(query.replacingFilters(with: nil, chinese: true) == "Résumé 会议 kind:other")
        }
    }

    @Test func searchExtensionMenuIsBoundedWithoutLimitingTypedQueries() throws {
        try workspace { root, drawer in
            for (id, suffix) in ["a", "b", "c", "d", "e", "f", "g", "h", "i", "z", "Z"].enumerated() {
                try Data().write(to: root.appendingPathComponent("item-\(id).\(suffix)"))
            }
            let index = try FileDrawerSearchIndex(drawer.list(), sort: .name, ascending: true)
            #expect(index.suggestedExtensions == ["z", "a", "b", "c", "d", "e", "f", "g"])
            #expect(try index.matching("ext:i").entries.map(\.name) == ["item-8.i"])
            #expect(try index.ordered(by: .kind, ascending: false).suggestedExtensions == index.suggestedExtensions)
        }
    }

    @Test func trashNeighborUsesVisibleOrderAndCapturedIdentity() throws {
        try workspace { root, drawer in
            for name in ["A.txt", "B.md", "C.txt", "D.txt"] {
                try Data().write(to: root.appendingPathComponent(name))
            }
            let index = try FileDrawerSearchIndex(drawer.list(), sort: .name, ascending: false)
            let results = try index.matching(".txt")
            let first = try #require(results.entries.first)
            let last = try #require(results.entries.last)
            #expect(first.name == "D.txt" && last.name == "A.txt")
            #expect(results.preceding(first) == nil)
            #expect(results.preceding(last)?.name == "C.txt")
            #expect(try index.matching("A.txt").preceding(last) == nil)
            #expect(FileDrawerSearchResults.empty.preceding(last) == nil)

            try Data([1]).write(to: last.url, options: .atomic)
            let replacement = try #require(drawer.list().first { $0.url == last.url })
            #expect(results.preceding(replacement) == nil)
        }
    }

    @Test func modificationTimeMixesFoldersAndFilesUnlessPinned() throws {
        try workspace { root, drawer in
            let names = ["报价-C.pdf", "报价归档", "报价-B.pdf", "报价-A.pdf"]
            for (index, name) in names.enumerated() {
                let url = root.appendingPathComponent(name)
                if index == 1 { _ = try drawer.createFolder(named: name) }
                else { try Data(name.utf8).write(to: url) }
                try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 400 - Double(index) * 10)],
                                                      ofItemAtPath: url.path)
            }
            let newest = try FileDrawerSearchIndex(drawer.list(), sort: .date, ascending: false)
            #expect(try newest.matching("报价").entries.map(\.name) == names)
            #expect(try newest.matching("报价 pdf").entries.map(\.name) == [names[0], names[2], names[3]])
            let oldest = try newest.ordered(by: .date, ascending: true)
            #expect(oldest.all.entries.map(\.name) == Array(names.reversed()))
            let pinned = try oldest.ordered(by: .date, ascending: true, foldersFirst: true)
            #expect(pinned.all.entries.map(\.name) == [names[1], names[3], names[2], names[0]])
            let reset = try pinned.ordered(by: .date, ascending: false, foldersFirst: false)
            #expect(reset.all.entries.map(\.name) == names)
        }
    }

    @Test func navigationReplacementsAndLinks() throws {
        try workspace { root, drawer in
            let childURL = try drawer.createFolder(named: "child")
            let other = try drawer.createFolder(named: "other")
            let directory = try drawer.child(#require(drawer.list().first { $0.name == "child" }))
            #expect(try drawer.child(named: "child").identity == directory.identity)
            try FileManager.default.moveItem(at: childURL, to: root.appendingPathComponent("old"))
            try FileManager.default.createSymbolicLink(at: childURL, withDestinationURL: other)
            let link = try #require(drawer.list().first { $0.name == "child" })
            #expect(link.isLink && !link.canPreview)
            #expect(throws: (any Error).self) { try drawer.child(link) }
            #expect(throws: (any Error).self) { try drawer.child(named: "child") }
            #expect(throws: (any Error).self) { try drawer.child(named: "..") }
            #expect(throws: (any Error).self) { try FileDrawerDirectory(root: childURL) }
            #expect(throws: (any Error).self) { try directory.createFolder(named: "redirected") }
            #expect(!FileManager.default.fileExists(atPath: other.appendingPathComponent("redirected").path))
            #expect(throws: (any Error).self) { try drawer.createFolder(named: "../escape") }
        }
    }

    @Test func transfersAndCollisions() throws {
        try workspace { root, drawer in
            let sourceURL = try drawer.createFolder(named: "assets")
            _ = try drawer.createFolder(named: "output")
            try Data([42]).write(to: sourceURL.appendingPathComponent("photo"))
            let rows = try drawer.list()
            let source = try #require(rows.first { $0.name == "assets" })
            let destination = try drawer.child(#require(rows.first { $0.name == "output" }))
            let nested = try drawer.child(source)
            #expect(throws: (any Error).self) { try drawer.transfer(source, to: nested, move: false) }
            try drawer.transfer(source, to: destination, move: false)
            #expect(try Data(contentsOf: root.appendingPathComponent("output/assets/photo")) == Data([42]))
            #expect(throws: (any Error).self) { try drawer.transfer(source, to: destination, move: true) }
            #expect(throws: (any Error).self) { try drawer.rename(source, to: "output") }
            #expect(try Data(contentsOf: sourceURL.appendingPathComponent("photo")) == Data([42]))
            let photo = try #require(nested.list().first)
            try nested.transfer(photo, to: destination, move: true)
            let moved = try #require(destination.list().first { $0.name == "photo" })
            let renamed = try destination.rename(moved, to: "final.jpg")
            #expect(try Data(contentsOf: renamed) == Data([42]))
            let renamedRow = try #require(destination.list().first { $0.name == "final.jpg" })
            #expect(!renamedRow.isSameItem(as: moved))
            #expect(renamedRow.isSameItem(as: moved, at: renamed))
            try FileManager.default.moveItem(at: renamed, to: destination.url.appendingPathComponent("retained.jpg"))
            try Data([7]).write(to: renamed, options: .withoutOverwriting)
            let replacement = try #require(destination.list().first { $0.name == "final.jpg" })
            #expect(!replacement.isSameItem(as: moved, at: renamed))
            #expect(try nested.list().isEmpty)
            #expect(try drawer.list(showHidden: true).allSatisfy { !$0.name.hasPrefix(".FileMint-drawer-") })
        }
    }

    @Test("a last-moment replacement is restored before a drawer move or rename can publish it",
          arguments: [false, true])
    func replacedDuringClaim(move: Bool) throws {
        try workspace { root, drawer in
            _ = try drawer.createFolder(named: "output")
            let source = root.appendingPathComponent("before.txt")
            try Data([1]).write(to: source)
            let rows = try drawer.list()
            let entry = try #require(rows.first { $0.name == "before.txt" })
            let output = try drawer.child(#require(rows.first { $0.name == "output" }))
            let saved = root.appendingPathComponent("original.txt")
            func replaceSource() throws {
                try FileManager.default.moveItem(at: source, to: saved)
                try Data([2]).write(to: source, options: .withoutOverwriting)
            }
            #expect(throws: FileMoveError.sourceChanged) {
                if move {
                    try drawer.transfer(entry, to: output, move: true, beforeClaim: replaceSource)
                } else {
                    try drawer.rename(entry, to: "after.txt", beforeClaim: replaceSource)
                }
            }
            #expect(try Data(contentsOf: saved) == Data([1]))
            #expect(try Data(contentsOf: source) == Data([2]))
            #expect(try output.list(showHidden: true).isEmpty)
            #expect(try Set(drawer.list(showHidden: true).map(\.name)) == ["before.txt", "original.txt", "output"])
        }
    }

    @Test func trashReceiptAndRestore() throws {
        try workspace { root, drawer in
            let trashURL = try drawer.createFolder(named: "system-trash-fixture")
            let file = root.appendingPathComponent("brief.md")
            try Data([12]).write(to: file)
            let entry = try #require(drawer.list().first { $0.name == "brief.md" })
            #expect(throws: (any Error).self) {
                try drawer.trash(entry) { _ in throw CocoaError(.fileWriteNoPermission) }
            }
            #expect(try Data(contentsOf: file) == Data([12]))
            let receipt = try #require(drawer.trash(entry) { source in
                #expect(source.lastPathComponent == file.lastPathComponent)
                #expect(source.deletingLastPathComponent().deletingLastPathComponent().path == root.path)
                #expect(!FileManager.default.fileExists(atPath: file.path))
                try Data([3]).write(to: file, options: .withoutOverwriting)
                let item = trashURL.appendingPathComponent(source.lastPathComponent)
                try FileManager.default.moveItem(at: source, to: item)
                return item
            })
            #expect(receipt.originalURL == file)
            #expect(throws: (any Error).self) { try drawer.restore(receipt) }
            #expect(try Data(contentsOf: file) == Data([3]))
            #expect(try Data(contentsOf: trashURL.appendingPathComponent("brief.md")) == Data([12]))
            try FileManager.default.removeItem(at: file)
            try drawer.restore(receipt)
            #expect(try Data(contentsOf: file) == Data([12]))
            #expect(try Set(FileManager.default.contentsOfDirectory(atPath: root.path)) == ["brief.md", "system-trash-fixture"])
            #expect(throws: (any Error).self) { try drawer.restore(receipt) }
        }
    }

    @Test func failedTrashPreservesClaimWhenOriginalNameIsOccupied() throws {
        try workspace { root, drawer in
            let file = root.appendingPathComponent("brief.md")
            try Data([12]).write(to: file)
            let entry = try #require(drawer.list().first { $0.name == file.lastPathComponent })
            do {
                _ = try drawer.trash(entry) { staged in
                    #expect(try Data(contentsOf: staged) == Data([12]))
                    try Data([3]).write(to: file, options: .withoutOverwriting)
                    throw CocoaError(.fileWriteNoPermission)
                }
                Issue.record("A failed recycle was reported as completed")
            } catch FileMoveError.recoveryRequired(let staged) {
                #expect(try Data(contentsOf: staged) == Data([12]))
            }
            #expect(try Data(contentsOf: file) == Data([3]))
        }
    }

    @Test func duplicateInSameFolderAndResumeIdentity() throws {
        try workspace { root, drawer in
            let project = try drawer.createFolder(named: "Project")
            let path = project.appendingPathComponent("file.md")
            try Data([31]).write(to: path)
            let projectRow = try #require(drawer.list().first)
            let directory = try drawer.child(projectRow)
            let file = try #require(directory.list().first)
            try directory.transfer(file, to: directory, move: false)
            try directory.transfer(file, to: directory, move: false)
            #expect(try Data(contentsOf: project.appendingPathComponent("file 2.md")) == Data([31]))
            #expect(try Data(contentsOf: project.appendingPathComponent("file 3.md")) == Data([31]))
            #expect(throws: (any Error).self) { try directory.validateTransfer([file], to: directory, move: true) }
            let reopened = try FileDrawerDirectory(root: root)
            #expect(try reopened.child(named: "Project", matching: directory.identity).identity == directory.identity)
            try FileManager.default.moveItem(at: project, to: root.appendingPathComponent("old"))
            _ = try reopened.createFolder(named: "Project")
            #expect(throws: (any Error).self) { try reopened.child(named: "Project", matching: directory.identity) }
        }
    }

    @Test func rejectedChildPreservesSourceAndCleansPrivateCopy() throws {
        try workspace { root, drawer in
            let source = try drawer.createFolder(named: "source")
            _ = try drawer.createFolder(named: "destination")
            let original = root.appendingPathComponent("original")
            try Data([7]).write(to: original)
            try Data([8]).write(to: source.appendingPathComponent("regular"))
            try FileManager.default.createSymbolicLink(at: source.appendingPathComponent("link"), withDestinationURL: original)
            let rows = try drawer.list()
            let destination = try drawer.child(#require(rows.first { $0.name == "destination" }))
            let entry = try #require(rows.first { $0.name == "source" })
            #expect(throws: (any Error).self) { try drawer.transfer(entry, to: destination, move: false) }
            #expect(try destination.list(showHidden: true).isEmpty)
            #expect(try Data(contentsOf: original) == Data([7]))
            #expect(try Data(contentsOf: source.appendingPathComponent("regular")) == Data([8]))
        }
    }
}
