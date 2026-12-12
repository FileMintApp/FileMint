import AppKit
import FileMintCore
import FileMintImages
import SwiftUI

@MainActor
final class QRCodeScanController: NSObject, ObservableObject, NSWindowDelegate {
    struct ImageResult: Identifiable {
        let id: Int
        let name: String
        let codes: [String?]
        let error: String?
    }

    @Published private(set) var results: [ImageResult] = []
    @Published private(set) var isScanning = false
    @Published private(set) var copied: (image: Int, code: Int)?
    @Published private(set) var copyFailed = false
    @Published private(set) var message: String?
    private(set) var panel: NSPanel?
    private(set) var language: AppLanguage = .system
    private(set) var total = 0
    private let preferencesFile: URL?
    private let pasteboard: NSPasteboard
    private let access: FileInfoReadAccess
    private var cancellation: FileDigestCancellation?

    init(preferencesFile: URL?, pasteboard: NSPasteboard) {
        self.preferencesFile = preferencesFile
        self.pasteboard = pasteboard
        access = FileInfoReadAccess(preferencesFile: preferencesFile)
        super.init()
    }

    var title: String { FileMintStrings.text(.scanQRCode, language: language) }

    func scan(_ files: [FileInfoSelection], finderVolumes: [FinderExternalVolume]) async {
        guard !isScanning else { return }
        let store = FileMintPreferencesStore(fileURL: preferencesFile)
        let initial = store.load(finderVolumes: finderVolumes)
        let roots = initial.finderFolderURLs
        let token = FileDigestCancellation()
        // The ticket's URLs are immutable. Check the whole batch once, then
        // recheck the switch and bound roots around each authorized read.
        func current() throws -> FileMintPreferences {
            try token.check()
            let settings = store.load(finderVolumes: finderVolumes)
            guard settings.fileTools.allows(.scanQRCode), settings.finderFolderURLs == roots else {
                throw FileInfoError.disabled
            }
            return settings
        }

        panel?.close()
        language = initial.language
        total = files.count
        cancellation = token
        isScanning = true
        showPanel()
        defer { isScanning = false; cancellation = nil }
        var totalBytes = 0
        do {
            guard QRCodeScanPolicy.isEnabled(for: files.map(\.source), preferences: initial) else {
                throw FileInfoError.disabled
            }
            for (index, file) in files.enumerated() {
                let name = file.source.lastPathComponent
                do {
                    let codes = try await read(file, token: token, current: current)
                    try token.check()
                    totalBytes += codes.reduce(0) { $0 + ($1?.utf8.count ?? 0) }
                    guard totalBytes <= 4_194_304 else { throw ResourceError.textTooLarge }
                    results.append(ImageResult(id: index, name: name, codes: codes, error: nil))
                } catch {
                    try token.check()
                    if let issue = error as? FileInfoError, [.cancelled, .disabled].contains(issue) { throw issue }
                    if (error as? ResourceError) == .textTooLarge { throw error }
                    results.append(ImageResult(id: index, name: name, codes: [], error: errorMessage(error)))
                }
            }
        } catch FileInfoError.cancelled {
            panel?.close()
        } catch {
            message = errorMessage(error)
        }
    }

    private func read(_ file: FileInfoSelection, token: FileDigestCancellation,
                      current: () throws -> FileMintPreferences) async throws -> [String?] {
        access.restore(for: file, preferences: try current())
        defer { access.release() }
        func recognize() async throws -> [String?] {
            let roots = try current().finderFolderURLs
            let codes = try await Task.detached(priority: .userInitiated) {
                try QRCodeScanner.scan(file, in: roots, cancellation: token)
            }.value
            _ = try current()
            return codes
        }
        do { return try await recognize() }
        catch where FolderAccess.isPermissionError(error) {
            _ = try current()
            guard try access.request(for: file, language: language, currentRoots: {
                try current().finderFolderURLs
            }) else { throw FileInfoError.cancelled }
            return try await recognize()
        }
    }

    func copy(image: Int, code: Int) {
        guard results.indices.contains(image), results[image].codes.indices.contains(code),
              let value = results[image].codes[code] else { return }
        do {
            try FileContentClipboard.write(.init(text: value, rtf: nil), to: pasteboard,
                                           expectedChangeCount: pasteboard.changeCount)
            copied = (image, code)
            copyFailed = false
        } catch {
            copied = nil
            copyFailed = true
        }
    }

    private func showPanel() {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 510, height: total > 1 ? 410 : 230),
                            styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        panel.title = title
        panel.identifier = NSUserInterfaceItemIdentifier("scanQRCode.panel")
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.backgroundColor = FileMintStyle.backgroundNS
        panel.contentMinSize = NSSize(width: 420, height: 220)
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.contentView = NSHostingView(rootView: QRCodeScanView(model: self).fileMintTheme())
        self.panel = panel
        panel.center()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func close() { panel?.close() }

    func windowWillClose(_ notification: Notification) {
        cancellation?.cancel()
        access.cancelPicker()
        panel = nil
        results = []
        copied = nil
        copyFailed = false
        message = nil
    }

    private func errorMessage(_ error: Error) -> String {
        switch error {
        case FileInfoError.disabled: return ResourceError.disabled.message(language)
        case FileInfoError.changed: return ResourceError.sourceChanged.message(language)
        case let issue as FileInfoError: return issue.text.text(language)
        case let issue as ResourceError: return issue.message(language)
        default: return language.resolved() == .chinese
            ? "扫描失败，请尝试其他图片。" : "Scanning failed. Try another image."
        }
    }
}
