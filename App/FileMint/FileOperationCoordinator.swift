import AppKit
import Darwin
import FileMintCore
import UniformTypeIdentifiers

/// The main app is the sole writer of pending state and user files. Requests are
/// serialized across URL callbacks, including native authorization dialogs.
@MainActor
final class FileOperationCoordinator: NSObject, NSSharingServiceDelegate {
    // Pass actor-isolated defaults explicitly for Swift 6.1 global initialization.
    static let shared = FileOperationCoordinator(resourceController: .shared, renameOperations: .shared)
    private enum QueuedRequest {
        case ticket(Task<FileOperationTicket?, Error>)
        case selectedImages(ResourceTool, [URL], grants: [URL])
    }
    private var queue: [QueuedRequest] = []
    private var operationIsBusy = false
    private var immediateIntakes = 0
    var isBusy: Bool { operationIsBusy || immediateIntakes > 0 }
    /// Use the existing serialized operation guard while preparing an external
    /// panel. Queued one-use tickets keep their normal consumption/order rules.
    func reserveExternalPresentation() -> (@MainActor () -> Void)? {
        guard !isBusy, queue.isEmpty else { return nil }
        operationIsBusy = true
        var released = false
        return { [weak self] in
            guard let self, !released else { return }
            released = true
            self.operationIsBusy = false
            self.consumeQueue()
        }
    }
    private(set) lazy var fileInfoController = FileInfoController(preferencesFile: preferencesFile,
        acquire: { [weak self] in
            guard let self, !self.isBusy, self.queue.isEmpty else { return false }
            self.operationIsBusy = true
            return true
        }, release: { [weak self] in
            self?.operationIsBusy = false
            self?.consumeQueue()
        }, reader: fileInfoReader)
    private let fileInfoReader: FileInfoController.Reader
    private(set) lazy var contentCopyController = FileContentCopyController(preferencesFile: preferencesFile,
        pasteboard: contentPasteboard, reader: contentReader)
    private(set) lazy var qrCodeController = QRCodeScanController(preferencesFile: preferencesFile,
        pasteboard: contentPasteboard)
    private let contentReader: FileContentCopyController.Reader
    private let contentPasteboard: NSPasteboard
    private var fileReadTask: Task<Void, Never>?
    var isReadingFiles: Bool { fileReadTask != nil || fileInfoController.isWorking }
    private var access: [URL] = []
    private let store: PendingFileMoveStore
    private let tickets: FileOperationTicketStore
    private let ticketClock: @Sendable () -> Date
    private let hiddenFilesToggle: @MainActor (AppLanguage) -> Void
    typealias PathBarToggle = @MainActor (URL, FinderWindowIdentity, @escaping @Sendable () -> Bool) async throws -> Bool
    private let pathBarToggle: PathBarToggle
    private let preferencesFile: URL?
    private let rememberedAccess: RememberedFileAccess
    private let aliasAccessStore: DesktopAliasAccessStore
    private let openWithAccessStore: OpenWithFolderAccessStore
    private let validateApplication: @Sendable (OpenWithApplication, URL) throws -> Void
    private let desktopDirectory: URL
    private let resourceController: ResourceToolsController
    private let renameOperations: BatchRenameOperations
    private var sharingService: NSSharingService?
    private var sharingContinuation: CheckedContinuation<Void, Error>?
    private var operationTitle: FileMintTextKey = .moveFailed

    init(store: PendingFileMoveStore = PendingFileMoveStore(),
         tickets: FileOperationTicketStore = FileOperationTicketStore(), preferencesFile: URL? = nil,
         aliasAccessStore: DesktopAliasAccessStore = DesktopAliasAccessStore(),
         openWithAccessStore: OpenWithFolderAccessStore = OpenWithFolderAccessStore(),
         validateApplication: @escaping @Sendable (OpenWithApplication, URL) throws -> Void = OpenWithApplicationAccess.validate,
         desktopDirectory: URL = DesktopAliasService.desktopDirectory,
         resourceController: ResourceToolsController = .shared,
         renameOperations: BatchRenameOperations = .shared,
         ticketClock: @escaping @Sendable () -> Date = { Date() },
         fileInfoReader: @escaping FileInfoController.Reader = {
             try FileDigestService.calculate($0, choice: $1, cancellation: $2, progress: $3)
         }, contentPasteboard: NSPasteboard = .general,
         contentReader: @escaping FileContentCopyController.Reader = { try FileContentRead.read($0, cancellation: $1) },
         hiddenFilesToggle: @escaping @MainActor (AppLanguage) -> Void = { FinderHiddenFilesService.toggle(language: $0) },
         pathBarToggle: @escaping PathBarToggle = { directory, window, allowed in
             try await FinderPathBarService.toggle(in: directory, window: window, validate: allowed)
         }) {
        self.store = store
        self.tickets = tickets
        self.ticketClock = ticketClock
        self.hiddenFilesToggle = hiddenFilesToggle
        self.pathBarToggle = pathBarToggle
        self.preferencesFile = preferencesFile
        rememberedAccess = RememberedFileAccess(preferencesFile: preferencesFile)
        self.aliasAccessStore = aliasAccessStore
        self.openWithAccessStore = openWithAccessStore
        self.validateApplication = validateApplication
        self.desktopDirectory = desktopDirectory
        self.resourceController = resourceController
        self.renameOperations = renameOperations
        self.fileInfoReader = fileInfoReader
        self.contentPasteboard = contentPasteboard; self.contentReader = contentReader
        super.init()
    }

    func enqueue(_ url: URL) {
        if FileOperationTicketStore.isDefaultApplicationURL(url) {
            let release = reserveExternalPresentation()
            let intake = consumeTicket(url)
            Task {
                defer { release?() }
                let language = currentPreferences.language
                guard release != nil else {
                    _ = try? await intake.value
                    FavoriteFeedbackController.show(FileInfoText.busy.text(language), symbol: "exclamationmark.circle")
                    return
                }
                do {
                    guard let ticket = try await intake.value, case .defaultApplication(let selection) = ticket.request else {
                        throw FileInfoError.invalidSelection
                    }
                    let operation = DefaultApplicationOperation(preferencesFile: preferencesFile, finderVolumes: ticket.finderVolumes ?? [])
                    try await operation.present(selection)
                } catch FileInfoError.cancelled {
                } catch {
                    DefaultApplicationOperation(preferencesFile: preferencesFile).showError(error, language: language)
                }
            }
            return
        }
        if FileOperationTicketStore.isToggleHiddenFilesURL(url) || FileOperationTicketStore.isToggleFinderPathBarURL(url) {
            let release = reserveExternalPresentation()
            let intake = consumeTicket(url)
            Task {
                defer { release?() }
                guard let ticket = try? await intake.value, release != nil else { return }
                let store = FileMintPreferencesStore(fileURL: preferencesFile)
                let volumes = ticket.finderVolumes ?? []
                let preferences = store.load(finderVolumes: volumes)
                switch ticket.request {
                case .toggleHiddenFiles(let directory):
                    guard FileToolsPolicy.allowsHiddenFilesToggle(in: directory, preferences: preferences) else { return }
                    hiddenFilesToggle(preferences.language)
                case .toggleFinderPathBar(let directory, let pid, let number):
                    guard pid > 0, number > 0, directory.path != desktopDirectory.path,
                          FileToolsPolicy.allowsFinderPathBarToggle(in: directory, preferences: preferences) else { return }
                    do {
                        _ = try await pathBarToggle(directory, .init(processID: pid, windowNumber: number)) {
                            FileToolsPolicy.allowsFinderPathBarToggle(in: directory, preferences: store.load(finderVolumes: volumes))
                        }
                    } catch {
                        showPathBarError(error, language: preferences.language)
                    }
                default: return
                }
            }
            return
        }
        let isScan = FileOperationTicketStore.isScanQRCodeURL(url)
        let isCopy = FileOperationTicketStore.isCopyContentsURL(url)
        if isScan || isCopy || fileReadTask != nil {
            let accepted = (isCopy || isScan) && !isBusy && queue.isEmpty
            if accepted { operationIsBusy = true }
            immediateIntakes += 1
            let requestIntake = consumeTicket(url)
            let intake = Task {
                defer {
                    immediateIntakes -= 1
                    if accepted { operationIsBusy = false; fileReadTask = nil }
                    consumeQueue()
                }
                do {
                    let ticket = try await requestIntake.value
                    guard accepted else { showReadBusy(forScan: isScan); return }
                    guard !Task.isCancelled else { return }
                    guard let ticket else { throw FileInfoError.invalidSelection }
                    let volumes = ticket.finderVolumes ?? []
                    switch ticket.request {
                    case .copyContents(let selection, let changeCount):
                        await contentCopyController.copy(selection, expectedChangeCount: changeCount, finderVolumes: volumes)
                    case .scanQRCode(let files):
                        guard NSApp.modalWindow == nil, NSApp.windows.allSatisfy({ $0.attachedSheet == nil }) else {
                            showReadBusy(forScan: true); return
                        }
                        await qrCodeController.scan(files, finderVolumes: volumes)
                    default: throw FileInfoError.invalidSelection
                    }
                } catch {
                    if isScan {
                        FavoriteFeedbackController.show(ResourceError.invalidSelection.message(currentPreferences.language),
                                                        symbol: "exclamationmark.circle")
                    } else { contentCopyController.showInvalidRequest() }
                }
            }
            if accepted { fileReadTask = intake }
            return
        }
        if FileOperationTicketStore.isFileInfoURL(url) || fileInfoController.isWorking {
            // Consume immediately even when busy; a 60-second ticket must never
            // silently expire behind a long checksum calculation.
            let accepted = !isBusy && queue.isEmpty && FileOperationTicketStore.isFileInfoURL(url)
            if accepted { operationIsBusy = true }
            immediateIntakes += 1
            let requestIntake = consumeTicket(url)
            Task {
                defer {
                    immediateIntakes -= 1
                    if accepted { operationIsBusy = false }
                    consumeQueue()
                }
                do {
                    let ticket = try await requestIntake.value
                    guard accepted else { fileInfoController.showBusy(); return }
                    guard case .fileInfo(let selection) = ticket?.request else { fileInfoController.showInvalidRequest(); return }
                    try await fileInfoController.present(selection, finderVolumes: ticket?.finderVolumes ?? [])
                } catch { fileInfoController.showInvalidRequest() }
            }
            return
        }
        if FileOperationTicketStore.isBatchRenameURL(url) {
            // Reserve ownership before suspending. Even rejected requests are
            // consumed now, never behind the lifetime of an existing panel.
            let accepted = !isBusy && queue.isEmpty
            if accepted { operationIsBusy = true }
            immediateIntakes += 1
            let requestIntake = consumeTicket(url)
            Task {
                defer {
                    immediateIntakes -= 1
                    if accepted { operationIsBusy = false }
                    consumeQueue()
                }
                do {
                    let ticket = try await requestIntake.value
                    guard accepted else {
                        renameOperations.showBusy()
                        return
                    }
                    guard case .batchRename(let selection) = ticket?.request else {
                        renameOperations.showInvalidRequest()
                        return
                    }
                    try await renameOperations.present(selection: selection, preferencesFile: preferencesFile,
                                                       finderVolumes: ticket?.finderVolumes ?? [])
                } catch { renameOperations.show(error) }
            }
            return
        }
        // Claim the one-use transport now, even while another panel owns the
        // coordinator. Queue positions retain arrival order until execution.
        queue.append(.ticket(consumeTicket(url)))
        consumeQueue()
    }

    private func showReadBusy(forScan: Bool = false) {
        if forScan || qrCodeController.isScanning {
            FavoriteFeedbackController.show(FileInfoText.busy.text(currentPreferences.language), symbol: "exclamationmark.circle")
        } else { contentCopyController.showBusy() }
    }

    private func consumeTicket(_ url: URL) -> Task<FileOperationTicket?, Error> {
        let tickets = self.tickets
        // Task scheduling and an earlier operation must not age an inbound
        // request. Already-expired or future-dated tickets still fail at intake.
        let receivedAt = ticketClock()
        return Task.detached(priority: .userInitiated) {
            try tickets.consumeTicket(url, now: receivedAt)
        }
    }

    /// Recovery and undo share ownership with moves, native authorization and
    /// other panels. Passive discovery never reserves this guard.
    func batchRenameAction(_ action: BatchRenamePanelAction) {
        if fileReadTask != nil { showReadBusy(); return }
        if fileInfoController.isWorking { fileInfoController.showBusy(); return }
        guard !isBusy && queue.isEmpty else {
            renameOperations.showBusy()
            return
        }
        operationIsBusy = true
        Task {
            defer { operationIsBusy = false; consumeQueue() }
            do { try await renameOperations.perform(action, preferencesFile: preferencesFile) }
            catch { renameOperations.show(error) }
        }
    }

    /// This app-local entry cannot be constructed from a URL or ticket. The
    /// system picker provides the authority; Finder preferences are unchanged.
    @discardableResult
    func chooseImages(for tool: ResourceTool) -> Bool {
        if fileReadTask != nil { showReadBusy(); return false }
        if fileInfoController.isWorking { fileInfoController.showBusy(); return false }
        guard !isBusy else {
            if !resourceController.focusExistingPanel() {
                let alert = NSAlert()
                alert.messageText = text(.resourceTools)
                alert.informativeText = InterfaceText.busy.text(currentPreferences.language)
                alert.runModal()
            }
            return false
        }
        operationIsBusy = true
        defer { operationIsBusy = false; consumeQueue() }
        let picker = NSOpenPanel()
        picker.title = tool.title(currentPreferences.language)
        picker.message = tool == .removeMetadata
            ? ResourceText.metadataSelection.text(currentPreferences.language)
            : InterfaceText.chooseImages.text(currentPreferences.language)
        picker.canChooseDirectories = false
        picker.allowsMultipleSelection = true
        picker.allowedContentTypes = ResourceToolsPolicy.extensions(for: tool).sorted().compactMap { UTType(filenameExtension: $0) }
        guard picker.runModal() == .OK else { return false }
        guard ResourceToolsPolicy.allowsAppSelection(picker.urls, tool: tool) else {
            operationTitle = .resourceTools
            show(ResourceError.invalidSelection)
            return false
        }
        let grants = picker.urls.filter { $0.startAccessingSecurityScopedResource() }
        queue.append(.selectedImages(tool, picker.urls, grants: grants))
        return true
    }

    func cancelActiveReadsAndWait() async {
        let intake = fileReadTask
        intake?.cancel()
        if qrCodeController.isScanning { qrCodeController.close() }
        await contentCopyController.cancelAndWait()
        await intake?.value
        await fileInfoController.cancelAndWait()
    }

    private func consumeQueue() {
        guard !isBusy, !queue.isEmpty else { return }
        operationIsBusy = true
        Task {
            defer { operationIsBusy = false }
            while !queue.isEmpty {
                let entry = queue.removeFirst()
                do {
                    if case .selectedImages(let tool, let selection, let grants) = entry {
                        operationTitle = .resourceTools
                        access.append(contentsOf: grants)
                        try await resourceController.present(selection: selection, tool: tool, fromFinder: false)
                        releaseAccess()
                        continue
                    }
                    guard case .ticket(let intake) = entry else { continue }
                    if let ticket = try await intake.value {
                        switch ticket.request {
                        case .prepare, .perform: operationTitle = .moveFailed
                        case .batchRename: operationTitle = .batchRename
                        case .fileInfo: operationTitle = .fileInfo
                        case .defaultApplication: operationTitle = .changeDefaultApplication
                        case .copyContents: operationTitle = .copyFileContents
                        case .scanQRCode: operationTitle = .scanQRCode
                        case .toggleHiddenFiles: operationTitle = .fileVisibility
                        case .toggleFinderPathBar: operationTitle = .finderPathBar
                        case .permanentDelete: operationTitle = .permanentDelete
                        case .airDrop: operationTitle = .airDrop
                        case .desktopAlias: operationTitle = .sendAliasToDesktop
                        case .resource: operationTitle = .resourceTools
                        case .openWith, .openDirectory: operationTitle = .openWithApps
                        case .favoriteAdd, .favoriteLocate, .favoriteSearch: operationTitle = .favoriteLocations
                        }
                        try await handle(ticket)
                    }
                } catch { show(error) }
                releaseAccess()
            }
        }
    }

    private func handle(_ ticket: FileOperationTicket) async throws {
        let finderVolumes = ticket.finderVolumes ?? []
        let settings = FileMintPreferencesStore(fileURL: preferencesFile)
        var currentPreferences: FileMintPreferences { settings.load(finderVolumes: finderVolumes) }
        if !finderVolumes.isEmpty, currentPreferences.finderFolderURLs.isEmpty { throw FileMoveError.staleRequest }

        switch ticket.request {
        case .batchRename, .fileInfo, .defaultApplication, .copyContents, .scanQRCode, .toggleHiddenFiles, .toggleFinderPathBar:
            // These payloads are valid only on their immediate-intake routes.
            throw FileMoveError.staleRequest
        case .favoriteAdd(let items):
            let selection = items.map(\.source)
            guard FavoriteLocationsPolicy.canAdd(selection, isItemMenu: true,
                preferences: currentPreferences) else { throw FavoriteLocationError.invalidSelection }
            var bookmarks: [String: Data] = [:]
            guard try authorizeParents(of: selection, bookmarks: &bookmarks, readOnly: true, finderVolumes: finderVolumes) else { return }
            try requireResolvedSelection(selection, preferences: currentPreferences)
            guard FavoriteLocationsPolicy.canAdd(selection, isItemMenu: true,
                preferences: currentPreferences) else { throw FavoriteLocationError.invalidSelection }
            let result = try await FavoriteLocationsModel.shared.add(selection, expected: items) {
                // Bookmark capture now suspends the main actor. Recheck policy
                // inside the serialized transaction before publishing the add.
                let preferences = settings.load(finderVolumes: finderVolumes)
                return FavoriteLocationsPolicy.canAdd(selection, isItemMenu: true, preferences: preferences)
                    && selection.allSatisfy { FolderScope.containsResolvedItem($0, in: preferences.finderFolderURLs) }
            }
            let language = currentPreferences.language
            let message = String(format: FavoriteText.added.text(language), result.added, result.duplicates)
            FavoriteLocationsModel.shared.message = message
            FavoriteFeedbackController.show(message)

        case .favoriteLocate(let id):
            try await FavoriteLocationsModel.shared.locate(id)

        case .favoriteSearch:
            FavoriteQuickPanelController.shared.show()

        case .openWith(let reference, let selection):
            try await openWith(reference, target: .selection(selection), mode: nil, finderVolumes: finderVolumes)

        case .openDirectory(let reference, let directory, let mode):
            try await openWith(reference, target: .directory(directory), mode: mode, finderVolumes: finderVolumes)

        case .resource(let tool, let items):
            let selection = items.map(\.source)
            guard ResourceToolsPolicy.availableTools(selection: selection, isItemMenu: true,
                preferences: currentPreferences).contains(tool) else { throw ResourceError.disabled }
            var bookmarks: [String: Data] = [:]
            guard try authorizeParents(of: selection, bookmarks: &bookmarks, readOnly: true, finderVolumes: finderVolumes) else { return }
            try requireResolvedSelection(selection, preferences: currentPreferences)
            guard ResourceToolsPolicy.availableTools(selection: selection, isItemMenu: true,
                preferences: currentPreferences).contains(tool) else { throw ResourceError.disabled }
            try await resourceController.present(selection: selection, tool: tool, expected: items, finderVolumes: finderVolumes)

        case .prepare(let items):
            let selection = items.map(\.source)
            guard FileToolsPolicy.availableTools(selection: selection, isItemMenu: true,
                preferences: currentPreferences).contains(.move) else { throw FileMoveError.disabled }
            var bookmarks: [String: Data] = [:]
            guard try authorizeParents(of: selection, bookmarks: &bookmarks, finderVolumes: finderVolumes) else { return }
            try requireResolvedSelection(selection, preferences: currentPreferences)
            guard FileToolsPolicy.availableTools(selection: selection, isItemMenu: true,
                preferences: currentPreferences).contains(.move) else { throw FileMoveError.disabled }
            let store = self.store
            try await Task.detached(priority: .userInitiated) {
                var pending = try PendingFileMove.validate(captured: items)
                let preferences = settings.load(finderVolumes: finderVolumes)
                guard FileMovePolicy.isEnabled(preferences, pending: pending) else { throw FileMoveError.disabled }
                let sourceVolumes = FinderExternalVolume.bindings(for: selection, manualRoots: [], mounted: finderVolumes)
                pending.finderVolumes = sourceVolumes.isEmpty ? nil : sourceVolumes
                try store.replaceSelection(pending)
            }.value

        case .permanentDelete(let items, let confirmation):
            let selection = items.map(\.source)
            try require(.permanentDelete, selection: selection, preferences: currentPreferences)
            var bookmarks: [String: Data] = [:]
            guard try authorizeParents(of: selection, bookmarks: &bookmarks, finderVolumes: finderVolumes) else { return }
            try requireResolvedSelection(selection, preferences: currentPreferences)
            try require(.permanentDelete, selection: selection, preferences: currentPreferences)
            try await Task.detached(priority: .userInitiated) { try FileDeletionService.validate(items) }.value
            let requiresConfirmation = DeleteConfirmation.isRequired(captured: confirmation, current: currentPreferences.fileTools.deleteConfirmation)
            if requiresConfirmation {
                let alert = NSAlert()
                alert.alertStyle = .warning
                alert.messageText = String(format: text(.deleteConfirmTitle), items.count)
                alert.informativeText = text(.deleteConfirmMessage)
                alert.addButton(withTitle: text(.cancel))
                alert.addButton(withTitle: text(.permanentDelete))
                alert.buttons[0].keyEquivalent = "\r"
                alert.buttons[1].keyEquivalent = ""
                NSApp.activate(ignoringOtherApps: true)
                guard alert.runModal() == .alertSecondButtonReturn else { return }
            }
            try requireResolvedSelection(selection, preferences: currentPreferences)
            try require(.permanentDelete, selection: selection, preferences: currentPreferences)
            try await Task.detached(priority: .userInitiated) {
                try FileDeletionService.performPerItem(items: items) { item in
                    let preferences = settings.load(finderVolumes: finderVolumes)
                    return FileToolsPolicy.availableTools(selection: [item.source], isItemMenu: true,
                        preferences: preferences).contains(.permanentDelete) &&
                        FolderScope.containsResolvedItem(item.source, in: preferences.finderFolderURLs) &&
                        (requiresConfirmation || preferences.fileTools.deleteConfirmation == .silent)
                }
            }.value

        case .airDrop(let selection):
            try require(.airDrop, selection: selection, preferences: currentPreferences)
            var bookmarks: [String: Data] = [:]
            guard try authorizeParents(of: selection, bookmarks: &bookmarks, readOnly: true, finderVolumes: finderVolumes) else { return }
            try requireResolvedSelection(selection, preferences: currentPreferences)
            try require(.airDrop, selection: selection, preferences: currentPreferences)
            guard let service = NSSharingService(named: .sendViaAirDrop), service.canPerform(withItems: selection) else {
                showMessage(.airDropUnavailable)
                return
            }
            sharingService = service
            service.delegate = self
            defer { sharingService?.delegate = nil; sharingService = nil }
            NSApp.activate(ignoringOtherApps: true)
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                sharingContinuation = continuation
                service.perform(withItems: selection)
            }

        case .desktopAlias(let items):
            let selection = items.map(\.source)
            try require(.desktopAlias, selection: selection, preferences: currentPreferences)
            var bookmarks = try aliasAccessStore.load()
            let desktop = desktopDirectory.resolvingSymlinksInPath().standardizedFileURL.path
            let groups = Dictionary(grouping: selection) { $0.deletingLastPathComponent().standardizedFileURL }
            for parent in uniqueParents(selection) where parent.resolvingSymlinksInPath().standardizedFileURL.path != desktop {
                guard try authorize(parent, bookmarks: &bookmarks, reading: groups[parent, default: []],
                                    finderVolumes: finderVolumes) else { return }
                try aliasAccessStore.save(bookmarks)
            }
            guard try authorize(desktopDirectory, bookmarks: &bookmarks,
                                message: .desktopAliasAuthorize) else { return }
            try aliasAccessStore.save(bookmarks)
            try requireResolvedSelection(selection, preferences: currentPreferences)
            try require(.desktopAlias, selection: selection, preferences: currentPreferences)
            let directory = desktopDirectory
            _ = try await Task.detached(priority: .userInitiated) {
                try DesktopAliasService.performPerItem(items: items, in: directory) { item in
                    let preferences = settings.load(finderVolumes: finderVolumes)
                    return FileToolsPolicy.availableTools(selection: [item.source], isItemMenu: true,
                        preferences: preferences).contains(.desktopAlias)
                        && FolderScope.containsResolvedItem(item.source, in: preferences.finderFolderURLs)
                }
            }.value

        case .perform(let batchID, let destination):
            guard let pending = try store.load(), pending.id == batchID else { throw FileMoveError.staleRequest }
            let sourceVolumes = pending.finderVolumes ?? []
            let sourcePreferences = settings.load(finderVolumes: sourceVolumes)
            guard FileMovePolicy.isEnabled(sourcePreferences, pending: pending),
                  FolderScope.contains(destination, in: currentPreferences.finderFolderURLs) else { throw FileMoveError.disabled }
            try FileMovePolicy.validateDestination(destination, items: pending.items)
            var bookmarks: [String: Data] = [:]
            let sources = pending.items.map(\.source)
            guard try authorizeParents(of: sources, bookmarks: &bookmarks, finderVolumes: sourceVolumes) else { return }
            guard try authorize(destination, bookmarks: &bookmarks, finderVolumes: finderVolumes) else { return }
            try requireResolvedSelection(sources, preferences: settings.load(finderVolumes: sourceVolumes))
            guard FolderScope.containsResolvedDirectory(destination, in: currentPreferences.finderFolderURLs) else {
                throw FileMoveError.disabled
            }
            let store = self.store
            try await Task.detached(priority: .userInitiated) {
                try FileMoveService().performPerItem(batchID: batchID, to: destination, store: store) { item in
                    let destinationPreferences = settings.load(finderVolumes: finderVolumes)
                    let itemVolumes = FinderExternalVolume.bindings(for: [item.source], manualRoots: [], mounted: sourceVolumes)
                    let sourcePreferences = itemVolumes == finderVolumes
                        ? destinationPreferences : settings.load(finderVolumes: itemVolumes)
                    return FileToolsPolicy.availableTools(selection: [item.source], isItemMenu: true,
                        preferences: sourcePreferences).contains(.move) &&
                        FolderScope.containsResolvedDirectory(destination, in: destinationPreferences.finderFolderURLs) &&
                        FolderScope.containsResolvedItem(item.source, in: sourcePreferences.finderFolderURLs)
                }
            }.value
        }
    }

    private func openWith(_ reference: OpenWithApplicationReference, target: OpenWithTarget,
                          mode: TerminalOpenMode?, finderVolumes: [FinderExternalVolume]) async throws {
        let settings = FileMintPreferencesStore(fileURL: preferencesFile)
        func currentConfiguration(matching saved: OpenWithApplication? = nil) throws -> (FileMintPreferences, OpenWithApplication) {
            let preferences = settings.load(finderVolumes: finderVolumes)
            guard let app = OpenWithPolicy.application(for: reference, target: target, preferences: preferences),
                  mode == nil || mode == app.terminalOpenMode,
                  saved == nil || saved?.bookmark == app.bookmark else { throw OpenWithError.changedConfiguration }
            return (preferences, app)
        }
        let (_, application) = try currentConfiguration()
        let validate = validateApplication
        let applicationURL = try await Task.detached(priority: .userInitiated) {
            try OpenWithApplicationAccess.resolve(application)
        }.value
        let started = applicationURL.startAccessingSecurityScopedResource()
        defer { if started { applicationURL.stopAccessingSecurityScopedResource() } }
        let identity = try await Task.detached(priority: .userInitiated) {
            let identity = try CreationDirectoryIdentity.capture(applicationURL)
            try validate(application, applicationURL)
            return identity
        }.value
        let (preferences, _) = try currentConfiguration(matching: application)
        let folderAccess = try OpenWithFolderAccess(store: openWithAccessStore, remembered: rememberedAccess)
        defer { folderAccess.release() }
        switch target {
        case .selection(let selection):
            let groups = Dictionary(grouping: selection) { $0.deletingLastPathComponent().standardizedFileURL }
            for parent in uniqueParents(selection) {
                guard try folderAccess.authorize(parent, folders: preferences.finderFolderURLs,
                    language: preferences.language, configuredBookmarks: preferences.monitoredFolderBookmarks,
                    reading: groups[parent, default: []]) else { return }
            }
        case .directory(let directory):
            guard try folderAccess.authorize(directory, folders: preferences.finderFolderURLs,
                language: preferences.language, configuredBookmarks: preferences.monitoredFolderBookmarks) else { return }
        }
        // The picker and both reads can suspend. Check the app object and the latest
        // configuration before saving any new grants or dispatching the captured URLs.
        try await Task.detached(priority: .userInitiated) {
            try validate(application, applicationURL)
            guard try CreationDirectoryIdentity.capture(applicationURL) == identity else {
                throw OpenWithError.unavailableApplication
            }
        }.value
        let (current, _) = try currentConfiguration(matching: application)
        switch target {
        case .selection(let selection):
            try requireResolvedSelection(selection, preferences: current)
            for item in selection { try FolderAccess.checkAccess(to: item, mode: R_OK) }
            try folderAccess.save()
            try await OpenWithApplicationAccess.open(selection, with: applicationURL)
        case .directory(let directory):
            let values = try? directory.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey, .isSymbolicLinkKey, .isAliasFileKey])
            guard values?.isDirectory == true, values?.isPackage != true,
                  values?.isSymbolicLink != true, values?.isAliasFile != true else {
                throw OpenWithError.missingDirectory
            }
            guard FolderScope.containsResolvedDirectory(directory, in: current.finderFolderURLs) else {
                throw OpenWithError.changedConfiguration
            }
            try folderAccess.save()
            try await TerminalDirectoryLauncher.open(directory, with: application,
                applicationURL: applicationURL, mode: application.terminalOpenMode)
        }
    }

    private func text(_ key: FileMintTextKey) -> String {
        FileMintStrings.text(key, language: currentPreferences.language)
    }

    private func require(_ tool: FileTool, selection: [URL], preferences: FileMintPreferences) throws {
        guard FileToolsPolicy.availableTools(selection: selection, isItemMenu: true,
            preferences: preferences).contains(tool) else { throw FileMoveError.disabled }
    }

    private func requireResolvedSelection(_ selection: [URL], preferences: FileMintPreferences) throws {
        let roots = preferences.finderFolderURLs
        guard selection.allSatisfy({ FolderScope.containsResolvedItem($0, in: roots) }) else {
            throw FileMoveError.disabled
        }
    }

    func sharingService(_ sharingService: NSSharingService, didShareItems items: [Any]) {
        let continuation = sharingContinuation
        sharingContinuation = nil
        continuation?.resume()
    }

    func sharingService(_ sharingService: NSSharingService, didFailToShareItems items: [Any], error: Error) {
        let continuation = sharingContinuation
        sharingContinuation = nil
        if (error as NSError).code == NSUserCancelledError {
            continuation?.resume()
        } else { continuation?.resume(throwing: error) }
    }

    private var currentPreferences: FileMintPreferences { FileMintPreferencesStore(fileURL: preferencesFile).load() }

    private func uniqueParents(_ selection: [URL]) -> [URL] {
        var seen = Set<String>()
        return selection.map { $0.deletingLastPathComponent().standardizedFileURL }
            .filter { seen.insert($0.path).inserted }
    }

    private func authorizeParents(of selection: [URL], bookmarks: inout [String: Data], readOnly: Bool = false,
                                  finderVolumes: [FinderExternalVolume]) throws -> Bool {
        let groups = Dictionary(grouping: selection) { $0.deletingLastPathComponent().standardizedFileURL }
        for parent in uniqueParents(selection) {
            let items = readOnly ? groups[parent, default: []] : []
            guard try authorize(parent, bookmarks: &bookmarks, reading: items, finderVolumes: finderVolumes) else { return false }
        }
        return true
    }

    /// Keep settings and operation-specific grants alive through worker cleanup.
    private func authorize(_ directory: URL, bookmarks: inout [String: Data], reading items: [URL] = [],
                           message: FileMintTextKey = .fileOperationAuthorize,
                           finderVolumes: [FinderExternalVolume] = []) throws -> Bool {
        let isReadOnly = !items.isEmpty
        let requiresFinderScope = message != .desktopAliasAuthorize
        let settings = FileMintPreferencesStore(fileURL: preferencesFile)
        let preferences = settings.load(finderVolumes: finderVolumes)
        if requiresFinderScope, !finderVolumes.isEmpty, preferences.finderFolderURLs.isEmpty { throw FileMoveError.disabled }
        access += FolderAccess.startSavedAccess(to: directory, in: preferences, requiresFinderScope: requiresFinderScope)
        let mode: RememberedFileAccess.Mode = isReadOnly ? .read : .write
        access += rememberedAccess.start(for: items.isEmpty ? [directory] : items, folders: items.isEmpty,
                                         mode: mode, roots: requiresFinderScope ? preferences.finderFolderURLs : nil)
        let savedAncestors = bookmarks.keys.filter { $0 != directory.path }.map { URL(fileURLWithPath: $0, isDirectory: true) }
        access += FolderAccess.startSavedAccess(to: directory, roots: savedAncestors, bookmarks: bookmarks)
        if let data = bookmarks[directory.path] {
            var stale = false
            if let restored = try? URL(resolvingBookmarkData: data, options: [.withSecurityScope, .withoutUI],
                relativeTo: nil, bookmarkDataIsStale: &stale),
               restored.standardizedFileURL.path == directory.standardizedFileURL.path,
               restored.startAccessingSecurityScopedResource() {
                access.append(restored)
                if stale && !isReadOnly {
                    bookmarks[directory.path] = try restored.bookmarkData(options: .withSecurityScope,
                        includingResourceValuesForKeys: nil, relativeTo: nil)
                }
            }
        }
        func check() throws {
            if items.isEmpty { try FolderAccess.checkDirectory(directory, mode: R_OK | W_OK) }
            else { for item in items { try FolderAccess.checkAccess(to: item, mode: R_OK, followSymbolicLinks: false) } }
        }
        do { try check(); return true }
        catch where FolderAccess.isPermissionError(error) {
            let roots = preferences.finderFolderURLs
            if FolderScope.contains(directory, in: roots), FolderScope.directoryAccess(directory, in: roots) == .outsideScope {
                throw FileMoveError.disabled
            }
        }
        let language = preferences.language
        let detail = isReadOnly ? FileMintStrings.text(message, language: language)
            : FileMintStrings.text(message, language: language) + "\n" + FileMintStrings.text(.directoryWriteAuthorizationHint, language: language)
        let panel = FolderAccess.authorizationPanel(for: directory, selection: .folder, language: language,
                                                     detail: detail)
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let chosen = panel.url else { return false }
        defer { chosen.stopAccessingSecurityScopedResource() }
        guard chosen.resolvingSymlinksInPath().standardizedFileURL.path ==
            directory.resolvingSymlinksInPath().standardizedFileURL.path else {
            showMessage(.moveChooseExactFolder)
            return false
        }
        let started = chosen.startAccessingSecurityScopedResource()
        if started { access.append(chosen) }
        try check()
        let roots = settings.load(finderVolumes: finderVolumes).finderFolderURLs
        if requiresFinderScope, !finderVolumes.isEmpty, roots.isEmpty { throw FileMoveError.disabled }
        let canonical = directory.resolvingSymlinksInPath().standardizedFileURL
        if requiresFinderScope, FolderScope.containsResolvedDirectory(canonical, in: roots) {
            access.append(try rememberedAccess.remember(chosen, target: canonical, folder: true, mode: mode, roots: roots))
        }
        let options: URL.BookmarkCreationOptions = isReadOnly ? [.withSecurityScope, .securityScopeAllowOnlyReadAccess] : .withSecurityScope
        bookmarks[directory.path] = try chosen.bookmarkData(options: options,
            includingResourceValuesForKeys: nil, relativeTo: nil)
        return true
    }

    private func releaseAccess() {
        for url in access { url.stopAccessingSecurityScopedResource() }
        access = []
    }

    private func showPathBarError(_ error: Error, language: AppLanguage) {
        func text(_ key: FileMintTextKey) -> String { FileMintStrings.text(key, language: language) }
        switch error as? FinderPathBarServiceError {
        case .denied:
            let alert = NSAlert()
            alert.messageText = text(.finderPathBar)
            alert.informativeText = text(.pathBarPermission)
            alert.addButton(withTitle: text(.openSystemSettings))
            alert.addButton(withTitle: text(.cancel)).keyEquivalent = "\u{1b}"
            NSApp.activate(ignoringOtherApps: true)
            if alert.runModal() == .alertFirstButtonReturn {
                let url = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Automation")!
                if !NSWorkspace.shared.open(url) {
                    NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app"))
                }
            }
        case .authorizedRetry:
            FavoriteFeedbackController.show(text(.pathBarRetry), symbol: "checkmark.circle")
        case .stale:
            FavoriteFeedbackController.show(text(.pathBarStale), symbol: "info.circle")
        case .unconfirmed:
            FavoriteFeedbackController.show(text(.pathBarUnconfirmed), symbol: "exclamationmark.circle")
        case .unavailable, nil:
            FavoriteFeedbackController.show(text(.pathBarUnavailable), symbol: "info.circle")
        }
    }

    private func show(_ error: Error) {
        if (error as? FileInfoError) == .accessSaveFailed {
            let alert = NSAlert()
            alert.messageText = text(operationTitle)
            alert.informativeText = FileInfoText.accessSaveFailed.text(currentPreferences.language)
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
            return
        }
        if operationTitle == .favoriteLocations {
            let alert = NSAlert()
            alert.messageText = text(.favoriteLocations)
            alert.informativeText = error.localizedDescription
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
            return
        }
        if operationTitle == .openWithApps {
            showMessage((error as? OpenWithError)?.messageKey ?? .openWithFailed)
            return
        }
        if let error = error as? ResourceError {
            let alert = NSAlert()
            alert.messageText = text(.resourceTools)
            alert.informativeText = error.message(currentPreferences.language)
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
            return
        }
        if let failure = error as? DesktopAliasFailure {
            let alert = NSAlert()
            alert.messageText = text(.sendAliasToDesktop)
            alert.informativeText = String(format: text(.desktopAliasFailedCount), failure.completed, failure.total - failure.completed)
            if let issue = failure.publication { alert.informativeText += "\n" + issue.message(currentPreferences.language) }
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
            return
        }
        if let failure = error as? FileDeletionFailure {
            let alert = NSAlert()
            alert.messageText = text(.permanentDelete)
            alert.informativeText = String(format: text(.deleteFailedCount), failure.completed, failure.total - failure.completed)
            if let issue = failure.publication { alert.informativeText += "\n" + issue.message(currentPreferences.language) }
            if let url = failure.recoveryURL {
                alert.informativeText += "\n" + String(format: text(.fileOperationRecoveryPath), url.path)
            }
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
            return
        }
        if operationTitle != .moveFailed {
            showMessage(.fileOperationFailed)
            return
        }
        if let error = error as? FileMoveError {
            if case .restoreBlocked(let staged, let destination) = error {
                let alert = NSAlert()
                alert.messageText = text(.moveFailed)
                alert.informativeText = String(format: text(.moveRestoreBlocked), staged.path, destination.path)
                NSApp.activate(ignoringOtherApps: true)
                alert.runModal()
                return
            }
            if case .retryDestination(let destination) = error {
                let alert = NSAlert()
                alert.messageText = text(.moveFailed)
                alert.informativeText = String(format: text(.moveRetryDestination), destination.path)
                NSApp.activate(ignoringOtherApps: true)
                alert.runModal()
                return
            }
            if let recovery = error.recoveryURL {
                let alert = NSAlert()
                alert.messageText = text(.moveFailed)
                alert.informativeText = String(format: text(.fileOperationRecoveryPath), recovery.path)
                NSApp.activate(ignoringOtherApps: true)
                alert.runModal()
                return
            }
            let key: FileMintTextKey = switch error {
            case .invalidSelection: .moveInvalidSelection
            case .sourceChanged: .moveSourceChanged
            case .copiedSourceRetained: .moveCopiedSourceRetained
            case .retryDestination: .moveRetryDestination
            case .restoreBlocked: .moveRestoreBlocked
            case .sourceRestored: .moveSourceRestored
            case .invalidDestination: .moveInvalidDestination
            case .destinationExists: .moveDestinationExists
            case .staleRequest: .moveStaleRequest
            case .disabled: .moveDisabled
            case .recoveryRequired: .moveSourceChanged
            }
            showMessage(key)
        } else {
            let alert = NSAlert()
            alert.messageText = FileMintStrings.text(operationTitle, language: currentPreferences.language)
            alert.informativeText = PublicationFailure.issue(for: error)?.message(currentPreferences.language)
                ?? error.localizedDescription
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }

    private func showMessage(_ key: FileMintTextKey) {
        let alert = NSAlert()
        alert.messageText = FileMintStrings.text(operationTitle, language: currentPreferences.language)
        alert.informativeText = FileMintStrings.text(key, language: currentPreferences.language)
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}
