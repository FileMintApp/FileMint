import Darwin
import Foundation

/// For completed, privately staged outputs only. The caller retains cleanup of
/// the stage. Never use a link/copy to claim or restore an existing user entry.
package struct StagedFilePublisher: Sendable {
    package init() {}

    package var rename: @Sendable (Int32, String, Int32, String) throws -> Void = { source, name, parent, target in
        try renameExclusive(from: name, in: source, to: target, in: parent)
    }
    package var link: @Sendable (Int32, String, Int32, String) throws -> Void = { source, name, parent, target in
        guard linkat(source, name, parent, target, 0) == 0 else { throw renamePOSIXError() }
    }
    var copy: @Sendable (Int32, Int32, copyfile_flags_t) throws -> Void = { input, output, flags in
        guard fcopyfile(input, output, nil, flags) == 0 else { throw renamePOSIXError() }
    }

    package static func unsupported(_ error: Error) -> Bool {
        let e = error as NSError
        return e.domain == NSPOSIXErrorDomain && [Int(ENOTSUP), Int(EOPNOTSUPP), Int(ENOSYS)].contains(e.code)
    }

    /// A rename or link keeps the staged identity. Only a descriptor copy
    /// returns a new receipt. EEXIST is propagated only before acquiring a name.
    @discardableResult
    package func publish(_ name: String, in source: Int32, expected: BatchRenameIdentity,
                         to target: String, in parent: Int32, preservingMetadata: Bool = false) throws -> CreatedFileIdentity? {
        try RenameNamePolicy.validateRestorationComponent(name)
        try RenameNamePolicy.validateRestorationComponent(target)
        do {
            try rename(source, name, parent, target)
            return nil
        } catch {
            guard expected.isRegular, Self.unsupported(error) else { throw error }
        }

        guard let staged = try ReplacementVersion.at(name, in: source), staged.entry == expected,
              let version = staged.file, !staged.isDataless else { throw FileMintError.destinationChanged }
        do {
            try link(source, name, parent, target)
        } catch {
            guard Self.unsupported(error) else { throw error }
            return try copyExclusive(name, in: source, version: version, to: target, in: parent,
                                     preservingMetadata: preservingMetadata)
        }
        guard try ReplacementVersion.at(target, in: parent) == staged else { throw FileMintError.destinationChanged }
        return nil
    }

    private func copyExclusive(_ name: String, in source: Int32, version: CreatedFileIdentity,
                               to target: String, in parent: Int32, preservingMetadata: Bool) throws -> CreatedFileIdentity {
        let input = openat(source, name, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC)
        guard input >= 0 else { throw renamePOSIXError() }
        defer { close(input) }
        var info = stat()
        guard fstat(input, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
              CreatedFileIdentity(info) == version else { throw FileMintError.destinationChanged }

        // Some SMB servers support neither exclusive rename nor hard links.
        // Write only through this fresh FD. Even an identity check followed by
        // unlinkat/renameat could delete a different writer's replacement.
        let output = openat(parent, target, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC,
                            preservingMetadata ? 0o600 : 0o666)
        guard output >= 0 else { throw renamePOSIXError() }
        var closed = false
        defer { if !closed { close(output) } }
        do {
            try copy(input, output, copyfile_flags_t(preservingMetadata ? COPYFILE_ALL : COPYFILE_DATA))
            guard fstat(input, &info) == 0, CreatedFileIdentity(info) == version,
                  fstat(output, &info) == 0, info.st_size == version.size else { throw PublicationFailure.incomplete }
            let receipt = CreatedFileIdentity(info)
            closed = true
            guard close(output) == 0, try ReplacementVersion.at(target, in: parent)?.file == receipt else {
                throw PublicationFailure.incomplete
            }
            return receipt
        } catch {
            // Never retry a collision or offer replacement after opening a file.
            throw PublicationFailure.incomplete
        }
    }
}

public enum PublicationFailure: Error, Sendable {
    case unsupported, incomplete

    public static func issue(for error: Error) -> Self? {
        if let failure = error as? Self { return failure }
        return StagedFilePublisher.unsupported(error) ? .unsupported : nil
    }

    public func message(_ language: AppLanguage) -> String {
        let zh = language.resolved() == .chinese
        switch self {
        case .unsupported:
            return zh ? "此磁盘不支持安全完成该操作。请改用本地文件夹或其他磁盘。" :
                "This volume cannot complete the operation safely. Use a local folder or another volume."
        case .incomplete:
            return zh ? "无法确认新文件已完整写入。请先检查目标文件夹中可能保留的不完整文件，再重试。" :
                "The new file could not be verified. Check the destination for an incomplete file before retrying."
        }
    }
}
