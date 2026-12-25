import Darwin
import Foundation

public enum PresetStoreError: Error, Equatable {
    case invalidName, duplicateName, invalidRules, full, changed, unavailable
}

/// Shared on-disk envelope, private permissions and stale-writer checks.
/// Domain rules are validated both before writing and after decoding.
struct PrivatePresetFile<Preset: Codable & Equatable> {
    let file: URL
    let maximumBytes: Int
    let validate: ([Preset]) throws -> Void

    private struct Library: Codable {
        let version: Int
        let presets: [Preset]
    }

    func load() throws -> [Preset] {
        guard file.isFileURL else { throw PresetStoreError.unavailable }
        let fd = open(file.path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK)
        guard fd >= 0 else {
            if errno == ENOENT { return [] }
            throw PresetStoreError.unavailable
        }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
              info.st_nlink == 1, info.st_uid == geteuid(), info.st_mode & 0o777 == 0o600,
              info.st_size > 0, info.st_size <= maximumBytes,
              let bytes = try handle.read(upToCount: Int(info.st_size) + 1), bytes.count == info.st_size,
              let library = try? JSONDecoder().decode(Library.self, from: bytes), library.version == 1 else {
            throw PresetStoreError.unavailable
        }
        try validate(library.presets)
        return library.presets
    }

    /// Lock a stable sibling, not the library inode replaced by every save.
    /// Leave the empty lock in place so waiting writers share the same inode.
    func save(_ presets: [Preset], replacing previous: [Preset]) throws {
        try validate(presets)
        let data = try JSONEncoder().encode(Library(version: 1, presets: presets))
        guard data.count <= maximumBytes else { throw PresetStoreError.full }
        guard file.isFileURL else { throw PresetStoreError.unavailable }
        let parent = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        let directory = try RenameDirectory(parent)
        let name = "." + file.lastPathComponent + ".lock"
        // Concurrent first saves must agree on which writer created the lock.
        // Only open an existing file after an exclusive create reports EEXIST.
        let flags = O_RDWR | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK
        var fd = openat(directory.fd, name, flags | O_CREAT | O_EXCL, 0o600)
        if fd < 0, errno == EEXIST {
            fd = openat(directory.fd, name, flags)
        }
        guard fd >= 0 else { throw PresetStoreError.unavailable }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size == 0,
              info.st_nlink == 1, info.st_uid == geteuid(), info.st_mode & 0o777 == 0o600 else {
            throw PresetStoreError.unavailable
        }
        while flock(fd, LOCK_EX) != 0 {
            guard errno == EINTR else { throw PresetStoreError.unavailable }
        }
        try directory.validatePath()
        guard try BatchRenameIdentity.at(name, in: directory.fd) == BatchRenameIdentity(info) else {
            throw PresetStoreError.unavailable
        }
        guard try load() == previous else { throw PresetStoreError.changed }
        try PrivateStoreFile.write(data, named: file.lastPathComponent, in: directory)
    }
}
