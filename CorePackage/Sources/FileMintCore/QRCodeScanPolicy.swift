import Foundation

public enum QRCodeScanPolicy {
    // Check the whole selection before probing any item. Finder never decodes images.
    private static func acceptsNames(_ urls: [URL]) -> Bool {
        (1...ResourceToolsPolicy.maximumItems).contains(urls.count) &&
            urls.allSatisfy {
                OpenWithPolicy.isLocalFileURL($0) && !$0.hasDirectoryPath &&
                    ResourceToolsPolicy.inputExtensions.contains($0.pathExtension.lowercased())
            } && Set(urls.map { $0.standardizedFileURL.path }).count == urls.count
    }

    public static func supportsMenuSelection(_ urls: [URL]) -> Bool {
        acceptsNames(urls) && urls.allSatisfy { FileDigestService.supportsMenuSelection([$0]) }
    }

    public static func capture(_ urls: [URL]) throws -> [FileInfoSelection] {
        guard supportsMenuSelection(urls) else { throw FileInfoError.invalidSelection }
        return try urls.map { try FileInfoSelection.capture([$0]) }
    }

    /// Path-only check before restoring read access. The worker validates the
    /// captured objects and resolved directory scope under the active grant.
    public static func isEnabled(for urls: [URL], preferences: FileMintPreferences) -> Bool {
        preferences.fileTools.allows(.scanQRCode) && acceptsNames(urls) &&
            urls.allSatisfy { FolderScope.contains($0, in: preferences.finderFolderURLs) }
    }
}
