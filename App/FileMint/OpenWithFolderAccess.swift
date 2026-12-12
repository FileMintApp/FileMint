import AppKit
import Darwin
import FileMintCore

/// One operation's read-only access. Saving is explicit so cancellation and
/// post-picker policy failures cannot publish newly captured grants.
@MainActor
final class OpenWithFolderAccess {
    private let store: OpenWithFolderAccessStore
    private let original: [String: Data]
    private var bookmarks: [String: Data]
    private let remembered: RememberedFileAccess?
    private var active: [URL] = []
    private var approvedItems: [FileMoveItem] = []
    private var approvedDirectories: [(URL, CreationDirectoryIdentity)] = []
    private let chooseDirectory: @MainActor (URL, AppLanguage) -> URL?
    private let startSavedAccess: @MainActor (URL) -> Bool
    private static let bookmarkOptions: URL.BookmarkCreationOptions = [.withSecurityScope, .securityScopeAllowOnlyReadAccess]
    private static let identityKeys: Set<URLResourceKey> = [.fileResourceIdentifierKey, .volumeUUIDStringKey, .creationDateKey]

    init(store: OpenWithFolderAccessStore, remembered: RememberedFileAccess? = nil,
         startSavedAccess: @escaping @MainActor (URL) -> Bool = { $0.startAccessingSecurityScopedResource() },
         chooseDirectory: @escaping @MainActor (URL, AppLanguage) -> URL? = OpenWithFolderAccess.chooseDirectory) throws {
        self.store = store
        let stored = try store.load()
        self.original = stored
        self.bookmarks = stored
        self.remembered = remembered
        self.startSavedAccess = startSavedAccess
        self.chooseDirectory = chooseDirectory
    }

    func authorize(_ directory: URL, folders: [URL], language: AppLanguage,
                   configuredBookmarks: [String: Data] = [:], reading items: [URL] = []) throws -> Bool {
        func rememberTargets() throws -> Bool {
            // A file-only grant may not allow metadata reads of its parent.
            if items.isEmpty {
                approvedDirectories.append((directory, try CreationDirectoryIdentity.capture(directory)))
            } else {
                approvedItems += try items.map(FileMoveItem.capture)
            }
            return true
        }
        func check() throws {
            if items.isEmpty { try FolderAccess.checkDirectory(directory, mode: R_OK) }
            else { for item in items { try FolderAccess.checkAccess(to: item, mode: R_OK) } }
        }
        var needsRenewal = false
        for savedDirectory in OpenWithFolderAccessStore.candidateDirectories(for: directory,
            bookmarks: bookmarks, folders: folders) {
            guard let data = bookmarks[savedDirectory.path] else { continue }
            var stale = false
            guard let restored = try? URL(resolvingBookmarkData: data,
                options: [.withSecurityScope, .withoutUI, .withoutMounting], relativeTo: nil,
                bookmarkDataIsStale: &stale), OpenWithPolicy.isLocalFileURL(restored),
                startSavedAccess(restored) else {
                needsRenewal = true
                continue
            }
            guard restored.resolvingSymlinksInPath().standardizedFileURL ==
                    savedDirectory.resolvingSymlinksInPath().standardizedFileURL,
                  FolderScope.containsResolvedDirectory(restored, in: folders),
                  FolderScope.containsResolvedDirectory(directory, in: [restored]),
                  matchesIdentity(of: restored, bookmark: data) else {
                restored.stopAccessingSecurityScopedResource()
                needsRenewal = true
                continue
            }
            active.append(restored)
            if stale { bookmarks[savedDirectory.path] = try bookmark(for: restored) }
            do { try check(); return try rememberTargets() }
            catch where FolderAccess.isPermissionError(error) { needsRenewal = true }
        }
        let configured = FolderAccess.startLegacyAccess(to: directory, bookmarks: configuredBookmarks, finderRoots: folders)
        let shared = remembered?.start(for: items.isEmpty ? [directory] : items, folders: items.isEmpty,
                                       mode: .read, roots: folders) ?? []
        active += configured + shared
        do {
            try check()
            let sharedParent = shared.contains { FolderScope.containsResolvedDirectory(directory, in: [$0]) }
            if !needsRenewal || !configured.isEmpty || sharedParent { return try rememberTargets() }
        } catch where FolderAccess.isPermissionError(error) {}
        guard FolderScope.directoryAccess(directory, in: folders) != .outsideScope else {
            throw OpenWithError.folderAccessFailed
        }
        guard let chosen = chooseDirectory(directory, language) else { return false }
        if chosen.startAccessingSecurityScopedResource() { active.append(chosen) }
        guard chosen.resolvingSymlinksInPath().standardizedFileURL ==
                directory.resolvingSymlinksInPath().standardizedFileURL else {
            throw OpenWithError.wrongAuthorizationFolder
        }
        do { try check() }
        catch where FolderAccess.isPermissionError(error) { throw OpenWithError.folderAccessFailed }
        bookmarks[directory.standardizedFileURL.path] = try bookmark(for: chosen)
        return try rememberTargets()
    }

    /// Call only after rechecking the entire captured request and app identity.
    func save() throws {
        // Application validation suspends between authorization and dispatch.
        for (url, identity) in approvedDirectories {
            guard try CreationDirectoryIdentity.capture(url) == identity else { throw FileMoveError.sourceChanged }
        }
        for target in approvedItems { try target.validateIdentity() }
        if bookmarks != original { try store.save(bookmarks) }
    }

    func release() {
        for url in active { url.stopAccessingSecurityScopedResource() }
        active.removeAll()
        approvedDirectories.removeAll()
        approvedItems.removeAll()
    }

    private func bookmark(for url: URL) throws -> Data {
        do {
            return try url.bookmarkData(options: Self.bookmarkOptions,
                includingResourceValuesForKeys: Self.identityKeys, relativeTo: nil)
        } catch { throw OpenWithError.folderAccessFailed }
    }

    private func matchesIdentity(of url: URL, bookmark: Data) -> Bool {
        // A bookmark can fall back to a replacement at its old path. Compare the
        // captured resource identity with fresh filesystem metadata, not the
        // resource values cached on the resolved bookmark URL.
        let saved = NSURL.resourceValues(forKeys: Array(Self.identityKeys), fromBookmarkData: bookmark)
        var fresh = URL(fileURLWithPath: url.path, isDirectory: true)
        fresh.removeAllCachedResourceValues()
        guard let expected = saved?[.fileResourceIdentifierKey] as? NSObject,
              let values = try? fresh.resourceValues(forKeys: Self.identityKeys.union([.isDirectoryKey])),
              values.isDirectory == true, let actual = values.fileResourceIdentifier,
              expected.isEqual(actual),
              saved?[.creationDateKey] as? Date == values.creationDate,
              saved?[.volumeUUIDStringKey] as? String == values.volumeUUIDString else { return false }
        return true
    }

    static func chooseDirectory(_ directory: URL, language: AppLanguage) -> URL? {
        let panel = FolderAccess.authorizationPanel(for: directory, selection: .folder, language: language,
            detail: FileMintStrings.text(.openWithAuthorizeFolder, language: language))
        NSApp.activate(ignoringOtherApps: true)
        return panel.runModal() == .OK ? panel.url : nil
    }
}
