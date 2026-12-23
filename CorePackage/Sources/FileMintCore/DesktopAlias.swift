import Foundation
import Darwin

public struct DesktopAliasFailure: Error, Sendable {
    public let completed: Int
    public let total: Int
    public let publication: PublicationFailure?
}

/// Creates Finder alias files using Foundation, without reading source contents.
public enum DesktopAliasService {
    public static var desktopDirectory: URL {
        // FileManager's sandbox home can be a container. Use the same real-user
        // home resolution as Finder scope; the system handles iCloud Desktop.
        DefaultFolders.resolvedUserHomeDirectory(fileManager: .default)
            .appendingPathComponent("Desktop", isDirectory: true)
    }

    public static func capture(_ selection: [URL]) throws -> [FileMoveItem] {
        guard !selection.isEmpty else { throw FileMoveError.invalidSelection }
        let items = try selection.map(FileMoveItem.capture)
        var paths = Set<String>()
        for item in items {
            let path = item.canonicalParent.appendingPathComponent(item.source.lastPathComponent).path
            guard paths.insert(path).inserted else { throw FileMoveError.invalidSelection }
        }
        return items
    }

    public static func validate(_ items: [FileMoveItem]) throws {
        guard try capture(items.map(\.source)) == items else { throw FileMoveError.sourceChanged }
    }

    @discardableResult
    public static func perform(items: [FileMoveItem], in directory: URL,
                               isAllowed: () -> Bool) throws -> [URL] {
        try performPerItem(items: items, in: directory) { _ in isAllowed() }
    }

    public static func performPerItem(items: [FileMoveItem], in directory: URL,
                                      isAllowed: (FileMoveItem) -> Bool) throws -> [URL] {
        var created: [URL] = []
        do {
            guard let first = items.first, isAllowed(first) else { throw FileMoveError.disabled }
            try validate(items)
            let destination = try FileMoveItem.capture(directory)
            let values = try directory.resolvingSymlinksInPath().resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            guard values.isDirectory == true, values.isPackage != true else {
                throw FileMoveError.invalidDestination
            }
            let desktop = try RenameDirectory(directory.resolvingSymlinksInPath(), searchOnly: true)
            for item in items {
                guard isAllowed(item) else { throw FileMoveError.disabled }
                try item.validateIdentity()
                try destination.validateIdentity()
                let data = try item.source.bookmarkData(options: .suitableForBookmarkFile,
                    includingResourceValuesForKeys: nil, relativeTo: nil)
                try desktop.validatePath()
                let stageName = ".FileMint-alias-" + UUID().uuidString
                guard mkdirat(desktop.fd, stageName, 0o700) == 0 else { throw renamePOSIXError() }
                guard let stageID = try BatchRenameIdentity.at(stageName, in: desktop.fd) else {
                    throw FileMoveError.sourceChanged
                }
                defer {
                    if (try? BatchRenameIdentity.at(stageName, in: desktop.fd)) == stageID {
                        _ = unlinkat(desktop.fd, stageName, AT_REMOVEDIR)
                    }
                }
                let stage = try RenameDirectory(parent: desktop, component: stageName, expected: stageID)
                try stage.validatePath()
                let temporaryAlias = stage.url.appendingPathComponent("alias")
                // This API overwrites, so it must only see a private staging path.
                guard try BatchRenameIdentity.at("alias", in: stage.fd) == nil else { throw FileMoveError.destinationExists }
                try URL.writeBookmarkData(data, to: temporaryAlias)
                guard let aliasID = try BatchRenameIdentity.at("alias", in: stage.fd), aliasID.isRegular else {
                    throw FileMoveError.sourceChanged
                }
                defer {
                    if (try? BatchRenameIdentity.at("alias", in: stage.fd)) == aliasID {
                        _ = unlinkat(stage.fd, "alias", 0)
                    }
                }
                try item.validateIdentity()
                try destination.validateIdentity()
                guard isAllowed(item) else { throw FileMoveError.disabled }
                var number = 1
                while true {
                    let component = name(for: item, number: number)
                    try desktop.validatePath()
                    try stage.validatePath()
                    guard try BatchRenameIdentity.at("alias", in: stage.fd) == aliasID else {
                        throw FileMoveError.sourceChanged
                    }
                    do {
                        try StagedFilePublisher().publish("alias", in: stage.fd, expected: aliasID,
                                                          to: component, in: desktop.fd, preservingMetadata: true)
                        created.append(directory.appendingPathComponent(component))
                        break
                    } catch let error as NSError where error.domain == NSPOSIXErrorDomain && error.code == EEXIST {
                        number += 1
                    }
                }
            }
            return created
        } catch {
            throw DesktopAliasFailure(completed: created.count, total: items.count,
                                      publication: PublicationFailure.issue(for: error))
        }
    }

    private static func name(for item: FileMoveItem, number: Int) -> String {
        let name = item.source.lastPathComponent
        guard number > 1 else { return name }
        let suffix = item.source.pathExtension
        guard !item.isDirectory, !suffix.isEmpty else { return "\(name) \(number)" }
        return "\(item.source.deletingPathExtension().lastPathComponent) \(number).\(suffix)"
    }

}

/// App-owned authorization data only; it never changes Finder's configured scope.
public struct DesktopAliasAccessStore: Sendable {
    public let file: URL
    public init(file: URL = FileMintStorage.directory.appendingPathComponent("desktop-alias-access.json")) {
        self.file = file
    }

    public func load() throws -> [String: Data] {
        guard FileManager.default.fileExists(atPath: file.path) else { return [:] }
        return try JSONDecoder().decode([String: Data].self, from: Data(contentsOf: file))
    }

    public func save(_ bookmarks: [String: Data]) throws {
        try PrivateStoreFile.write(JSONEncoder().encode(bookmarks), to: file)
    }
}
