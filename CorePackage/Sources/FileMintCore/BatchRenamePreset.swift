import Darwin
import Foundation

/// Only effective rule parameters belong here. A preview, selection or name
/// list must never become part of the reusable library.
public struct BatchRenamePreset: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let name: String
    public let rules: [BatchRenameRule]
    public let order: BatchRenameOrder

    public init(id: UUID = UUID(), name: String, rules: [BatchRenameRule], order: BatchRenameOrder = .ascending) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.rules = rules
        self.order = order
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id && lhs.name.utf8.elementsEqual(rhs.name.utf8) && lhs.rules == rhs.rules && lhs.order == rhs.order
    }
}

public enum BatchRenamePresetError: Error, Equatable {
    case invalidName, duplicateName, invalidRules, full, changed, unavailable
}

public struct BatchRenamePresetStore: Sendable {
    public static let maximumCount = 32
    public static let maximumBytes = 4 * 1024 * 1024
    public let file: URL

    private struct Library: Codable {
        let version: Int
        let presets: [BatchRenamePreset]
    }

    public init(file: URL = FileMintStorage.directory.appendingPathComponent("batch-rename-presets.json")) {
        self.file = file
    }

    private func validate(_ presets: [BatchRenamePreset]) throws {
        guard presets.count <= Self.maximumCount else { throw BatchRenamePresetError.full }
        var ids = Set<UUID>(), names = Set<String>()
        for preset in presets {
            let name = preset.name
            guard (1...128).contains(name.utf8.count), name == name.trimmingCharacters(in: .whitespacesAndNewlines),
                  name.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil else {
                throw BatchRenamePresetError.invalidName
            }
            guard ids.insert(preset.id).inserted else { throw BatchRenamePresetError.unavailable }
            let key = name.folding(options: .caseInsensitive, locale: Locale(identifier: "en_US_POSIX"))
            guard names.insert(key).inserted else { throw BatchRenamePresetError.duplicateName }
            // Two is the smallest supported batch. Larger selections are checked at preview time.
            guard !preset.rules.isEmpty,
                  (try? BatchRenameRuleEngine.validate(preset.rules, rowCount: 2)) != nil else {
                throw BatchRenamePresetError.invalidRules
            }
        }
    }

    public func load() throws -> [BatchRenamePreset] {
        guard file.isFileURL else { throw BatchRenamePresetError.unavailable }
        let fd = open(file.path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK)
        guard fd >= 0 else {
            if errno == ENOENT { return [] }
            throw BatchRenamePresetError.unavailable
        }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
              info.st_nlink == 1, info.st_uid == geteuid(), info.st_mode & 0o777 == 0o600,
              info.st_size > 0, info.st_size <= Self.maximumBytes,
              let bytes = try handle.read(upToCount: Int(info.st_size) + 1), bytes.count == info.st_size,
              let library = try? JSONDecoder().decode(Library.self, from: bytes), library.version == 1 else {
            throw BatchRenamePresetError.unavailable
        }
        try validate(library.presets)
        return library.presets
    }

    /// Lock a stable sibling, not the library inode replaced by every save.
    /// Leave the empty lock in place so waiting writers share the same inode.
    public func save(_ presets: [BatchRenamePreset], replacing previous: [BatchRenamePreset]) throws {
        try validate(presets)
        let data = try JSONEncoder().encode(Library(version: 1, presets: presets))
        guard data.count <= Self.maximumBytes else { throw BatchRenamePresetError.full }
        guard file.isFileURL else { throw BatchRenamePresetError.unavailable }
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
        guard fd >= 0 else { throw BatchRenamePresetError.unavailable }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size == 0,
              info.st_nlink == 1, info.st_uid == geteuid(), info.st_mode & 0o777 == 0o600 else {
            throw BatchRenamePresetError.unavailable
        }
        while flock(fd, LOCK_EX) != 0 {
            guard errno == EINTR else { throw BatchRenamePresetError.unavailable }
        }
        try directory.validatePath()
        guard try BatchRenameIdentity.at(name, in: directory.fd) == BatchRenameIdentity(info) else {
            throw BatchRenamePresetError.unavailable
        }
        guard try load() == previous else { throw BatchRenamePresetError.changed }
        try PrivateStoreFile.write(data, named: file.lastPathComponent, in: directory)
    }
}
