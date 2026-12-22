import Darwin
import Foundation

/// Only metadata of the selected directory; never enumerates it or grants access.
public struct CreationDirectoryIdentity: Equatable, Sendable {
    let device: Int32
    let inode: UInt64
    let birthSeconds: Int64
    let birthNanos: Int64

    init(_ value: stat) {
        device = value.st_dev
        inode = value.st_ino
        birthSeconds = Int64(value.st_birthtimespec.tv_sec)
        birthNanos = Int64(value.st_birthtimespec.tv_nsec)
    }

    public static func capture(_ url: URL) throws -> Self {
        var value = stat()
        guard OpenWithPolicy.isLocalFileURL(url) else { throw FileMintError.destinationIsNotDirectory(url) }
        guard stat(url.path, &value) == 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
        guard value.st_mode & S_IFMT == S_IFDIR else { throw FileMintError.destinationIsNotDirectory(url) }
        return Self(value)
    }
}

/// Snapshot the entry and its content version in the same no-follow syscall.
/// A rename keeps the inode; an in-place edit can keep it too.
struct ReplacementVersion: Equatable, Sendable {
    let entry: BatchRenameIdentity
    let file: CreatedFileIdentity?
    let isDataless: Bool

    static func at(_ component: String, in directory: Int32) throws -> Self? {
        try RenameNamePolicy.validateRestorationComponent(component)
        var info = stat()
        guard fstatat(directory, component, &info, AT_SYMLINK_NOFOLLOW) == 0 else {
            if errno == ENOENT { return nil }
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
        let entry = BatchRenameIdentity(info)
        return Self(entry: entry, file: entry.isRegular ? CreatedFileIdentity(info) : nil,
                    isDataless: info.st_flags & UInt32(SF_DATALESS) != 0)
    }
}

/// Bind publication to the selected directory object. Opening a
/// search-only descriptor avoids requiring a read of directory contents.
enum PinnedCreationWriter {
    static func create(in directory: URL, expected: CreationDirectoryIdentity?, name: String, fileExtension: String?,
                       collision: NameCollisionStrategy, kind: CreatedContentKind, contentDependsOnName: Bool,
                       finderRoots: [URL]? = nil, finderVolumes: [FinderExternalVolume] = [],
                       replacement: FileReplacementTarget? = nil,
                       bytes: (String) throws -> Data) throws -> FileCreationResult {
        func validateScope() throws {
            guard let finderRoots else { return }
            switch FolderScope.directoryAccess(directory, in: finderRoots) {
            case .allowed: break
            case .requiresAuthorization: throw posix(EACCES)
            case .outsideScope: throw FolderScope.rejection(of: directory, in: finderRoots)
            }
        }
        try validateScope()
        guard FinderExternalVolume.areCurrent(finderVolumes) else { throw FileMintError.destinationChanged }
        let parent = open(directory.path, O_SEARCH | O_CLOEXEC | (expected == nil ? 0 : O_NOFOLLOW))
        guard parent >= 0 else {
            if errno == ENOTDIR { throw FileMintError.destinationIsNotDirectory(directory) }
            throw posix()
        }
        defer { close(parent) }
        var parentMetadata = stat()
        guard fstat(parent, &parentMetadata) == 0 else { throw posix() }
        let pinned = CreationDirectoryIdentity(parentMetadata)
        guard parentMetadata.st_mode & S_IFMT == S_IFDIR else { throw FileMintError.destinationIsNotDirectory(directory) }
        if let expected, pinned != expected {
            throw FileMintError.destinationChanged
        }
        func validatePath() throws {
            try validateScope()
            if !finderVolumes.isEmpty {
                guard finderVolumes.contains(where: {
                    FolderScope.contains(directory, in: [$0.root]) && $0.containsFileSystem(of: parent)
                }), FinderExternalVolume.areCurrent(finderVolumes) else { throw FileMintError.destinationChanged }
            }
            guard try CreationDirectoryIdentity.capture(directory) == pinned else { throw FileMintError.destinationChanged }
            if let finderRoots {
                let pinnedURL = try directoryURL(for: parent)
                guard FolderScope.containsResolvedDirectory(pinnedURL, in: finderRoots) else { throw FileMintError.outsideFinderScope }
            }
        }
        try validatePath()
        let first = directory.appendingPathComponent(FilenamePolicy.sanitizedFileName(name))
        let confirmedEntry: ReplacementVersion?
        if collision == .replace, kind == .text {
            let existing = try ReplacementVersion.at(first.lastPathComponent, in: parent)
            if let replacement {
                guard replacement.url.standardizedFileURL == first.standardizedFileURL,
                      replacement.directoryIdentity == pinned,
                      existing == replacement.entryIdentity else { throw FileMintError.replacementChanged }
            }
            guard existing?.entry.isDirectory != true else { throw FileMintError.destinationIsNotDirectory(first) }
            confirmedEntry = existing
        } else {
            confirmedEntry = nil
        }
        let stageName = ".FileMint-create-" + UUID().uuidString
        guard mkdirat(parent, stageName, 0o700) == 0 else { throw posix() }
        var stageMetadata = stat()
        guard fstatat(parent, stageName, &stageMetadata, AT_SYMLINK_NOFOLLOW) == 0 else { throw posix() }
        let stage = openat(parent, stageName, O_SEARCH | O_NOFOLLOW | O_CLOEXEC)
        guard stage >= 0 else {
            let error = posix()
            var current = stat()
            if fstatat(parent, stageName, &current, AT_SYMLINK_NOFOLLOW) == 0,
               current.st_dev == stageMetadata.st_dev, current.st_ino == stageMetadata.st_ino {
                _ = unlinkat(parent, stageName, AT_REMOVEDIR)
            }
            throw error
        }
        var openedStage = stat()
        guard fstat(stage, &openedStage) == 0 else { let error = posix(); close(stage); throw error }
        guard openedStage.st_dev == stageMetadata.st_dev, openedStage.st_ino == stageMetadata.st_ino else {
            close(stage)
            throw FileMintError.destinationChanged
        }
        defer {
            // Clean only the exact private directory this invocation created.
            var current = stat()
            if fstatat(parent, stageName, &current, AT_SYMLINK_NOFOLLOW) == 0,
               current.st_dev == stageMetadata.st_dev, current.st_ino == stageMetadata.st_ino {
                _ = unlinkat(parent, stageName, AT_REMOVEDIR)
            }
            close(stage)
        }
        let output = openat(stage, "output", O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o666)
        guard output >= 0 else { throw posix() }
        defer { close(output) }
        var original = stat()
        guard fstat(output, &original) == 0 else { throw posix() }
        func ownsOutput() -> Bool {
            var current = stat()
            return fstatat(stage, "output", &current, AT_SYMLINK_NOFOLLOW) == 0 &&
                current.st_dev == original.st_dev && current.st_ino == original.st_ino
        }
        var published = false
        defer { if !published && ownsOutput() { _ = unlinkat(stage, "output", 0) } }
        func stageBytes(for target: URL) throws -> CreatedFileIdentity {
            let data = try bytes(target.lastPathComponent)
            guard ftruncate(output, 0) == 0, lseek(output, 0, SEEK_SET) >= 0 else { throw posix() }
            try data.withUnsafeBytes { buffer in
                var offset = 0
                while offset < buffer.count {
                    let count = write(output, buffer.baseAddress!.advanced(by: offset), buffer.count - offset)
                    if count < 0 && errno == EINTR { continue }
                    guard count > 0 else { throw posix(count == 0 ? EIO : errno) }
                    offset += count
                }
            }
            var written = stat()
            guard fstat(output, &written) == 0 else { throw posix() }
            return CreatedFileIdentity(written)
        }
        var index = 1
        var identity = try stageBytes(for: first)
        if let confirmedEntry {
            try replace(confirmedEntry, at: first.lastPathComponent, parent: parent, stage: stage,
                        stageURL: directory.appendingPathComponent(stageName, isDirectory: true)) {
                try validatePath()
                guard ownsOutput() else { throw FileMintError.destinationChanged }
            }
            published = true
            return FileCreationResult(createdURL: first, usedCollisionFallback: false, identity: identity, contentKind: kind)
        }
        while true {
            let target = FilenamePolicy.candidateURL(for: first, index: index, fileExtension: fileExtension)
            if index > 1 && contentDependsOnName { identity = try stageBytes(for: target) }
            try validatePath()
            guard ownsOutput() else { throw FileMintError.destinationChanged }
            if try publishExclusive(from: stage, "output", to: parent, target.lastPathComponent) {
                published = true
                return FileCreationResult(createdURL: target, usedCollisionFallback: index > 1,
                                          identity: identity, contentKind: kind)
            }
            // The name is taken.
            if collision == .increment { index += 1; continue }
            let entry = try? ReplacementVersion.at(target.lastPathComponent, in: parent)
            let replacement = entry.flatMap { entry in
                entry.entry.isDirectory ? nil : FileReplacementTarget(url: target, directoryIdentity: pinned, entryIdentity: entry)
            }
            throw FileMintError.fileAlreadyExists(target, replacement: replacement)
        }
    }

    /// Publish `source/name` under `target` without replacing an existing entry.
    /// Returns `false` when the target already exists.
    ///
    /// `renameatx_np(RENAME_EXCL)` is the atomic fast path on APFS/HFS+. Network
    /// filesystems such as smbfs reject it with ENOTSUP (their `linkat` is also
    /// unsupported), so fall back to reserving the name exclusively and then
    /// replacing our own reservation with `renameat`.
    private static func publishExclusive(from source: Int32, _ name: String,
                                         to target: Int32, _ targetName: String) throws -> Bool {
        if renameatx_np(source, name, target, targetName, UInt32(RENAME_EXCL)) == 0 { return true }
        var failure = errno
        if failure == EEXIST { return false }
        guard failure == ENOTSUP || failure == ENOSYS else { throw posix(failure) }

        let reservation = openat(target, targetName,
                                 O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o666)
        if reservation < 0 {
            failure = errno
            if failure == EEXIST { return false }
            throw posix(failure)
        }
        var reserved = stat()
        let ownsReservation = fstat(reservation, &reserved) == 0
        close(reservation)
        if renameat(source, name, target, targetName) == 0 { return true }
        failure = errno
        if ownsReservation {
            var current = stat()
            if fstatat(target, targetName, &current, AT_SYMLINK_NOFOLLOW) == 0,
               current.st_dev == reserved.st_dev, current.st_ino == reserved.st_ino {
                _ = unlinkat(target, targetName, 0)
            }
        }
        throw posix(failure)
    }

    /// Both creation and package export stage a complete "output". Claim the old
    /// name privately and restore exclusively on any failed publication.
    static func replace(_ version: ReplacementVersion, at component: String, parent: Int32,
                        stage: Int32, stageURL: URL, validate: () throws -> Void) throws {
        let previous = "previous"
        func recoveryError() -> FileMintError {
            let directory = (try? directoryURL(for: stage)) ?? stageURL
            return .replacementRecoveryRequired(directory.appendingPathComponent(previous))
        }
        try validate()
        guard try ReplacementVersion.at(component, in: parent) == version else { throw FileMintError.replacementChanged }
        do { try renameExclusive(from: component, in: parent, to: previous, in: stage) }
        catch let error as NSError where error.domain == NSPOSIXErrorDomain && error.code == ENOENT {
            throw FileMintError.replacementChanged
        }
        do {
            try validate()
            guard try ReplacementVersion.at(previous, in: stage) == version else { throw FileMintError.replacementChanged }
            try renameExclusive(from: "output", in: stage, to: component, in: parent)
        } catch {
            do { try renameExclusive(from: previous, in: stage, to: component, in: parent) }
            catch { throw recoveryError() }
            throw error
        }
        // A writer with an open descriptor can still modify the claimed object.
        guard (try? ReplacementVersion.at(previous, in: stage)) == version,
              unlinkat(stage, previous, 0) == 0 else { throw recoveryError() }
    }

    private static func directoryURL(for descriptor: Int32) throws -> URL {
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        let result = path.withUnsafeMutableBufferPointer { fcntl(descriptor, F_GETPATH, $0.baseAddress!) }
        guard result == 0 else { throw posix() }
        return path.withUnsafeBufferPointer {
            URL(fileURLWithFileSystemRepresentation: $0.baseAddress!, isDirectory: true, relativeTo: nil)
        }
    }

    private static func posix(_ code: Int32 = errno) -> NSError {
        NSError(domain: NSPOSIXErrorDomain, code: Int(code))
    }
}
