import Darwin
import Dispatch
import Foundation

public struct FileDrawerEntry: Identifiable, Hashable, Sendable {
    public var id: URL { url }
    public let url: URL
    public let name: String
    public let isDirectory: Bool
    public let isRegular: Bool
    public let isPackage: Bool
    public let isLink: Bool
    public let isOffline: Bool
    public let size: Int64?
    public let modified: Date?
    public var canEnterDirectory: Bool { isDirectory && !isPackage && !isLink && !isOffline }
    public var canPreview: Bool { isRegular && !isPackage && !isLink && !isOffline }
    fileprivate let identity: BatchRenameIdentity
    fileprivate let parentIdentity: BatchRenameIdentity

    /// Display metadata may change while the same directory entry remains selected.
    public func isSameItem(as other: Self, at destination: URL? = nil) -> Bool {
        url == (destination ?? other.url) && identity == other.identity && parentIdentity == other.parentIdentity
    }

    public func isSameDirectory(as directory: FileDrawerDirectory) -> Bool {
        url == directory.url && identity == directory.identity
    }
}

public enum FileDrawerTransferError: Error, Equatable, Sendable {
    case crossVolumeMove
}

public struct FileDrawerTrashReceipt: Sendable {
    public let originalURL: URL
    public let directory: FileDrawerDirectory
    fileprivate let trashed: URL
    fileprivate let identity: BatchRenameIdentity
}

/// A captured directory within a user-selected root. The caller retains the sandbox
/// grant and runs these synchronous operations on its worker. Descriptors bind
/// mutations to the selected directory even if its pathname is replaced.
public final class FileDrawerDirectory: Sendable {
    private let handle: RenameDirectory
    private let parent: FileDrawerDirectory?
    fileprivate let caseSensitiveNames: Bool
    public let rootURL: URL
    public var url: URL { handle.url }
    public var identity: BatchRenameIdentity { handle.identity }

    public init(root: URL) throws {
        guard OpenWithPolicy.isLocalFileURL(root) else { throw FileMoveError.invalidDestination }
        let path = root.standardizedFileURL
        let canonical = path.path == "/" ? path : path.deletingLastPathComponent().resolvingSymlinksInPath()
            .appendingPathComponent(path.lastPathComponent, isDirectory: true)
        guard let identity = try BatchRenameIdentity.path(canonical), identity.isDirectory,
              try canonical.resourceValues(forKeys: [.isPackageKey]).isPackage != true,
              !FolderScope.contains(canonical, in: [FileMintStorage.directory.resolvingSymlinksInPath()]) else {
            throw FileMoveError.invalidDestination
        }
        handle = try RenameDirectory(canonical, expected: identity)
        caseSensitiveNames = fpathconf(handle.fd, _PC_CASE_SENSITIVE) == 1
        rootURL = canonical
        parent = nil
        try validate()
    }

    private init(parent: FileDrawerDirectory, entry: FileDrawerEntry) throws {
        self.parent = parent
        rootURL = parent.rootURL
        handle = try RenameDirectory(parent: parent.handle, component: entry.name, expected: entry.identity)
        caseSensitiveNames = fpathconf(handle.fd, _PC_CASE_SENSITIVE) == 1
        try validate()
    }

    public func validate() throws {
        if let parent {
            try parent.validate()
            guard try BatchRenameIdentity.at(url.lastPathComponent, in: parent.handle.fd) == handle.identity else {
                throw FileMoveError.sourceChanged
            }
        }
        try handle.validatePath()
        guard url.resolvingSymlinksInPath().standardizedFileURL.path == url.standardizedFileURL.path,
              !FolderScope.contains(url, in: [FileMintStorage.directory.resolvingSymlinksInPath()]) else {
            throw FileMoveError.invalidDestination
        }
    }

    public func validate(_ entry: FileDrawerEntry) throws {
        try validate()
        guard entry.parentIdentity == handle.identity,
              entry.url.deletingLastPathComponent().path == url.path,
              try BatchRenameIdentity.at(entry.name, in: handle.fd) == entry.identity else {
            throw FileMoveError.sourceChanged
        }
    }

    public func child(_ entry: FileDrawerEntry) throws -> FileDrawerDirectory {
        try validate(entry)
        guard entry.canEnterDirectory else {
            throw FileMoveError.invalidDestination
        }
        return try FileDrawerDirectory(parent: self, entry: entry)
    }

    public func child(named name: String, matching identity: BatchRenameIdentity? = nil) throws -> FileDrawerDirectory {
        try RenameNamePolicy.validateRestorationComponent(name)
        try validate()
        guard let entry = try readEntry(named: name, showHidden: true), identity == nil || entry.identity == identity else {
            throw FileMoveError.sourceChanged
        }
        return try child(entry)
    }

    public func list(showHidden: Bool = false) throws -> [FileDrawerEntry] {
        try validate()
        var result: [FileDrawerEntry] = []
        try Self.enumerate(handle.fd) { name in
            try Task.checkCancellation()
            if !showHidden && name.hasPrefix(".") { return }
            if let entry = try readEntry(named: name, showHidden: showHidden) { result.append(entry) }
        }
        try validate()
        return result
    }

    /// An inactive source for entry changes in this captured directory.
    public func makeEntryChangeSource(queue: DispatchQueue) -> any DispatchSourceFileSystemObject {
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: handle.fd, eventMask: .write, queue: queue)
        source.setCancelHandler { [handle] in withExtendedLifetime(handle) {} }
        return source
    }

    /// Refresh one visible row before consuming it. In particular, size and
    /// placeholder status can change without changing the file's identity.
    public func refreshed(_ entry: FileDrawerEntry) throws -> FileDrawerEntry {
        try validate(entry)
        guard let current = try readEntry(named: entry.name, showHidden: true),
              current.identity == entry.identity else { throw FileMoveError.sourceChanged }
        try validate(current)
        return current
    }

    private func readEntry(named name: String, showHidden: Bool) throws -> FileDrawerEntry? {
        var metadata = stat()
        guard fstatat(handle.fd, name, &metadata, AT_SYMLINK_NOFOLLOW) == 0 else {
            if errno == ENOENT { return nil }
            throw renamePOSIXError()
        }
        let identity = BatchRenameIdentity(metadata)
        let item = url.appendingPathComponent(name, isDirectory: identity.isDirectory)
        let ordinary = identity.isRegular || identity.isDirectory
        let values = ordinary ? try? item.resourceValues(forKeys: [.isPackageKey, .isAliasFileKey,
            .isHiddenKey, .ubiquitousItemDownloadingStatusKey]) : nil
        if !showHidden && values?.isHidden == true { return nil }
        guard try BatchRenameIdentity.at(name, in: handle.fd) == identity else { return nil }
        return FileDrawerEntry(url: item, name: name, isDirectory: identity.isDirectory,
            isRegular: identity.isRegular, isPackage: values?.isPackage ?? ordinary,
            isLink: identity.kind == UInt16(S_IFLNK) || values?.isAliasFile == true,
            isOffline: metadata.st_flags & UInt32(SF_DATALESS) != 0 || values?.ubiquitousItemDownloadingStatus == .notDownloaded,
            size: identity.isRegular ? metadata.st_size : nil, modified: Date(timeIntervalSince1970:
                Double(metadata.st_mtimespec.tv_sec) + Double(metadata.st_mtimespec.tv_nsec) / 1e9),
            identity: identity, parentIdentity: handle.identity)
    }

    private static func enumerate(_ fd: Int32, body: (String) throws -> Void) throws {
        // Opening "." gets an independent stream position for each refresh.
        let independent = openat(fd, ".", O_RDONLY | O_CLOEXEC | O_DIRECTORY)
        guard independent >= 0 else { throw renamePOSIXError() }
        guard let stream = fdopendir(independent) else {
            let error = renamePOSIXError(); close(independent); throw error
        }
        defer { closedir(stream) }
        while true {
            errno = 0
            guard let entry = readdir(stream) else {
                if errno != 0 { throw renamePOSIXError() }
                return
            }
            let length = Int(entry.pointee.d_namlen)
            let name = withUnsafeBytes(of: &entry.pointee.d_name) {
                String(bytes: $0.prefix(length), encoding: .utf8)
            }
            guard let name else { throw CocoaError(.fileReadInapplicableStringEncoding) }
            if name != ".", name != ".." { try body(name) }
        }
    }

    private func validateNewName(_ name: String) throws {
        try RenameNamePolicy.validateRestorationComponent(name)
        guard name == FilenamePolicy.sanitizedFileName(name), name.utf8.count <= 255 else {
            throw CocoaError(.fileWriteInvalidFileName)
        }
    }

    @discardableResult public func createFolder(named name: String) throws -> URL {
        try validateNewName(name)
        try validate()
        guard mkdirat(handle.fd, name, 0o777) == 0 else { throw renamePOSIXError() }
        return url.appendingPathComponent(name, isDirectory: true)
    }

    private func validateAction(_ entry: FileDrawerEntry) throws {
        try validate(entry)
        let store = FileMintStorage.directory.resolvingSymlinksInPath()
        guard (entry.isRegular || entry.isDirectory), !entry.isLink,
              !FolderScope.contains(entry.url, in: [store]),
              !(entry.isDirectory && FolderScope.contains(store, in: [entry.url])) else { throw FileInfoError.unsupported }
    }

    @discardableResult public func rename(_ entry: FileDrawerEntry, to name: String) throws -> URL {
        try rename(entry, to: name, beforeClaim: {})
    }

    @discardableResult func rename(_ entry: FileDrawerEntry, to name: String, beforeClaim: () throws -> Void) throws -> URL {
        try validateNewName(name)
        try validateAction(entry)
        let target = url.appendingPathComponent(name, isDirectory: entry.isDirectory)
        if entry.name.utf8.elementsEqual(name.utf8) { return target }
        try moveEntry(entry, into: self, named: name, beforeClaim: beforeClaim)
        return target
    }

    private func moveEntry(_ entry: FileDrawerEntry, into destination: FileDrawerDirectory, named name: String,
                           beforeClaim: () throws -> Void) throws {
        let target = destination.url.appendingPathComponent(name, isDirectory: entry.isDirectory)
        try Self.coordinated(entry.url, options: .forMoving, target: target) {
            try self.validateAction(entry)
            try destination.validate()
            try self.withClaim(entry, beforeClaim: beforeClaim) { stage, _ in
                try destination.validate()
                try renameExclusive(from: entry.name, in: stage.fd, to: name, in: destination.handle.fd)
            }
        }
    }

    /// Run on the complete selection before performing the first mutation.
    public func validateTransfer(_ entries: [FileDrawerEntry], to destination: FileDrawerDirectory, move: Bool) throws {
        try destination.validate()
        for entry in entries {
            try validateAction(entry)
            if move && (entry.identity.device != destination.identity.device || handle.identity.device != destination.identity.device) {
                throw FileDrawerTransferError.crossVolumeMove
            }
            if entry.isDirectory {
                // Identity checks catch case-insensitive spellings and volume aliases.
                var ancestor = destination.url
                while true {
                    if try BatchRenameIdentity.path(ancestor) == entry.identity { throw FileMoveError.invalidDestination }
                    if ancestor.path == "/" { break }
                    ancestor.deleteLastPathComponent()
                }
            }
            if handle.identity == destination.identity {
                if move { throw FileMoveError.invalidDestination }
            } else if try BatchRenameIdentity.at(entry.name, in: destination.handle.fd) != nil {
                throw FileMoveError.destinationExists
            }
            if !move && entry.isOffline { throw FileInfoError.placeholder }
        }
    }

    public func transfer(_ entry: FileDrawerEntry, to destination: FileDrawerDirectory, move: Bool) throws {
        try transfer(entry, to: destination, move: move, beforeClaim: {})
    }

    func transfer(_ entry: FileDrawerEntry, to destination: FileDrawerDirectory, move: Bool,
                  publisher: StagedFilePublisher = .init(), beforeClaim: () throws -> Void) throws {
        try validateTransfer([entry], to: destination, move: move)
        if move {
            try moveEntry(entry, into: destination, named: entry.name, beforeClaim: beforeClaim)
            return
        }
        let stage = try destination.makeStage()
        defer { destination.removeEmptyStage(stage) }
        let staged = try Self.copyEntry(entry.name, from: handle.fd, to: stage.fd, expected: entry.identity)
        defer { staged.discard(in: stage.fd) }
        try validate(entry)
        func publish(_ name: String) throws {
            try destination.validate()
            guard try BatchRenameIdentity.at(entry.name, in: stage.fd) == staged.identity else { throw FileMoveError.sourceChanged }
            try publisher.publish(entry.name, in: stage.fd, expected: staged.identity, to: name,
                                  in: destination.handle.fd, preservingMetadata: true)
        }
        if handle.identity == destination.identity {
            var index = 2
            while true {
                let name = entry.isDirectory ? entry.name + " " + String(index)
                    : FilenamePolicy.candidateURL(for: entry.url, index: index).lastPathComponent
                do {
                    try publish(name)
                    break
                } catch let error as NSError where error.domain == NSPOSIXErrorDomain && error.code == Int(EEXIST) {
                    index += 1
                }
            }
        } else {
            try publish(entry.name)
        }
    }

    /// Keep the names and identities actually created, never discover new
    /// cleanup candidates by enumerating staging after a failed transfer.
    private struct StagedCopy {
        let name: String
        var identity: BatchRenameIdentity
        var children: [StagedCopy] = []

        func discard(in parent: Int32) {
            if identity.isDirectory {
                let fd = openat(parent, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
                guard fd >= 0 else { return }
                defer { close(fd) }
                guard (try? BatchRenameIdentity.descriptor(fd)) == identity else { return }
                for child in children { child.discard(in: fd) }
            }
            guard (try? BatchRenameIdentity.at(name, in: parent)) == identity else { return }
            _ = unlinkat(parent, name, identity.isDirectory ? AT_REMOVEDIR : 0)
        }
    }

    /// FDs pin the actual input and output at each level. Recursion happens
    /// only for an explicit directory copy. Special nodes and links never open.
    private static func copyEntry(_ name: String, from source: Int32, to target: Int32,
                                  expected: BatchRenameIdentity) throws -> StagedCopy {
        guard expected.isRegular || expected.isDirectory else { throw FileInfoError.unsupported }
        try Task.checkCancellation()
        let input = openat(source, name, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK | (expected.isDirectory ? O_DIRECTORY : 0))
        guard input >= 0 else { throw renamePOSIXError() }
        defer { close(input) }
        var before = stat()
        guard fstat(input, &before) == 0 else { throw renamePOSIXError() }
        guard BatchRenameIdentity(before) == expected else { throw FileMoveError.sourceChanged }
        guard before.st_flags & UInt32(SF_DATALESS) == 0 else { throw FileInfoError.placeholder }
        let output: Int32
        if expected.isDirectory {
            guard mkdirat(target, name, 0o700) == 0 else { throw renamePOSIXError() }
            output = openat(target, name, O_RDONLY | O_CLOEXEC | O_DIRECTORY | O_NOFOLLOW)
        } else {
            output = openat(target, name, O_RDWR | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        }
        guard output >= 0 else { throw renamePOSIXError() }
        defer { close(output) }
        var staged = StagedCopy(name: name, identity: try BatchRenameIdentity.descriptor(output))
        var complete = false
        defer {
            if !complete { staged.discard(in: target) }
        }
        if expected.isDirectory {
            try enumerate(input) { child in
                guard let id = try BatchRenameIdentity.at(child, in: input) else { throw FileMoveError.sourceChanged }
                staged.children.append(try copyEntry(child, from: input, to: output, expected: id))
            }
        }
        let flags = copyfile_flags_t(expected.isDirectory ? COPYFILE_METADATA : COPYFILE_ALL)
        let failure = fcopyfile(input, output, nil, flags) == 0 ? nil : renamePOSIXError()
        // COPYFILE_METADATA can change the birth time, including on failure.
        staged.identity = try BatchRenameIdentity.descriptor(output)
        if let failure { throw failure }
        var after = stat()
        guard fstat(input, &after) == 0, FileInfoStamp(before) == FileInfoStamp(after),
              try BatchRenameIdentity.at(name, in: source) == expected else { throw FileMoveError.sourceChanged }
        complete = true
        return staged
    }

    public func trash(_ entry: FileDrawerEntry) throws -> FileDrawerTrashReceipt? {
        try trash(entry) { source in
            var result: NSURL?
            try FileManager.default.trashItem(at: source, resultingItemURL: &result)
            return result as URL?
        }
    }

    func trash(_ entry: FileDrawerEntry, recycle: (URL) throws -> URL?) throws -> FileDrawerTrashReceipt? {
        try validateAction(entry)
        return try Self.coordinated(entry.url, options: .forDeleting) {
            try self.validateAction(entry)
            let recycled = try self.withClaim(entry) { _, staged in try recycle(staged) }
            guard let trashURL = recycled,
                  (try? BatchRenameIdentity.path(trashURL)) == entry.identity else { return nil }
            return FileDrawerTrashReceipt(originalURL: entry.url, directory: self, trashed: trashURL, identity: entry.identity)
        }
    }

    /// A path can be replaced by a writer outside NSFileCoordinator. Check the
    /// object we actually claimed and restore it exclusively on any failure.
    private func withClaim<T>(_ entry: FileDrawerEntry, beforeClaim: () throws -> Void = {},
                              perform: (RenameDirectory, URL) throws -> T) throws -> T {
        let stage = try makeStage()
        defer { removeEmptyStage(stage) }
        let staged = stage.url.appendingPathComponent(entry.name, isDirectory: entry.isDirectory)
        try beforeClaim()
        do { try renameExclusive(from: entry.name, in: handle.fd, to: entry.name, in: stage.fd) }
        catch let error as NSError where error.domain == NSPOSIXErrorDomain && error.code == ENOENT {
            throw FileMoveError.sourceChanged
        }
        do {
            try validate()
            try stage.validatePath()
            guard try BatchRenameIdentity.at(entry.name, in: stage.fd) == entry.identity else {
                throw FileMoveError.sourceChanged
            }
            return try perform(stage, staged)
        } catch {
            do {
                if try BatchRenameIdentity.at(entry.name, in: stage.fd) != nil {
                    try renameExclusive(from: entry.name, in: stage.fd, to: entry.name, in: handle.fd)
                }
            } catch { throw FileMoveError.recoveryRequired(staged) }
            throw error
        }
    }

    public func restore(_ receipt: FileDrawerTrashReceipt) throws {
        guard receipt.directory === self else { throw FileMoveError.invalidDestination }
        let trashParent = try RenameDirectory(receipt.trashed.deletingLastPathComponent())
        let name = receipt.trashed.lastPathComponent
        try Self.coordinated(receipt.trashed, options: .forMoving, target: receipt.originalURL) {
            try self.validate()
            try trashParent.validatePath()
            guard try BatchRenameIdentity.at(name, in: trashParent.fd) == receipt.identity else {
                throw FileMoveError.sourceChanged
            }
            try renameExclusive(from: name, in: trashParent.fd, to: receipt.originalURL.lastPathComponent, in: self.handle.fd)
        }
    }

    private static func coordinated<T>(_ source: URL, options: NSFileCoordinator.WritingOptions,
                                       target: URL? = nil, _ action: () throws -> T) throws -> T {
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var error: NSError?
        var result: Result<T, Error>?
        if let target {
            coordinator.coordinate(writingItemAt: source, options: options, writingItemAt: target, options: [], error: &error) { src, dst in
                result = Result {
                    guard src.standardizedFileURL.path == source.standardizedFileURL.path,
                          dst.standardizedFileURL.path == target.standardizedFileURL.path else { throw FileMoveError.sourceChanged }
                    let value = try action()
                    coordinator.item(at: src, didMoveTo: dst)
                    return value
                }
            }
        } else {
            coordinator.coordinate(writingItemAt: source, options: options, error: &error) { src in
                result = Result {
                    guard src.standardizedFileURL.path == source.standardizedFileURL.path else { throw FileMoveError.sourceChanged }
                    return try action()
                }
            }
        }
        if let result { return try result.get() }
        throw error ?? CocoaError(.fileWriteUnknown) as NSError
    }

    private func makeStage() throws -> RenameDirectory {
        try validate()
        let name = ".FileMint-drawer-" + UUID().uuidString
        guard mkdirat(handle.fd, name, 0o700) == 0 else { throw renamePOSIXError() }
        guard let id = try BatchRenameIdentity.at(name, in: handle.fd) else { throw FileMoveError.sourceChanged }
        do { return try RenameDirectory(parent: handle, component: name, expected: id) }
        catch {
            if (try? BatchRenameIdentity.at(name, in: handle.fd)) == id { _ = unlinkat(handle.fd, name, AT_REMOVEDIR) }
            throw error
        }
    }

    private func removeEmptyStage(_ stage: RenameDirectory) {
        let name = stage.url.lastPathComponent
        if (try? BatchRenameIdentity.at(name, in: handle.fd)) == stage.identity {
            _ = unlinkat(handle.fd, name, AT_REMOVEDIR)
        }
    }
}

public enum FileDrawerCollectionError: Error, Equatable, Sendable {
    case full, staleEntry, unsupported, duplicateNames, sameFolder
}

public enum FileDrawerCollectionSort: Sendable {
    case added, name, kind
}

/// Retain the caller's sandbox grant with each pinned directory. Neither a
/// selection nor a URL alone is authority to export or copy the current occupant.
public struct FileDrawerCollection<Grant: Sendable>: Sendable {
    public struct Item: Identifiable, Sendable {
        public var id: URL { entry.url }
        public let directory: FileDrawerDirectory
        public let entry: FileDrawerEntry
        public let grant: Grant
    }

    public static var capacity: Int { 100 }
    private var added: [Item] = []
    public private(set) var items: [Item] = []
    public private(set) var sort: FileDrawerCollectionSort = .added
    public init() {}

    /// Derive the one displayed and exported sequence from capture order. Stable
    /// sorting keeps same-name items from different folders in their original order.
    public mutating func order(by sort: FileDrawerCollectionSort) {
        self.sort = added.isEmpty ? .added : sort
        guard self.sort != .added else { items = added; return }
        let locale = Locale.current
        items = added.sorted { left, right in
            if sort == .kind {
                let lhs = left.entry.kindKey(locale: locale), rhs = right.entry.kindKey(locale: locale)
                if lhs != rhs { return lhs < rhs }
            }
            return left.entry.precedesByName(right.entry)
        }
    }

    /// A rejected batch leaves earlier captures untouched. The drawer validates
    /// each incoming entry on the action worker before updating this value.
    @discardableResult
    public mutating func add(_ entries: [FileDrawerEntry], from directory: FileDrawerDirectory, grant: Grant) throws -> Int {
        // The same entry can have several URL spellings. Keep distinct hard
        // links by keying on parent and name, then check the captured object.
        func key(_ entry: FileDrawerEntry) -> Data {
            RenameNamePolicy.namespaceKey(entry.name, caseSensitive: directory.caseSensitiveNames)
        }
        var known = [Data: BatchRenameIdentity]()
        for item in items where item.directory.identity == directory.identity {
            known[key(item.entry)] = item.entry.identity
        }
        let paths = Set(items.map(\.id))
        var additions: [Item] = []
        for entry in entries {
            guard (entry.canPreview || entry.canEnterDirectory), entry.parentIdentity == directory.identity,
                  entry.url.deletingLastPathComponent().path == directory.url.path else {
                throw FileDrawerCollectionError.unsupported
            }
            let name = key(entry)
            if let previous = known[name] {
                guard previous == entry.identity else { throw FileDrawerCollectionError.staleEntry }
                continue
            }
            // A newly opened replacement parent can have the same URL.
            guard !paths.contains(entry.url) else { throw FileDrawerCollectionError.staleEntry }
            guard items.count + additions.count < Self.capacity else { throw FileDrawerCollectionError.full }
            known[name] = entry.identity
            additions.append(Item(directory: directory, entry: entry, grant: grant))
        }
        added += additions
        order(by: sort)
        return additions.count
    }

    public mutating func remove(where predicate: (Item) -> Bool) {
        added.removeAll(where: predicate)
        order(by: sort)
    }

    /// Validate the entire selection before publishing the first URL or copy.
    public func validate(forCopyTo target: FileDrawerDirectory? = nil) throws {
        var names = Set<Data>()
        guard !items.isEmpty else { throw FileDrawerCollectionError.unsupported }
        for item in items {
            try Task.checkCancellation()
            do { try item.directory.validateCollectionEntry(item.entry) }
            catch { throw FileDrawerCollectionError.staleEntry }
            if let target {
                guard target.identity != item.directory.identity else { throw FileDrawerCollectionError.sameFolder }
                guard names.insert(RenameNamePolicy.namespaceKey(item.entry.name, caseSensitive: target.caseSensitiveNames)).inserted
                else { throw FileDrawerCollectionError.duplicateNames }
                try item.directory.validateTransfer([item.entry], to: target, move: false)
            }
        }
    }
}

extension FileDrawerDirectory {
    /// A package or placeholder can still be moved inside the drawer, but
    /// must not expose any part of a mixed selection to another application.
    public func canExportDrag(_ entries: [FileDrawerEntry]) throws -> Bool {
        var exportable = !entries.isEmpty
        for entry in entries {
            try Task.checkCancellation()
            let current = try refreshed(entry)
            try validateAction(current)
            if !current.canEnterDirectory && !current.canPreview { exportable = false }
        }
        return exportable
    }

    public func validateCollectionEntry(_ entry: FileDrawerEntry) throws {
        guard try canExportDrag([entry]) else { throw FileDrawerCollectionError.unsupported }
    }
}
