import Darwin
import Foundation

/// All fallible preparation, including private permissions, precedes replacement.
enum PrivateStoreFile {
    static func write(_ data: Data, to url: URL, setMode: (Int32, mode_t) -> Int32 = fchmod) throws {
        guard url.isFileURL else { throw CocoaError(.fileWriteUnsupportedScheme) }
        let parent = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        try write(data, named: url.lastPathComponent, in: RenameDirectory(parent), setMode: setMode)
    }

    static func write(_ data: Data, named target: String, in directory: RenameDirectory,
                      setMode: (Int32, mode_t) -> Int32 = fchmod) throws {
        try RenameNamePolicy.validateRestorationComponent(target)
        let name = ".filemint-store-" + UUID().uuidString
        let fd = openat(directory.fd, name, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw renamePOSIXError() }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        let identity = try BatchRenameIdentity.descriptor(fd)
        var published = false
        defer {
            if !published, (try? BatchRenameIdentity.at(name, in: directory.fd)) == identity {
                _ = unlinkat(directory.fd, name, 0)
            }
        }
        try handle.write(contentsOf: data)
        guard setMode(fd, 0o600) == 0 else { throw renamePOSIXError() }
        try handle.close()
        try directory.validatePath()
        guard try BatchRenameIdentity.at(name, in: directory.fd) == identity else { throw CocoaError(.fileWriteUnknown) }
        guard renameat(directory.fd, name, directory.fd, target) == 0 else { throw renamePOSIXError() }
        published = true
    }
}
