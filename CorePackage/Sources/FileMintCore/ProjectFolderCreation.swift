import Darwin
import Foundation

/// Immutable, bounded materialization. The UI and the writer consume the
/// same ordered items. Revalidation never substitutes data into the preview.
public struct ProjectFolderPreview: Sendable {
    public struct Item: Sendable, Identifiable {
        public var id: String { path }
        public let path: String
        public let source: FileTemplate?
        public let bytes: Data?

        /// Show only a bounded prefix of the bytes frozen for the writer.
        public var textExcerpt: String? {
            guard source?.document == nil, let bytes else { return nil }
            let limit = 2048
            guard bytes.count > limit else { return String(decoding: bytes, as: UTF8.self) }
            var end = limit
            while bytes[end] & 0xc0 == 0x80 { end -= 1 }
            return String(decoding: bytes.prefix(end), as: UTF8.self) + "…"
        }
    }

    public let parent: URL
    public let rootName: String
    public let projectName: String
    public let client: String
    public let capturedAt: Date
    public let structure: ProjectFolderTemplate
    public let items: [Item]
    public let byteCount: Int
    private let parentID: BatchRenameIdentity
    private let assets: DocumentTemplateStore

    public init(structure: ProjectFolderTemplate, rootName: String, parent: URL,
                templates: [FileTemplate], assets: DocumentTemplateStore = .init(),
                capturedAt: Date = Date(), client: String = "") throws {
        let project = rootName
        let (rootName, resolved) = try structure.resolve(project: project, client: client, date: capturedAt, templates: templates)
        guard ProjectFolderTemplate.validRootName(rootName) else {
            throw ProjectFolderError.invalidName
        }
        let entries = try resolved.expanded(templates: templates)
        let directory = try Self.openParent(parent)
        guard try BatchRenameIdentity.at(rootName, in: directory.fd) == nil else { throw ProjectFolderError.occupied }
        var result = [Item]()
        var total = 0
        for entry in entries {
            try Task.checkCancellation()
            var bytes: Data?
            if let source = entry.source {
                if let document = source.document {
                    bytes = try assets.data(for: document)
                } else {
                    let leaf = (entry.path as NSString).lastPathComponent
                    let body: String
                    if structure.rootPattern != nil {
                        body = try TemplateRenderer.renderProject(source, context: .init(fileName: leaf, createdAt: capturedAt),
                                                                  project: project, client: client)
                    } else {
                        body = try CreationContentResolver.text(template: source, fileName: leaf,
                                                                mode: .template, capturedAt: capturedAt)
                    }
                    bytes = Data(body.utf8)
                }
                total += bytes?.count ?? 0
                guard total <= 128 * 1024 * 1024 else { throw ProjectFolderError.tooLarge }
            }
            result.append(.init(path: entry.path, source: entry.source, bytes: bytes))
        }
        self.parent = parent
        self.parentID = directory.identity
        self.assets = assets
        self.rootName = rootName
        self.projectName = project
        self.client = structure.rootPattern == nil ? "" : client
        self.capturedAt = capturedAt
        self.structure = structure
        items = result
        byteCount = total
    }

    private static func openParent(_ url: URL) throws -> RenameDirectory {
        guard OpenWithPolicy.isLocalFileURL(url) else { throw ProjectFolderError.unsupportedParent }
        var metadata = stat()
        guard lstat(url.path, &metadata) == 0 else { throw renamePOSIXError() }
        guard metadata.st_mode & S_IFMT == S_IFDIR, metadata.st_flags & UInt32(SF_DATALESS) == 0 else {
            throw ProjectFolderError.unsupportedParent
        }
        let fresh = URL(fileURLWithPath: url.path, isDirectory: true)
        let values = try fresh.resourceValues(forKeys: [.volumeIsLocalKey, .isPackageKey, .isAliasFileKey])
        guard values.volumeIsLocal == true, values.isPackage == false, values.isAliasFile != true else {
            throw ProjectFolderError.unsupportedParent
        }
        let directory = try RenameDirectory(fresh, expected: BatchRenameIdentity(metadata), searchOnly: true)
        guard faccessat(directory.fd, ".", W_OK | X_OK, AT_EACCESS) == 0 else { throw renamePOSIXError() }
        return directory
    }

    public func create(in preferences: FileMintPreferences) throws -> URL {
        try create(in: preferences, afterStagingItem: { _ in })
    }

    private func validateSources(in preferences: FileMintPreferences) throws {
        let matches = preferences.projectTemplates.filter { $0.id == structure.id }
        guard matches.count == 1, let saved = matches.first, saved == structure,
              let (root, resolved) = try? saved.resolve(project: projectName, client: client, date: capturedAt,
                                                       templates: preferences.templates),
              root.utf8.elementsEqual(rootName.utf8),
              let current = try? resolved.expanded(templates: preferences.templates),
              current.count == items.count else { throw ProjectFolderError.stalePreview }
        for (entry, item) in zip(current, items) {
            try Task.checkCancellation()
            // String equality alone accepts canonically equivalent spellings
            // that would change the exact filename or rendered UTF-8 bytes.
            guard entry.path.utf8.elementsEqual(item.path.utf8), entry.source == item.source else {
                throw ProjectFolderError.stalePreview
            }
            guard let source = entry.source, let frozen = item.source else { continue }
            if let document = source.document {
                guard let data = try? assets.data(for: document), data == item.bytes else {
                    throw ProjectFolderError.stalePreview
                }
            } else if !source.content.utf8.elementsEqual(frozen.content.utf8) {
                throw ProjectFolderError.stalePreview
            }
        }
    }

    // Internal seam for cancellation, interference and partial-write tests.
    func create(in preferences: FileMintPreferences, afterStagingItem: (URL) throws -> Void) throws -> URL {
        try Task.checkCancellation()
        try validateSources(in: preferences)
        try Task.checkCancellation()
        let directory = try Self.openParent(parent)
        guard directory.identity == parentID else { throw ProjectFolderError.destinationChanged }
        guard try BatchRenameIdentity.at(rootName, in: directory.fd) == nil else { throw ProjectFolderError.occupied }
        let stageName = ".FileMint-project-" + UUID().uuidString
        var stage = ProjectStage()
        do {
            try stage.addDirectory(named: stageName, path: "", to: directory)
            for item in items {
                try Task.checkCancellation()
                let path = item.path as NSString
                let name = path.lastPathComponent
                guard let container = stage.directories[path.deletingLastPathComponent] else {
                    throw ProjectFolderError.invalidPath
                }
                try container.validatePath()
                if let data = item.bytes {
                    try stage.addFile(named: name, to: container, bytes: data)
                } else {
                    try stage.addDirectory(named: name, path: item.path, to: container)
                }
                try afterStagingItem(container.url.appendingPathComponent(name))
            }
            try stage.verify()
            guard let root = stage.directories[""], try BatchRenameIdentity.path(parent) == parentID,
                  try BatchRenameIdentity.at(stageName, in: directory.fd) == root.identity else {
                throw ProjectFolderError.destinationChanged
            }
            try Task.checkCancellation()
            do { try renameExclusive(from: stageName, in: directory.fd, to: rootName, in: directory.fd) }
            catch let failure as NSError where failure.domain == NSPOSIXErrorDomain && failure.code == EEXIST {
                throw ProjectFolderError.occupied
            }
            return parent.appendingPathComponent(rootName, isDirectory: true)
        } catch {
            guard stage.cleanUp() else { throw ProjectFolderError.cleanupRequired(stageName) }
            throw error
        }
    }
}

private struct ProjectStage {
    struct OwnedEntry {
        let parent: RenameDirectory
        let name: String
        let identity: BatchRenameIdentity
        let version: CreatedFileIdentity?

        func matches() throws -> Bool {
            guard let current = try ReplacementVersion.at(name, in: parent.fd) else { return false }
            return current.entry == identity && current.file == version && !current.isDataless
        }
    }

    var directories = [String: RenameDirectory]()
    private var entries = [OwnedEntry]()
    private var unverifiedEntry = false

    mutating func addDirectory(named name: String, path: String, to parent: RenameDirectory) throws {
        guard mkdirat(parent.fd, name, 0o700) == 0 else { throw renamePOSIXError() }
        unverifiedEntry = true
        guard let id = try BatchRenameIdentity.at(name, in: parent.fd), id.isDirectory else {
            throw ProjectFolderError.destinationChanged
        }
        entries.append(.init(parent: parent, name: name, identity: id, version: nil))
        unverifiedEntry = false
        directories[path] = try RenameDirectory(parent: parent, component: name, expected: id)
    }

    mutating func addFile(named name: String, to parent: RenameDirectory, bytes: Data) throws {
        let fd = openat(parent.fd, name, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw renamePOSIXError() }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        unverifiedEntry = true
        var failure: Error?
        do { try handle.write(contentsOf: bytes) } catch { failure = error }
        var info = stat()
        guard fstat(fd, &info) == 0 else { throw renamePOSIXError() }
        entries.append(.init(parent: parent, name: name, identity: BatchRenameIdentity(info),
                             version: CreatedFileIdentity(info)))
        unverifiedEntry = false
        try handle.close()
        if let failure { throw failure }
        guard info.st_size == bytes.count else { throw ProjectFolderError.destinationChanged }
    }

    func verify() throws {
        for entry in entries {
            guard try entry.matches() else { throw ProjectFolderError.destinationChanged }
        }
        // Count only direct children of the fresh private staging handles. Never
        // enumerate the destination or descend into an unknown directory.
        let children = Dictionary(grouping: entries, by: { $0.parent.identity })
        for directory in directories.values {
            let copy = fcntl(directory.fd, F_DUPFD_CLOEXEC, 0)
            guard copy >= 0 else { throw renamePOSIXError() }
            guard let stream = fdopendir(copy) else {
                let error = renamePOSIXError()
                close(copy)
                throw error
            }
            defer { closedir(stream) }
            var remaining = children[directory.identity]?.count ?? 0
            while true {
                errno = 0
                guard let next = readdir(stream) else {
                    if errno != 0 { throw renamePOSIXError() }
                    break
                }
                let entry = next.pointee
                if entry.d_namlen == 1 && entry.d_name.0 == 46 { continue }
                if entry.d_namlen == 2 && entry.d_name.0 == 46 && entry.d_name.1 == 46 { continue }
                remaining -= 1
                guard remaining >= 0 else { throw ProjectFolderError.destinationChanged }
            }
            guard remaining == 0 else { throw ProjectFolderError.destinationChanged }
        }
    }

    /// Never recursively delete a path. Changed files, replacements and any
    /// directories containing unknown items are deliberately left for review.
    func cleanUp() -> Bool {
        var complete = !unverifiedEntry
        for entry in entries.reversed() {
            guard (try? entry.matches()) == true,
                  unlinkat(entry.parent.fd, entry.name, entry.identity.isDirectory ? AT_REMOVEDIR : 0) == 0 else {
                complete = false
                continue
            }
        }
        return complete
    }
}
