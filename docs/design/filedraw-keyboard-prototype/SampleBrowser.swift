import Darwin
import Foundation

struct SampleItem {
    private(set) var url: URL
    private(set) var modified: Date
    var time: String {
        let components = Calendar.current.dateComponents([.hour, .minute], from: modified)
        return String(format: "%02d:%02d", components.hour ?? 0, components.minute ?? 0)
    }
    let isFolder: Bool
    fileprivate let handle: FileHandle
    fileprivate var parent: FileHandle
    fileprivate var children: [SampleItem]

    init(url: URL, isFolder: Bool, parent: FileHandle, children: [SampleItem] = []) throws {
        self.url = url
        self.isFolder = isFolder
        self.parent = parent
        self.children = children
        let flags = O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK | (isFolder ? O_DIRECTORY : 0)
        let fd = openat(parent.fileDescriptor, url.lastPathComponent, flags)
        guard fd >= 0 else { throw CocoaError(.fileReadNoSuchFile) }
        handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        var metadata = stat()
        guard fstat(fd, &metadata) == 0 else { throw SampleBrowserError.changed }
        modified = Self.modificationDate(metadata)
        try validate()
    }

    private static func modificationDate(_ metadata: stat) -> Date {
        Date(timeIntervalSince1970: Double(metadata.st_mtimespec.tv_sec) + Double(metadata.st_mtimespec.tv_nsec) / 1e9)
    }

    fileprivate mutating func refreshModificationDate() {
        var metadata = stat()
        if fstat(handle.fileDescriptor, &metadata) == 0 { modified = Self.modificationDate(metadata) }
    }

    // All handles refer to objects created once inside this run's private fixture.
    // Keeping them open also prevents inode reuse after a sample is removed.
    fileprivate func validateParent() throws {
        let folder = url.deletingLastPathComponent()
        var namedParent = stat(), boundParent = stat()
        guard folder.resolvingSymlinksInPath().path == folder.path,
              lstat(folder.path, &namedParent) == 0, fstat(parent.fileDescriptor, &boundParent) == 0,
              namedParent.st_ino == boundParent.st_ino, namedParent.st_dev == boundParent.st_dev else {
            throw SampleBrowserError.changed
        }
    }

    func validate() throws {
        try validateParent()
        var named = stat(), bound = stat()
        guard fstatat(parent.fileDescriptor, url.lastPathComponent, &named, AT_SYMLINK_NOFOLLOW) == 0,
              fstat(handle.fileDescriptor, &bound) == 0,
              named.st_ino == bound.st_ino, named.st_dev == bound.st_dev,
              bound.st_mode & S_IFMT == (isFolder ? S_IFDIR : S_IFREG) else {
            throw SampleBrowserError.changed
        }
    }

    func isSameItem(as other: SampleItem) -> Bool { handle === other.handle }

    func previewData() throws -> Data {
        try validate()
        guard !isFolder else { throw SampleBrowserError.changed }
        try handle.seek(toOffset: 0)
        return try handle.readToEnd() ?? Data()
    }

    fileprivate func relocated(in directory: URL, named name: String, parent: FileHandle? = nil) -> Self {
        var updated = self
        updated.url = directory.appendingPathComponent(name, isDirectory: isFolder)
        if let parent { updated.parent = parent }
        updated.children = children.map { $0.relocated(in: updated.url, named: $0.url.lastPathComponent) }
        return updated
    }
}

enum SampleBrowserError: LocalizedError {
    case changed, invalidName, occupied
    var errorDescription: String? {
        switch self {
        case .changed: return "示例项目已变更，无法继续操作。"
        case .invalidName: return "请输入有效名称，不能包含路径分隔符或控制字符。"
        case .occupied: return "此目录中已有同名项目，请换一个名称。"
        }
    }
}

enum SampleMoveError: LocalizedError {
    case invalidSelection
    case occupied(String)
    case partial(moved: [SampleItem], total: Int, cause: Error)

    var errorDescription: String? {
        switch self {
        case .invalidSelection: return "请从当前目录选择至少两个文件，并选择此处的一个子文件夹。"
        case .occupied(let name): return "目标文件夹中已有「\(name)」，无法移动。"
        case let .partial(moved, total, cause): return "已移动 \(moved.count)/\(total) 项。\(cause.localizedDescription)"
        }
    }
}

final class SampleBrowser {
    private struct ParentListing {
        var entries: [SampleItem]
        let folderIndex: Int
        var folder: SampleItem { entries[folderIndex] }
    }
    private let rootAnchor: SampleItem?
    private var parents: [ParentListing] = []
    private(set) var items: [SampleItem]

    init(items: [SampleItem]) {
        rootAnchor = items.first
        self.items = items
    }

    var isAtRoot: Bool { parents.isEmpty }
    var locationTitle: String { (["下载"] + parents.map { $0.folder.url.lastPathComponent }).joined(separator: " / ") }

    func currentDirectoryURL() throws -> URL {
        guard let rootAnchor else { throw SampleBrowserError.changed }
        try rootAnchor.validateParent()
        for parent in parents { try parent.folder.validate() }
        return parents.last?.folder.url ?? rootAnchor.url.deletingLastPathComponent()
    }

    private func index(of item: SampleItem) throws -> Int {
        _ = try currentDirectoryURL()
        guard let index = items.firstIndex(where: { $0.handle === item.handle && $0.url == item.url }) else {
            throw SampleBrowserError.changed
        }
        try item.validate()
        return index
    }

    func pathsForCopying(_ selection: [SampleItem]) throws -> String {
        guard !selection.isEmpty else { throw SampleBrowserError.changed }
        return try selection.map { item in
            _ = try index(of: item)
            return item.url.path
        }.joined(separator: "\n")
    }

    private func validateMoveSelection(_ selection: [SampleItem]) throws {
        guard selection.count >= 2, selection.allSatisfy({ !$0.isFolder }),
              Set(selection.map { ObjectIdentifier($0.handle) }).count == selection.count else {
            throw SampleMoveError.invalidSelection
        }
        for item in selection {
            _ = try index(of: item)
            try validateName(item.url.lastPathComponent)
        }
    }

    func moveDestinations(for selection: [SampleItem]) -> [SampleItem] {
        guard (try? validateMoveSelection(selection)) != nil else { return [] }
        return items.filter { $0.isFolder && (try? $0.validate()) != nil }
    }

    func move(_ selection: [SampleItem], into destination: SampleItem) throws -> [SampleItem] {
        try validateMoveSelection(selection)
        guard destination.isFolder else { throw SampleMoveError.invalidSelection }
        let targetIndex = try index(of: destination)
        let target = items[targetIndex]
        let targetFD = target.handle.fileDescriptor
        for item in selection {
            let name = item.url.lastPathComponent
            var existing = stat()
            guard !target.children.contains(where: { $0.url.lastPathComponent == name }),
                  fstatat(targetFD, name, &existing, AT_SYMLINK_NOFOLLOW) != 0 else {
                throw SampleMoveError.occupied(name)
            }
            guard errno == ENOENT else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        }

        var moved: [SampleItem] = []
        // Publish exactly the successful filesystem changes, including after a late collision.
        defer {
            if !moved.isEmpty {
                items[targetIndex].children.append(contentsOf: moved)
                items[targetIndex].refreshModificationDate()
                let movedHandles = Set(moved.map { ObjectIdentifier($0.handle) })
                items.removeAll { movedHandles.contains(ObjectIdentifier($0.handle)) }
            }
        }
        do {
            for item in selection {
                _ = try index(of: item)
                try target.validate()
                let name = item.url.lastPathComponent
                guard renameatx_np(item.parent.fileDescriptor, name, targetFD, name, UInt32(RENAME_EXCL)) == 0 else {
                    if errno == EEXIST { throw SampleMoveError.occupied(name) }
                    throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
                }
                moved.append(item.relocated(in: target.url, named: name, parent: target.handle))
            }
        } catch {
            if moved.isEmpty { throw error }
            throw SampleMoveError.partial(moved: moved, total: selection.count, cause: error)
        }
        return moved
    }

    func enter(_ item: SampleItem) throws {
        let index = try index(of: item)
        guard item.isFolder else { throw SampleBrowserError.changed }
        let folder = items[index]
        parents.append(ParentListing(entries: items, folderIndex: index))
        items = folder.children
    }

    func goBack() throws -> URL? {
        guard let previous = parents.last?.folder else { return nil }
        try previous.validateParent()
        restoreParent()
        return (try? previous.validate()) == nil ? nil : previous.url
    }

    func goToDownloads() throws {
        try rootAnchor?.validateParent()
        while !parents.isEmpty { restoreParent() }
    }

    private func restoreParent() {
        var parent = parents.removeLast()
        parent.entries[parent.folderIndex].children = items
        parent.entries[parent.folderIndex].refreshModificationDate()
        items = parent.entries
    }

    private func validateName(_ name: String) throws {
        let forbidden = CharacterSet(charactersIn: "/:\\").union(.controlCharacters)
        guard !name.isEmpty, name != ".", name != "..", name.utf8.count <= Int(NAME_MAX),
              name == name.trimmingCharacters(in: .whitespacesAndNewlines),
              name.rangeOfCharacter(from: forbidden) == nil else { throw SampleBrowserError.invalidName }
    }

    func createFolder(named name: String) throws -> SampleItem {
        try validateName(name)
        let directory = try currentDirectoryURL()
        guard let parent = parents.last?.folder.handle ?? rootAnchor?.parent else { throw SampleBrowserError.changed }
        guard mkdirat(parent.fileDescriptor, name, 0o700) == 0 else {
            if errno == EEXIST { throw SampleBrowserError.occupied }
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        let folder = try SampleItem(url: directory.appendingPathComponent(name, isDirectory: true), isFolder: true, parent: parent)
        items.append(folder)
        return folder
    }

    func rename(_ item: SampleItem, to name: String) throws -> SampleItem {
        let index = try index(of: item)
        try validateName(name)
        let current = items[index]
        if name.utf8.elementsEqual(current.url.lastPathComponent.utf8) { return current }
        let fd = item.parent.fileDescriptor
        guard renameatx_np(fd, item.url.lastPathComponent, fd, name, UInt32(RENAME_EXCL)) == 0 else {
            if errno == EEXIST { throw SampleBrowserError.occupied }
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        let updated = current.relocated(in: current.url.deletingLastPathComponent(), named: name)
        items[index] = updated
        return updated
    }
}
