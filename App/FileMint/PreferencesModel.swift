import AppKit
import Combine
import FileMintCore
import FileMintImages
import UniformTypeIdentifiers
import Foundation
import SwiftUI

@MainActor
final class PreferencesModel: ObservableObject {
    static let shared = PreferencesModel()
    enum Pane: String, CaseIterable, Identifiable {
        case fileTypes, creation, fileTools, resourceTools, openWith, favoriteLocations, fileDrawer, shortcuts, launchers, general, folders, fileAccess, about
        var id: String { rawValue }
    }
    @Published var selectedPane: Pane = .general
    @Published var preferences: FileMintPreferences {
        didSet {
            if preferences.appearance != oldValue.appearance { applyAppearance() }
        }
    }
    @Published var lastError: String?
    @Published var extensionEnabled = false
    @Published private(set) var firstFileName: String?
    @Published private(set) var guideFolder: URL?
    @Published var loginItemState: LoginItemState = .notRegistered
    @Published private(set) var failedLoginItemChoice: Bool?
    @Published var isUpdatingLoginItem = false
    @Published var isChoosingOpenWithApp = false
    let directoryAccessChanged = PassthroughSubject<Void, Never>()
    private var directoryGrantObserver: AnyCancellable?
    private let loginItemService: any LoginItemManaging
    private var startupTask: Task<Void, Never>?
    private let store: FileMintPreferencesStore
    private let quickCreationTickets: QuickCreationTicketStore
    let documentTemplates: DocumentTemplateStore
    @Published var isImportingDocument = false
    private var preferenceObserver: NSObjectProtocol?
    private var isImportingSettings = false
    private(set) var openingGate = CreationOpeningGate(enabled: false)
    @Published private(set) var committedPreferences: FileMintPreferences = .default
    let globalShortcuts = GlobalShortcutController()
    let drawerShortcuts = GlobalShortcutController()
    lazy var postCreationExecutor = PostCreationActionExecutor(gate: { [weak self] in self?.openingGate ?? .init(enabled: false) })
    var hasTemplateModalWork = false
    @Published var packageReview: TemplatePackageReview?
    @Published var isValidatingPackage = false
    private var packageValidationTask: Task<Void, Never>?
    @Published var isMutatingTemplates = false
    @Published private(set) var isStartupReady = false
    lazy var externalInvocations = ExternalInvocationCoordinator(model: self)
    var integrationsState: IntegrationsModel?
    var launcherScriptStore: LauncherScriptStore {
        .init(file: (store.location ?? FileMintStorage.directory.appendingPathComponent("preferences.json"))
            .deletingLastPathComponent().appendingPathComponent("launcher-scripts.json"))
    }
    var templateRecoveryError: String?
    var templateMutationAllowed: Bool { !isMutatingTemplates && templateRecoveryError == nil }

    func workflowText(_ key: TemplateWorkflowText) -> String { key.text(preferences.language) }
    func creationSnapshot(template: FileTemplate?, selection: CreationActionSelection, temporaryApplication: CreationApplication? = nil) -> CreationFollowUp {
        var snapshot = committedPreferences
        if let temporaryApplication { snapshot.creationApplications.append(temporaryApplication) }
        return .init(selection: selection, template: template, preferences: snapshot, gate: openingGate)
    }
    func setCreationFeature(opening: Bool? = nil, preview: Bool? = nil) {
        let previous = preferences
        if let opening { preferences.creationOpeningEnabled = opening }
        if let preview { preferences.templatePreviewEnabled = preview }
        if !save() { preferences = previous }
    }
    func chooseCreationApplication() async throws -> CreationApplication? {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.applicationBundle]
        picker.canChooseDirectories = false; picker.allowsMultipleSelection = false
        picker.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        picker.title = workflowText(.chooseApp)
        guard picker.runModal() == .OK, let url = picker.url else { return nil }
        pendingCreationWork += 1
        defer { pendingCreationWork -= 1 }
        let app = try await Task.detached { try OpenWithApplicationAccess.capture(url) }.value
        return .init(id: app.id, hint: .init(bundleIdentifier: app.bundleIdentifier, displayName: app.name), url: app.url, bookmark: app.bookmark)
    }
    private func reserveSearchKeys(_ search: GlobalShortcutPreferences) -> Bool {
        var keys: Set<GlobalShortcut> = [.suggested]
        if let saved = search.combination { keys.insert(saved) }
        return drawerShortcuts.reserve(keys)
    }

    private func commitFeatureState(recheckDrawer: Bool = false) {
        let previous = committedPreferences
        committedPreferences = preferences
        FileMintTheme.shared.apply(committedPreferences)
        if previous.fileDrawer.defaultDirectoryPath != preferences.fileDrawer.defaultDirectoryPath ||
            previous.fileDrawer.enabled != preferences.fileDrawer.enabled ||
            previous.monitoredFolderBookmarks != preferences.monitoredFolderBookmarks {
            directoryAccessChanged.send()
        }
        let search = preferences.globalShortcut
        let drawer = preferences.fileDrawer.effectiveShortcut
        let reservationChanged = reserveSearchKeys(search)
        globalShortcuts.releaseObsoleteBinding(for: search)
        drawerShortcuts.releaseObsoleteBinding(for: drawer)
        globalShortcuts.reloadSavedConfiguration(search)
        drawerShortcuts.reloadSavedConfiguration(drawer, retry: reservationChanged || recheckDrawer)
        openingGate.commit(enabled: preferences.creationOpeningEnabled)
        CustomFileSavePanelController.shared.updateFeatures(preferences)
    }
    private func configureCreationPanel() {
        CustomFileSavePanelController.shared.finderRoots = { [weak self] volumes in
            self?.committedPreferences.validatingFinderVolumes(volumes).finderFolderURLs ?? []
        }
        CustomFileSavePanelController.shared.startFolderAccess = { [weak self] directory, source, volumes in
            self?.startCreationAccess(to: directory, fromFinder: source == .finder, external: source == .external,
                                      finderVolumes: volumes) ?? []
        }
        CustomFileSavePanelController.shared.rememberAuthorizedFolder = { [weak self] chosen in
            guard let self else { throw FileInfoError.accessSaveFailed }
            try self.rememberedFileAccess.rememberWriteDirectory(chosen)
        }
        CustomFileSavePanelController.shared.checkCreationFolder = { [weak self] directory, restored in
            await self?.permissionFailure(at: directory, restored: restored) ?? .authorize
        }
        CustomFileSavePanelController.shared.loadApplicationIcon = { application in
            await CreationApplicationPresentation.icon(for: application)
        }
        CustomFileSavePanelController.shared.makeDocumentPreview = { template, assets, language in
            let surface = TemplatePreviewSurface()
            surface.show(template, assets: assets, language: language, capturedAt: CreationContentResolver.exampleDate)
            return (surface, { surface.close() })
        }
        CustomFileSavePanelController.shared.snapshotFollowUp = { [weak self] template, selection, application in
            self?.creationSnapshot(template: template, selection: selection, temporaryApplication: application)
        }
        CustomFileSavePanelController.shared.completeCreation = { [weak self] result, followUp, language in
            guard let self else { return }
            self.recordFirstFile(result)
            guard let followUp else { return }
            await self.postCreationExecutor.complete(result, followUp: followUp, language: language)
        }
        CustomFileSavePanelController.shared.chooseApplication = { [weak self] in
            try await self?.chooseCreationApplication()
        }
    }

    init(store: FileMintPreferencesStore = FileMintPreferencesStore(), documentTemplates: DocumentTemplateStore = DocumentTemplateStore(),
         quickCreationTickets: QuickCreationTicketStore = QuickCreationTicketStore(),
         loginItemService: any LoginItemManaging = LoginItemService(),
         startupPreparation: (@MainActor () async -> Void)? = nil) {
        self.loginItemService = loginItemService
        self.store = store
        self.quickCreationTickets = quickCreationTickets
        self.documentTemplates = documentTemplates
        let loaded = store.loadWithStatus()
        preferences = loaded.preferences
        committedPreferences = loaded.preferences
        FileMintTheme.shared.apply(loaded.preferences)
        directoryGrantObserver = NotificationCenter.default.publisher(for: RememberedFileAccess.directoryWritesChanged)
            .sink { [weak self] _ in self?.directoryAccessChanged.send() }
        _ = reserveSearchKeys(loaded.preferences.globalShortcut)
        globalShortcuts.reloadSavedConfiguration(loaded.preferences.globalShortcut)
        drawerShortcuts.reloadSavedConfiguration(loaded.preferences.fileDrawer.effectiveShortcut)
        openingGate = .init(enabled: loaded.preferences.creationOpeningEnabled)
        configureCreationPanel()
        if loaded.requiresRecovery {
            lastError = FileMintStrings.text(.preferencesRecoveryRequired, language: loaded.preferences.language)
        }
        applyAppearance()
        refreshStatus()
        templateRecoveryError = workflowText(.recoveryNeeded)
        startupTask = Task { await recoverTemplateTransactions(); await startupPreparation?(); isStartupReady = true }
        preferenceObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name(FileMintAppGroup.preferencesDidChangeNotification), object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                let loaded = self.store.load()
                guard loaded != self.preferences else { return }
                self.preferences = loaded
                self.commitFeatureState()
            }
        }
    }

    var enabledTemplates: [FileTemplate] { TemplateCatalog.enabledTemplates(from: preferences.templates) }
    func text(_ key: FileMintTextKey) -> String { FileMintStrings.text(key, language: preferences.language) }
    var finderSettingsPath: String {
        if #available(macOS 15, *) { return text(.finderSettingsPathModern) }
        return text(.finderSettingsPathLegacy)
    }
    func templateDisplayName(for template: FileTemplate) -> String {
        FileMintStrings.templateDisplayName(for: template, language: preferences.language)
    }
    func refreshStatus() {
        extensionEnabled = FinderIntegrationStatus.isEnabled
        loginItemState = loginItemService.state
        guard loginItemService.isInstalled, preferences.hasAttemptedLoginItemSetup,
              !isUpdatingLoginItem, failedLoginItemChoice == nil else { return }
        let actual = loginItemState == .enabled || loginItemState == .requiresApproval
        if preferences.launchAtLogin != actual {
            preferences.launchAtLogin = actual
            save()
        }
    }

    var loginItemHint: String? {
        if LoginItemService.isDevelopmentBuild { return text(.loginDevelopmentBuild) }
        if !loginItemService.isInstalled { return text(.loginInstallFirst) }
        if let failedLoginItemChoice { return text(failedLoginItemChoice ? .loginRegistrationFailed : .loginRemovalFailed) }
        if loginItemState == .requiresApproval { return text(.loginNeedsApproval) }
        return nil
    }

    func prepareLoginItemIfNeeded() async {
        await startupTask?.value
        guard loginItemService.isInstalled, let wantsEnabled = store.loadWithStatus().initialLoginItemChoice else { return }
        let state = loginItemService.state
        if LoginItemPolicy.shouldRegisterInitially(wantsEnabled: wantsEnabled,
            attempted: false, status: state, installed: true) {
            await setLaunchAtLogin(true)
        } else if !wantsEnabled && (state == .enabled || state == .requiresApproval) {
            await setLaunchAtLogin(false)
        } else {
            guard markLoginItemSetupAttempted() else { return }
            refreshStatus()
        }
    }

    private func markLoginItemSetupAttempted() -> Bool {
        guard !committedPreferences.hasAttemptedLoginItemSetup else { return true }
        let previous = preferences
        preferences.hasAttemptedLoginItemSetup = true
        guard save() else { preferences = previous; return false }
        return true
    }

    func retryLoginItemChange() async {
        guard let failedLoginItemChoice else { return }
        await setLaunchAtLogin(failedLoginItemChoice)
    }

    func setLaunchAtLogin(_ enabled: Bool) async {
        await startupTask?.value
        guard !isUpdatingLoginItem else { return }
        guard loginItemService.isInstalled else {
            guard !LoginItemService.isDevelopmentBuild else { return }
            let previous = preferences
            preferences.launchAtLogin = enabled
            preferences.hasAttemptedLoginItemSetup = !enabled
            if !save() { preferences = previous }
            return
        }
        // A failed write must never leave a registration that looks unattempted on relaunch.
        guard markLoginItemSetupAttempted() else { failedLoginItemChoice = enabled; return }
        isUpdatingLoginItem = true
        defer { isUpdatingLoginItem = false }
        do {
            try await loginItemService.setEnabled(enabled)
            failedLoginItemChoice = nil
        } catch { failedLoginItemChoice = enabled }
        loginItemState = loginItemService.state
        preferences.launchAtLogin = loginItemState == .enabled || loginItemState == .requiresApproval
        if preferences.launchAtLogin != committedPreferences.launchAtLogin { save() }
    }

    @discardableResult
    func setFileDrawer(_ value: FileDrawerPreferences) -> Bool {
        guard value.hasValidWidthLimits, value.width.isFinite, value.hasValidHeightLimits, FileDrawerPreferences.supportedHeights.contains(value.height),
              (0...1).contains(value.transparency) else { return false }
        var updated = value
        updated.width = value.effectiveWidth(availableWidth: value.maximumWidth)
        updated.height = min(max(value.height, value.minimumHeight), value.maximumHeight)
        guard updated != preferences.fileDrawer else { return true }
        let previous = preferences.fileDrawer
        preferences.fileDrawer = updated
        guard save() else {
            preferences.fileDrawer = previous
            return false
        }
        return true
    }

    func restoreDrawerAccess(to target: URL) -> FileDrawerGrant? {
        FileDrawerGrant.restored(to: target, preferences: committedPreferences, access: rememberedFileAccess)
    }

    func fileDrawerDefaultLocationPanel() -> NSOpenPanel {
        let panel = NSOpenPanel()
        let chinese = preferences.language.resolved() == .chinese
        panel.title = chinese ? "默认抽屉激活位置" : "Default Drawer Location"
        panel.prompt = chinese ? "选择" : "Choose"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = false
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = false
        panel.directoryURL = committedPreferences.fileDrawer.defaultDirectoryPath.map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? DefaultFolders.resolvedUserHomeDirectory(fileManager: .default)
        return panel
    }

    @discardableResult
    func setFileDrawerDefaultLocation(_ url: URL) -> Bool {
        guard committedPreferences.fileDrawer.enabled else { return false }
        let started = url.startAccessingSecurityScopedResource()
        defer { if started { url.stopAccessingSecurityScopedResource() } }
        do {
            let directory = try FileDrawerDirectory(root: url)
            var drawer = committedPreferences.fileDrawer
            drawer.defaultDirectoryPath = directory.url.path
            return setFileDrawer(drawer)
        } catch {
            lastError = text(.directoryAccessChangeFailed)
            return false
        }
    }

    func setShowMenuBar(_ visible: Bool) {
        guard preferences.showMenuBar != visible else { return }
        let previous = preferences
        preferences.showMenuBar = visible
        if !save() { preferences = previous }
    }

    func setAppearance(_ appearance: AppAppearance) {
        guard preferences.appearance != appearance else { return }
        let previous = preferences.appearance
        preferences.appearance = appearance
        if !save() { preferences.appearance = previous }
    }

    func setCustomAccentColor(_ rgb: UInt32) -> Bool {
        if preferences.accentColor == .custom && preferences.customAccentRGB == rgb { return true }
        let previous = preferences
        guard preferences.selectCustomAccentColor(rgb) else { return false }
        if save() { return true }
        preferences = previous
        return false
    }

    private func applyAppearance() {
        // AppKit propagates this to both SwiftUI hosts and native panels/sheets.
        // nil restores live system following instead of freezing today's scheme.
        NSApplication.shared.appearance = switch preferences.appearance {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    func setAutomaticallyChecksForUpdates(_ enabled: Bool) {
        guard preferences.automaticallyChecksForUpdates != enabled else { return }
        let previous = preferences
        preferences.automaticallyChecksForUpdates = enabled
        if !save() { preferences = previous }
    }

    @discardableResult
    func recordUpdateCheckAttempt(_ date: Date) -> Bool {
        preferences.lastUpdateCheckAttempt = date
        guard save() else {
            preferences.lastUpdateCheckAttempt = committedPreferences.lastUpdateCheckAttempt
            return false
        }
        return true
    }

    func openLoginSettings() { LoginItemService.openSettings() }

    @discardableResult
    func save(recoveringInvalidFile: Bool = false, allowingTemplateMutation: Bool = false,
              acceptingUnavailableShortcut: Bool = false) -> Bool {
        if isMutatingTemplates && !allowingTemplateMutation {
            preferences = committedPreferences
            lastError = workflowText(.settingsBusy)
            return false
        }
        if !allowingTemplateMutation && (isMutatingTemplates || templateRecoveryError != nil) &&
            (preferences.templates != committedPreferences.templates ||
             preferences.projectTemplates != committedPreferences.projectTemplates ||
             preferences.pinnedTemplateIDs != committedPreferences.pinnedTemplateIDs) {
            lastError = workflowText(.recoveryNeeded); return false
        }
        var reservationChanged = false
        do {
            preferences.normalizeCreationMenuPlacements()
            preferences.pinnedTemplateIDs = TemplateCatalog.validPins(preferences.pinnedTemplateIDs, in: preferences.templates)
            preferences.defaultTemplateIDs = TemplateCatalog.validDefaults(preferences.defaultTemplateIDs, in: preferences.templates)
            let write = {
                try self.store.save(self.preferences, recoveringInvalidFile: recoveringInvalidFile,
                                    ifUnchangedFrom: recoveringInvalidFile ? nil : self.committedPreferences)
            }
            if acceptingUnavailableShortcut { try write() }
            else {
                reservationChanged = reserveSearchKeys(preferences.globalShortcut)
                try globalShortcuts.commit(preferences.globalShortcut) {
                    if !self.committedPreferences.fileDrawer.enabled && self.preferences.fileDrawer.enabled {
                        // The menu feature remains available even if another app owns its
                        // suggested key. Reload the saved binding and surface its actual status.
                        try write()
                    } else {
                        try self.drawerShortcuts.commit(self.preferences.fileDrawer.effectiveShortcut, persist: write)
                    }
                }
            }
            DistributedNotificationCenter.default().post(
                name: Notification.Name(FileMintAppGroup.preferencesDidChangeNotification), object: nil
            )
            commitFeatureState(recheckDrawer: reservationChanged)
            lastError = nil
            return true
        } catch {
            if reserveSearchKeys(committedPreferences.globalShortcut) || reservationChanged {
                drawerShortcuts.reloadSavedConfiguration(committedPreferences.fileDrawer.effectiveShortcut, retry: true)
            }
            if error as? FileMintPreferencesStoreError == .stalePreferences {
                // Let callers finish rolling back their controls before adopting
                // a newer snapshot written by another preferences entry point.
                Task {
                    guard !isMutatingTemplates else { return }
                    let loaded = store.loadWithStatus()
                    guard !loaded.requiresRecovery else { return }
                    preferences = loaded.preferences; commitFeatureState()
                }
            }
            lastError = (error as? GlobalShortcutFailure)?.message(preferences.language) ?? error.localizedDescription
            return false
        }
    }

    func startGlobalShortcut(searchController: QuickSearchPanelController = .shared, favorites: FavoriteLocationsModel? = nil) {
        globalShortcuts.onTrigger = { [weak self] in
            guard let self else { return }
            searchController.toggle(settings: self, favorites: favorites ?? .shared)
        }
        drawerShortcuts.onTrigger = { FileDrawerController.shared.toggleFromShortcut() }
        globalShortcuts.start(committedPreferences.globalShortcut)
        drawerShortcuts.start(committedPreferences.fileDrawer.effectiveShortcut)
    }

    func beginShortcutRecording() {
        // Let the recorder receive a key currently owned by either FileMint action.
        globalShortcuts.beginRecording()
        drawerShortcuts.beginRecording()
    }

    func endShortcutRecording() {
        globalShortcuts.endRecording()
        drawerShortcuts.endRecording()
    }

    func stopGlobalShortcuts() {
        globalShortcuts.shutdown()
        drawerShortcuts.shutdown()
    }

    func setDrawerShortcutEnabled(_ enabled: Bool) {
        endShortcutRecording()
        var next = preferences.fileDrawer
        next.shortcut.isEnabled = enabled
        if enabled, next.shortcut.combination == nil { next.shortcut.combination = .suggestedDrawer }
        setFileDrawer(next)
    }

    func setDrawerShortcutCombination(_ combination: GlobalShortcut?) {
        endShortcutRecording()
        var next = preferences.fileDrawer
        next.shortcut.combination = combination
        setFileDrawer(next)
    }

    func setGlobalShortcutEnabled(_ enabled: Bool) {
        endShortcutRecording()
        let previous = preferences
        preferences.globalShortcut.isEnabled = enabled
        if enabled, preferences.globalShortcut.combination == nil {
            preferences.globalShortcut.combination = .suggested
        }
        if !save() { preferences = previous }
    }

    func setGlobalShortcutCombination(_ combination: GlobalShortcut?) {
        endShortcutRecording()
        let previous = preferences
        preferences.globalShortcut.combination = combination
        if !save() { preferences = previous }
    }

    func preferenceBinding<Value>(_ keyPath: WritableKeyPath<FileMintPreferences, Value>) -> Binding<Value> {
        Binding(get: { self.preferences[keyPath: keyPath] }, set: { value in
            let previous = self.preferences
            self.preferences[keyPath: keyPath] = value
            if !self.save() { self.preferences = previous }
        })
    }

    func templatePlacementBinding(for id: String) -> Binding<CreationMenuPlacement> {
        Binding(get: { self.preferences.templateMenuPlacement(for: id) }, set: { value in
            guard self.templateMutationAllowed, self.preferences.templates.contains(where: { $0.id == id }) else { return }
            let previous = self.preferences
            self.preferences.templateMenuPlacements[id] = value
            if !self.save() { self.preferences = previous }
        })
    }

    func menuIconBinding(for slot: MenuIconSlot) -> Binding<MenuIconCustomization?> {
        Binding(
            get: { self.preferences.menuIcons[slot.rawValue] },
            set: { value in
                let previous = self.preferences
                self.preferences.menuIcons[slot.rawValue] = value
                if !self.save() { self.preferences = previous }
            }
        )
    }

    func resetTemplates() {
        let previous = preferences
        guard templateMutationAllowed else { return }
        preferences.templates = TemplateCatalog.restoringBuiltIns(in: preferences.templates, revealAfterCreation: preferences.revealAfterCreation)
        preferences.removedBuiltInTemplateIDs = []
        let builtIns = Set(TemplateCatalog.builtInTemplates.map(\.id))
        preferences.pinnedTemplateIDs.removeAll { builtIns.contains($0) }
        for template in TemplateCatalog.builtInTemplates { preferences.templateMenuPlacements[template.id] = .submenu }
        isMutatingTemplates = true
        guard save(allowingTemplateMutation: true) else { preferences = previous; isMutatingTemplates = false; return }
        let removed = previous.templates.compactMap(\.document).filter { document in
            document.builtInResource == nil && !preferences.templates.contains { $0.document?.id == document.id }
        }
        let assets = documentTemplates
        pendingCreationWork += 1
        Task {
            defer { isMutatingTemplates = false; pendingCreationWork -= 1 }
            for document in Dictionary(removed.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }).values {
                do { try await Task.detached(priority: .utility) { try assets.remove(document) }.value }
                catch { lastError = text(.documentUnavailable) }
            }
        }
    }

    func toggleTemplatePin(_ id: String) {
        guard templateMutationAllowed else { return }
        let previous = preferences
        preferences.togglePin(for: id)
        if !save() { preferences = previous }
    }

    func moveTemplate(_ source: String, to target: String) {
        guard templateMutationAllowed else { return }
        let previous = preferences
        guard preferences.moveLibraryTemplate(source, to: target) else { return }
        if !save() { preferences = previous }
    }

    func updateProjectTemplate(_ value: ProjectFolderTemplate, deleting: Bool = false) throws {
        guard templateMutationAllowed else { throw TemplateTransactionError.recoveryRequired }
        let previous = preferences
        if deleting { preferences.projectTemplates.removeAll { $0.id == value.id } }
        else { try preferences.saveProjectTemplate(value) }
        guard save() else { preferences = previous; throw CocoaError(.fileWriteUnknown) }
    }

    func performProjectWork<T: Sendable>(_ operation: @escaping @Sendable () throws -> T) async throws -> T {
        try Task.checkCancellation()
        guard templateMutationAllowed else { throw TemplateTransactionError.recoveryRequired }
        isMutatingTemplates = true
        pendingCreationWork += 1
        defer { isMutatingTemplates = false; pendingCreationWork -= 1 }
        let worker = Task.detached(priority: .userInitiated, operation: operation)
        return try await withTaskCancellationHandler {
            try await worker.value
        } onCancel: { worker.cancel() }
    }

    func saveType(name: String, suffix: String, content: String, id: String?, suggestedFileName: String? = nil,
                  filenameRule: FilenameRule? = nil, customMenuIcon: MenuIconCustomization?, copy: FileTemplate? = nil, sourceID: String? = nil,
                  action: TemplateCreationAction? = nil, application: CreationApplication? = nil,
                  menuPlacement: CreationMenuPlacement? = nil, group: String? = nil) async throws {
        guard templateMutationAllowed else { throw TemplateTransactionError.recoveryRequired }
        isMutatingTemplates = true; pendingCreationWork += 1
        defer { isMutatingTemplates = false; pendingCreationWork -= 1 }
        let original = id.flatMap { id in preferences.templates.first { $0.id == id } }
        let document = copy?.document ?? original?.document
        if let document {
            guard suffix.lowercased() == document.kind.rawValue else { throw DocumentTemplateError.unsupported }
            let assets = documentTemplates
            _ = try await Task.detached { try assets.data(for: document) }.value
        }
        let previous = preferences
        var type = try TemplateCatalog.customTemplate(name: name, fileExtension: suffix, content: document == nil ? content : "",
            id: copy?.id ?? id, in: preferences.templates, suggestedFileName: suggestedFileName,
            replacingFileExtension: copy?.fileExtension, filenameRule: filenameRule)
        type.document = document; type.customMenuIcon = customMenuIcon
        let trimmed = group?.trimmingCharacters(in: .whitespacesAndNewlines)
        type.group = trimmed == "" ? "Custom" : (trimmed ?? copy?.group ?? original?.group ?? "Custom")
        type.afterCreation = action ?? copy?.afterCreation ?? original?.afterCreation ?? .basic(reveal: preferences.revealAfterCreation)
        try type.afterCreation?.validate()
        if let application, type.afterCreation?.kind == .openWithApplication, type.afterCreation?.localApplicationID == application.id {
            if let existing = preferences.creationApplications.first(where: { $0.hint.bundleIdentifier == application.hint.bundleIdentifier && $0.url == application.url }) {
                type.afterCreation = .init(.openWithApplication, application: existing.hint, localApplicationID: existing.id)
                if let index = preferences.creationApplications.firstIndex(where: { $0.id == existing.id }) {
                    preferences.creationApplications[index].url = application.url
                    preferences.creationApplications[index].bookmark = application.bookmark
                }
            } else { preferences.creationApplications.append(application) }
        }
        if copy != nil { preferences = TemplateCatalog.preferencesInsertingCopy(type, after: sourceID, in: preferences) }
        else if let index = preferences.templates.firstIndex(where: { $0.id == type.id }) { preferences.templates[index] = type }
        else { preferences.templates.append(type) }
        preferences.templateMenuPlacements[type.id] = menuPlacement ?? preferences.templateMenuPlacement(for: type.id)
        guard save(allowingTemplateMutation: true) else { preferences = previous; throw CocoaError(.fileWriteUnknown) }
    }

    func removeType(_ id: String) {
        guard templateMutationAllowed, preferences.templates.contains(where: { $0.id == id }) else { return }
        let previous = preferences
        let document = preferences.templates.first { $0.id == id }?.document
        preferences.templates.removeAll { $0.id == id }
        if TemplateCatalog.builtInTemplates.contains(where: { $0.id == id }) {
            preferences.removedBuiltInTemplateIDs = Array(Set(preferences.removedBuiltInTemplateIDs + [id])).sorted()
        }
        isMutatingTemplates = true
        guard save(allowingTemplateMutation: true) else { preferences = previous; isMutatingTemplates = false; return }
        pendingCreationWork += 1
        let assets = documentTemplates
        let removeAsset = document.flatMap { doc in preferences.templates.contains { $0.document?.id == doc.id } ? nil : doc }
        Task {
            defer { isMutatingTemplates = false; pendingCreationWork -= 1 }
            if let removeAsset {
                do { try await Task.detached(priority: .utility) { try assets.remove(removeAsset) }.value }
                catch { lastError = text(.documentUnavailable) }
            }
        }
    }

    func setDefaultTemplate(_ template: FileTemplate) {
        guard templateMutationAllowed, template.isEnabled else { return }
        let previous = preferences
        preferences.defaultTemplateIDs[template.fileExtension.lowercased()] = template.id
        if !save() { preferences = previous }
    }

    func isDefaultTemplate(_ template: FileTemplate) -> Bool {
        TemplateCatalog.defaultTemplate(forExtension: template.fileExtension, in: preferences.templates,
            defaults: preferences.defaultTemplateIDs)?.id == template.id
    }

    func importDocumentTemplate() {
        guard !isImportingDocument, templateMutationAllowed else { return }
        let picker = NSOpenPanel()
        picker.canChooseDirectories = false
        picker.allowsMultipleSelection = false
        picker.allowedContentTypes = [UTType(filenameExtension: "docx"), UTType(filenameExtension: "xlsx")].compactMap { $0 }
        picker.title = text(.importDocumentTemplate)
        picker.resolvesAliases = false
        guard picker.runModal() == .OK, let source = picker.url else { return }
        Task { await importDocumentTemplate(from: source) }
    }

    func importDocumentTemplate(from source: URL) async {
        guard !isImportingDocument, templateMutationAllowed else { return }
        isImportingDocument = true
        isMutatingTemplates = true
        pendingCreationWork += 1
        let access = source.startAccessingSecurityScopedResource()
        defer {
            if access { source.stopAccessingSecurityScopedResource() }
            isImportingDocument = false
            isMutatingTemplates = false
            pendingCreationWork -= 1
        }
        let assets = documentTemplates
        do {
            let reference = try await Task.detached(priority: .userInitiated) { try assets.importDocument(at: source) }.value
            let rank: Int
            do { rank = try TemplateCatalog.nextRank(in: preferences.templates) }
            catch {
                _ = await Task.detached(priority: .utility) { try? assets.remove(reference) }.value
                throw error
            }
            let previous = preferences
            var template = FileTemplate(id: "document-\(UUID().uuidString)", displayName: source.deletingPathExtension().lastPathComponent,
                suggestedFileName: source.lastPathComponent, group: "Custom", content: "",
                rank: rank, fileExtension: reference.kind.rawValue)
            template.document = reference
            template.afterCreation = .basic(reveal: preferences.revealAfterCreation)
            preferences.templates.append(template)
            if !save(allowingTemplateMutation: true) {
                preferences = previous
                _ = await Task.detached(priority: .utility) { try? assets.remove(reference) }.value
            }
        } catch {
            lastError = text((error as? DocumentTemplateError)?.textKey ?? .documentImportFailed)
        }
    }

    func setShowsFinderMenusOnExternalDisks(_ enabled: Bool) {
        guard preferences.showsFinderMenusOnExternalDisks != enabled else { return }
        let previous = preferences
        preferences.showsFinderMenusOnExternalDisks = enabled
        if !save() { preferences = previous }
    }

    func addMonitoredFolder() {
        let picker = NSOpenPanel()
        picker.title = text(.menuFolders)
        picker.prompt = text(.addFolder)
        picker.message = text(.folderHint)
        picker.canChooseFiles = false
        picker.canChooseDirectories = true
        picker.allowsMultipleSelection = true
        guard picker.runModal() == .OK else { return }
        defer { picker.urls.forEach { $0.stopAccessingSecurityScopedResource() } }
        rememberMonitoredFolders(picker.urls)
    }

    @discardableResult
    func rememberMonitoredFolders(_ urls: [URL]) -> Bool {
        let previous = preferences
        var paths = Set(preferences.monitoredFolderURLs.map(\.path))
        let locations = urls.filter(\.isFileURL).map { URL(fileURLWithPath: $0.path, isDirectory: true) }
        preferences.monitoredFolderURLs += locations.filter { paths.insert($0.path).inserted }
        guard save() else { preferences = previous; return false }
        return true
    }

    func removeFolder(_ url: URL) {
        let previous = preferences
        preferences.monitoredFolderURLs.removeAll { $0 == url }
        guard save() else { preferences = previous; return }
    }

    func hasSavedDirectoryWriteAccess(at directory: URL = FolderAccess.diskRoot) async -> Bool {
        let preferences = committedPreferences
        let remembered = rememberedFileAccess
        return await Task.detached(priority: .utility) {
            guard let scope = FolderAccess.startSavedDirectoryWriteAccess(to: directory, in: preferences,
                                                                         remembered: remembered) else { return false }
            scope.stopAccessingSecurityScopedResource()
            return true
        }.value
    }

    func chooseDiskRootAccess() throws {
        let picker = FolderAccess.DiskRootPicker(language: preferences.language)
        let response = withExtendedLifetime(picker) { picker.panel.runModal() }
        guard response == .OK, let chosen = picker.panel.url else { return }
        try authorizeDiskRoot(chosen)
    }

    func authorizeDiskRoot(_ chosen: URL) throws {
        guard OpenWithPolicy.isLocalFileURL(chosen) else { throw FileInfoError.invalidSelection }
        try rememberedFileAccess.rememberWriteDirectory(chosen, expected: FolderAccess.diskRoot)
    }

    func chooseDirectoryWriteAccess() { _ = authorizeDirectory() }

    private func authorizeDirectory() -> URL? {
        let picker = FolderAccess.directoryWritePanel(language: preferences.language)
        guard picker.runModal() == .OK, let chosen = picker.url else { return nil }
        defer { chosen.stopAccessingSecurityScopedResource() }
        do {
            try rememberedFileAccess.rememberWriteDirectory(chosen)
            lastError = nil
            return URL(fileURLWithPath: chosen.resolvingSymlinksInPath().path, isDirectory: true)
        } catch { lastError = text(.directoryAccessChangeFailed); return nil }
    }

    func chooseGuideFolder() {
        if let chosen = authorizeDirectory() { guideFolder = chosen }
    }

    struct GuideFolder {
        let url: URL
        let status: CreationFolderStatus
        let inScope: Bool
    }

    func checkGuideFolder(selected: URL? = nil) async throws -> GuideFolder? {
        let preferences = committedPreferences
        let remembered = rememberedFileAccess
        return try await Task.detached(priority: .utility) { () throws -> GuideFolder? in
            let folder: URL
            if let selected {
                // A damaged grant store must not redirect a user's explicit choice.
                folder = selected
            } else {
                let paths = Set(try remembered.directoryWritePaths()).union(preferences.monitoredFolderBookmarks.keys)
                guard paths.count == 1, let path = paths.first, path.hasPrefix("/") else { return nil }
                folder = URL(fileURLWithPath: path, isDirectory: true)
            }
            let scope = FolderAccess.startSavedDirectoryWriteAccess(to: folder, in: preferences, remembered: remembered)
            defer { scope?.stopAccessingSecurityScopedResource() }
            let status = FolderAccess.creationStatus(for: folder, restored: scope != nil,
                                                       preferences: preferences, remembered: remembered)
            return GuideFolder(url: folder, status: status,
                inScope: FolderScope.containsResolvedDirectory(folder, in: preferences.monitoredFolderURLs))
        }.value
    }

    private func recordFirstFile(_ result: FileCreationResult) {
        guard firstFileName == nil, !committedPreferences.firstFileGuideCollapsed else { return }
        firstFileName = result.createdURL.lastPathComponent
    }

    @discardableResult
    func forgetDirectoryWriteAccess(path: String, legacy: Bool) -> Bool {
        if legacy {
            let previous = preferences
            preferences.monitoredFolderBookmarks.removeValue(forKey: path)
            guard save() else { preferences = previous; return false }
            return true
        }
        do {
            try rememberedFileAccess.forgetDirectoryWrite(at: path)
            lastError = nil
            return true
        } catch { lastError = text(.directoryAccessChangeFailed); return false }
    }

    enum CreationPresentation { case presented, busy, failed(FileMintTextKey) }

    @discardableResult
    func newFile(templateID: String? = nil, in folder: URL? = nil) -> CreationPresentation {
        if CustomFileSavePanelController.shared.focusExistingPanel() { return .presented }
        guard !isPreparingCreation, externalInvocations.pendingRequestCount == 0, launcherWork.isEmpty else { return .busy }
        guard validateCreationTemplate(templateID) else { return .failed(.createFileErrorTitle) }
        CustomFileSavePanelController.shared.present(in: folder ?? initialCreationDirectory, preferences: committedPreferences,
            templateID: templateID, documentTemplates: documentTemplates)
        return .presented
    }

    var initialCreationDirectory: URL {
        committedPreferences.monitoredFolderURLs.first ?? DefaultFolders.resolvedUserHomeDirectory(fileManager: .default)
    }

    private func validateCreationTemplate(_ id: String?) -> Bool {
        guard let id else { return true }
        guard !committedPreferences.templates.contains(where: { $0.id == id && $0.isEnabled }) else { return true }
        let message = QuickSearchText.unavailable.text(preferences.language)
        lastError = message
        let alert = NSAlert()
        alert.messageText = QuickSearchText.title.text(preferences.language)
        alert.informativeText = message
        NSApp.activate(ignoringOtherApps: true); alert.runModal()
        return false
    }

    func importSettings() {
        guard !isImportingSettings, !isMutatingTemplates else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        isImportingSettings = true
        Task { await importSettings(from: url) }
    }

    private func importSettings(from url: URL) async {
        guard !isMutatingTemplates else { isImportingSettings = false; return }
        isMutatingTemplates = true; pendingCreationWork += 1
        defer { isImportingSettings = false; isMutatingTemplates = false; pendingCreationWork -= 1 }
        let granted = url.startAccessingSecurityScopedResource()
        defer { if granted { url.stopAccessingSecurityScopedResource() } }
        do {
            let attemptedHere = preferences.hasAttemptedLoginItemSetup
            let imported = try await Task.detached(priority: .userInitiated) {
                try FileMintPreferencesStore.decodeFile(at: url)
            }.value
            let previous = preferences
            preferences = imported
            preferences.hasAttemptedLoginItemSetup = attemptedHere
            let launchAtLogin = preferences.launchAtLogin
            guard save(recoveringInvalidFile: true, allowingTemplateMutation: true,
                       acceptingUnavailableShortcut: true) else { preferences = previous; return }
            Task {
                await recoverTemplateTransactions()
                await setLaunchAtLogin(launchAtLogin)
            }
        } catch { lastError = error.localizedDescription }
    }

    private var pendingCreationWork = 0
    private var launcherWork: Set<UUID> = []
    func beginLauncherWork() -> UUID { let id = UUID(); launcherWork.insert(id); return id }
    func endLauncherWork(_ id: UUID) { launcherWork.remove(id) }
    var pendingCreationCount: Int {
        pendingCreationWork + postCreationExecutor.activeCount + (hasTemplateModalWork ? 1 : 0)
            + externalInvocations.pendingRequestCount + ExternalDraftDirectoryAccess.pendingOperationCount
            + launcherWork.count
    }
    var hasIndependentCreationWork: Bool {
        isPreparingCreation || pendingCreationWork > 0 || postCreationExecutor.activeCount > 0
            || hasTemplateModalWork || ExternalDraftDirectoryAccess.pendingOperationCount > 0
            || !launcherWork.isEmpty
    }
    private var isPreparingCreation = false

    func newFileFromClipboard() {
        presentClipboardText(in: nil)
    }

    @discardableResult
    func presentClipboardText(in directory: URL?, pasteboard: NSPasteboard = .general, fromFinder: Bool = false,
                              finderVolumes: [FinderExternalVolume] = [], showErrorAlert: Bool = true) -> CreationPresentation {
        if CustomFileSavePanelController.shared.focusExistingPanel() { return .presented }
        guard !isPreparingCreation, externalInvocations.pendingRequestCount == 0, launcherWork.isEmpty else { return .busy }
        isPreparingCreation = true
        pendingCreationWork += 1
        defer { isPreparingCreation = false; pendingCreationWork -= 1 }
        do {
            let content = try ClipboardTextReader.capture(from: pasteboard)
            let destination = directory ?? initialCreationDirectory
            CustomFileSavePanelController.shared.present(in: destination, preferences: preferences,
                initialText: content, documentTemplates: documentTemplates, fromFinder: fromFinder, finderVolumes: finderVolumes)
            return .presented
        } catch {
            let key: FileMintTextKey
            switch error {
            case ClipboardTextError.tooLarge: key = .clipboardTextTooLarge
            case ClipboardTextError.unsupported: key = .clipboardTextUnsupported
            default: key = .noClipboardText
            }
            if showErrorAlert { showClipboardError(key, title: .newFileFromClipboard) }
            return .failed(key)
        }
    }

    func pasteImageFile() {
        guard !isPreparingCreation, !CustomFileSavePanelController.shared.focusExistingPanel(),
              externalInvocations.pendingRequestCount == 0, launcherWork.isEmpty else { return }
        let directory = initialCreationDirectory
        Task { await presentClipboardImage(in: directory) }
    }

    func captureClipboardImage(from pasteboard: NSPasteboard) async throws -> ClipboardImage {
        guard let items = pasteboard.pasteboardItems, items.count == 1,
              !items[0].types.contains(.fileURL),
              let data = items[0].data(forType: .png) ?? items[0].data(forType: .tiff) else {
            throw ClipboardImageError.unsupported
        }
        return try await Task.detached(priority: .userInitiated) {
            try ClipboardImageEncoder.encode(data)
        }.value
    }

    @discardableResult
    func presentClipboardImage(in directory: URL, pasteboard: NSPasteboard = .general, fromFinder: Bool = false,
                               finderVolumes: [FinderExternalVolume] = [], showErrorAlert: Bool = true,
                               shouldPresent: () -> Bool = { true }) async -> CreationPresentation {
        if CustomFileSavePanelController.shared.focusExistingPanel() { return .presented }
        guard !isPreparingCreation, externalInvocations.pendingRequestCount == 0, launcherWork.isEmpty else { return .busy }
        isPreparingCreation = true
        pendingCreationWork += 1
        defer { isPreparingCreation = false; pendingCreationWork -= 1 }
        do {
            let image = try await captureClipboardImage(from: pasteboard)
            // A different creation action may have opened a draft while decoding.
            guard shouldPresent() else { return .busy }
            if CustomFileSavePanelController.shared.focusExistingPanel() { return .presented }
            CustomFileSavePanelController.shared.present(in: directory, preferences: preferences,
                clipboardImage: image, fromFinder: fromFinder, finderVolumes: finderVolumes)
            return .presented
        } catch {
            let key: FileMintTextKey
            switch error {
            case ClipboardImageError.tooLarge: key = .clipboardImageTooLarge
            case ClipboardImageError.unsupported: key = .clipboardImageUnsupported
            default: key = .clipboardImageFailed
            }
            if showErrorAlert { showClipboardError(key, title: .pasteImageFile) }
            return .failed(key)
        }
    }

    private func showClipboardError(_ key: FileMintTextKey, title: FileMintTextKey) {
        let alert = NSAlert()
        alert.messageText = text(title)
        alert.informativeText = text(key)
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    func handle(url: URL) {
        if url.scheme == "filemint", url.host == "draft" || url.host == "search" {
            externalInvocations.receive(url)
            return
        }
        if FileOperationTicketStore.handlesRoute(url) {
            FileOperationCoordinator.shared.enqueue(url)
            return
        }
        if let directory = CreationRoute.directory(from: url) {
            guard externalInvocations.pendingRequestCount == 0, launcherWork.isEmpty else { return }
            if CustomFileSavePanelController.shared.focusExistingPanel() { return }
            guard FolderScope.directoryAccess(directory, in: committedPreferences.monitoredFolderURLs) != .outsideScope else {
                let rejection = FolderScope.rejection(of: directory, in: committedPreferences.monitoredFolderURLs)
                showCreationFailure((CreationRecovery.issue(for: rejection) ?? .outsideScope).message(preferences.language))
                return
            }
            CustomFileSavePanelController.shared.present(in: directory, preferences: preferences,
                templateID: CreationRoute.templateID(from: url), documentTemplates: documentTemplates, fromFinder: true)
            return
        }
        pendingCreationWork += 1
        Task {
            defer { pendingCreationWork -= 1 }
            do {
                let snapshot = committedPreferences
                let originalGate = openingGate
                let tickets = quickCreationTickets
                let ticket = try await Task.detached(priority: .userInitiated) {
                    try tickets.consume(url, preferences: snapshot)
                }.value
                guard let ticket, let intent = ticket.resolvedIntent else { return }
                // Consume the private ticket before rejecting concurrent work;
                // it must not replay after a launcher reservation ends.
                guard externalInvocations.pendingRequestCount == 0, launcherWork.isEmpty,
                      CustomFileSavePanelController.shared.externalWindow == nil else { return }
                let originalFollowUp = CreationFollowUp(template: snapshot.templates.first { $0.id == ticket.templateID }, preferences: snapshot, gate: originalGate)
                let finderVolumes = ticket.finderVolumes ?? []
                let configuredAccess = startCreationAccess(to: ticket.directory, fromFinder: true, finderVolumes: finderVolumes)
                defer { configuredAccess.forEach { $0.stopAccessingSecurityScopedResource() } }
                let scoped = committedPreferences.validatingFinderVolumes(finderVolumes)
                let access = FolderScope.directoryAccess(ticket.directory, in: scoped.finderFolderURLs)
                guard access != .outsideScope else {
                    let rejection = FolderScope.rejection(of: ticket.directory, in: scoped.finderFolderURLs)
                    showCreationFailure((CreationRecovery.issue(for: rejection) ?? .outsideScope).message(preferences.language))
                    return
                }
                if access == .requiresAuthorization, intent == .template {
                    let issue = await permissionFailure(at: ticket.directory, restored: !configuredAccess.isEmpty)
                    guard preferences.templates.contains(where: { $0.id == ticket.templateID && $0.isEnabled }) else { return }
                    // Open the draft first; its Create action requests access
                    // only if writing to the selected destination needs it.
                    CustomFileSavePanelController.shared.present(in: ticket.directory, preferences: preferences,
                        templateID: ticket.templateID, initialFollowUp: originalFollowUp, capturedAt: ticket.issuedAt,
                        documentTemplates: documentTemplates,
                        fromFinder: true, finderVolumes: finderVolumes,
                        recovery: issue)
                    return
                }
                switch intent {
                case .clipboardImage: await presentClipboardImage(in: ticket.directory, fromFinder: true, finderVolumes: finderVolumes)
                case .clipboardText: presentClipboardText(in: ticket.directory, fromFinder: true, finderVolumes: finderVolumes)
                case .template: await quickCreate(ticket, followUp: originalFollowUp, restored: !configuredAccess.isEmpty)
                case .draft:
                    CustomFileSavePanelController.shared.present(in: ticket.directory, preferences: preferences,
                        documentTemplates: documentTemplates, fromFinder: true, finderVolumes: finderVolumes)
                }
            } catch let error as FileMintError {
                showCreationFailure((CreationRecovery.issue(for: error) ?? .write).message(preferences.language))
            } catch { lastError = error.localizedDescription }
        }
    }

    var rememberedFileAccess: RememberedFileAccess { RememberedFileAccess(preferencesFile: store.location) }

    private func startCreationAccess(to directory: URL, fromFinder: Bool = false, external: Bool = false,
                                     finderVolumes: [FinderExternalVolume] = []) -> [URL] {
        let requiresFinderScope = fromFinder || external
        let scoped = committedPreferences.validatingFinderVolumes(finderVolumes)
        return FolderAccess.startSavedAccess(to: directory, in: scoped, requiresFinderScope: requiresFinderScope)
            + rememberedFileAccess.start(for: directory, folder: true, mode: .write,
                roots: requiresFinderScope ? scoped.finderFolderURLs : nil, allowExactOutsideScope: external)
    }

    private func permissionFailure(at directory: URL, restored: Bool) async -> CreationRecovery {
        let preferences = committedPreferences
        let remembered = rememberedFileAccess
        return await Task.detached(priority: .userInitiated) {
            let status = FolderAccess.creationStatus(for: directory, restored: restored,
                preferences: preferences, remembered: remembered)
            return status.problem ?? CreationRecovery.permissionFailure(access: status.saved)
        }.value
    }

    private func quickCreate(_ ticket: QuickCreationTicket, followUp: CreationFollowUp, restored: Bool) async {
        let finderVolumes = ticket.finderVolumes ?? []
        let scope = committedPreferences.validatingFinderVolumes(finderVolumes).finderFolderURLs
        guard let template = TemplateCatalog.template(withID: ticket.templateID, in: preferences.templates),
              template.isEnabled,
              FolderScope.containsResolvedDirectory(ticket.directory, in: scope) else { return }
        let request = FileCreationRequest(destinationDirectory: ticket.directory, template: template,
                                           collisionStrategy: preferences.collisionStrategy == .replace ? .increment : preferences.collisionStrategy, capturedAt: ticket.issuedAt,
                                           finderRoots: scope, finderVolumes: finderVolumes)
        let accessed = ticket.directory.startAccessingSecurityScopedResource()
        defer { if accessed { ticket.directory.stopAccessingSecurityScopedResource() } }
        let assets = documentTemplates
        let result = await Task.detached(priority: .userInitiated) {
            Result { try FileCreationService(documentTemplates: assets).createFile(request) }
        }.value
        switch result {
        case .success(let created):
            recordFirstFile(created)
            await postCreationExecutor.complete(created, followUp: followUp, language: preferences.language)
        case .failure(let error):
            let issue: CreationRecovery? = FolderAccess.isPermissionError(error)
                ? await permissionFailure(at: ticket.directory, restored: restored) : nil
            if issue != nil || error is FilenameRuleError {
                guard committedPreferences.templates.contains(where: { $0.id == template.id && $0.isEnabled }) else {
                    showCreationFailure(QuickSearchText.unavailable.text(preferences.language))
                    return
                }
                // Collect missing input and keep permission retries explicit in the same panel.
                CustomFileSavePanelController.shared.present(in: ticket.directory, preferences: preferences, templateID: ticket.templateID,
                    initialFollowUp: followUp, capturedAt: request.capturedAt, templateSnapshot: template,
                    documentTemplates: documentTemplates, fromFinder: true, finderVolumes: finderVolumes,
                    recovery: issue)
            } else {
                showCreationFailure((error as? DocumentTemplateError).map { text($0.textKey) }
                    ?? (error as? TemplateRenderError)?.message(preferences.language)
                    ?? CreationRecovery.issue(for: error)?.message(preferences.language) ?? error.localizedDescription)
            }
        }
    }

    private func showCreationFailure(_ message: String) {
        let alert = NSAlert()
        alert.messageText = text(.createFileErrorTitle)
        alert.informativeText = message
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    func openExtensionSettings() { FinderIntegrationStatus.showSettings() }
}

extension PreferencesModel {
    private var templateTransaction: TemplateImportTransaction {
        let location = store.location ?? FileMintStorage.directory.appendingPathComponent("preferences.json")
        return .init(journalURL: location.deletingLastPathComponent().appendingPathComponent("template-import-journal.json"),
            preferencesURL: location, assets: documentTemplates)
    }
    func recoverTemplateTransactions() async {
        guard !isMutatingTemplates else { return }
        isMutatingTemplates = true; pendingCreationWork += 1
        defer { isMutatingTemplates = false; pendingCreationWork -= 1 }
        let transaction = templateTransaction
        do {
            try await Task.detached(priority: .utility) { try transaction.recover() }.value
            let loaded = store.loadWithStatus()
            if loaded.requiresRecovery { templateRecoveryError = text(.preferencesRecoveryRequired) }
            else {
                preferences = loaded.preferences; commitFeatureState()
                templateRecoveryError = nil
            }
        } catch { templateRecoveryError = workflowText(.recoveryNeeded); lastError = templateRecoveryError }
    }
    func importTemplatePackage() {
        guard templateMutationAllowed, packageReview == nil else { return }
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [UTType(exportedAs: "io.github.daigua.filemint.templates", conformingTo: .zip)]
        picker.canChooseDirectories = false; picker.allowsMultipleSelection = false; picker.resolvesAliases = false
        picker.title = workflowText(.importPackage)
        guard picker.runModal() == .OK, let source = picker.url else { return }
        packageValidationTask = Task { await importTemplatePackage(from: source) }
    }
    func cancelTemplatePackageValidation() { packageValidationTask?.cancel() }
    func importTemplatePackage(from source: URL) async {
        guard templateMutationAllowed, packageReview == nil else { return }
        isMutatingTemplates = true; isValidatingPackage = true; pendingCreationWork += 1
        let granted = source.startAccessingSecurityScopedResource()
        defer {
            if granted { source.stopAccessingSecurityScopedResource() }
            pendingCreationWork -= 1; isMutatingTemplates = false; isValidatingPackage = false
            packageValidationTask = nil
        }
        do {
            let worker = Task.detached(priority: .userInitiated) {
                try TemplatePackageCodec.decode(TemplatePackageCodec.read(at: source))
            }
            let package = try await withTaskCancellationHandler(operation: { try await worker.value }, onCancel: { worker.cancel() })
            try Task.checkCancellation()
            let review: TemplatePackageReview
            do {
                let plan = try await makeTemplatePlan(package)
                review = TemplatePackageReview(package: package, plan: plan)
            } catch TemplatePackageError.tooLarge {
                let skipped = Dictionary(uniqueKeysWithValues: package.templates.map { ($0.id, TemplateImportChoice.skip) })
                let plan = try await makeTemplatePlan(package, choices: skipped)
                review = TemplatePackageReview(package: package, plan: plan)
                review.choices = skipped
                review.message = workflowText(.selectSubset)
            }
            try Task.checkCancellation()
            packageReview = review
        } catch is CancellationError { lastError = nil }
        catch { lastError = templateErrorText(error, fallback: .importFailed) }
    }
    private func makeTemplatePlan(_ package: ValidatedTemplatePackage, choices: [String: TemplateImportChoice] = [:],
                                  adoptDefaults: Bool = false) async throws -> TemplateImportPlan {
        let snapshot = committedPreferences, suffix = workflowText(.copySuffix)
        return try await Task.detached(priority: .userInitiated) {
            var validated = Set<UUID>()
            if snapshot.creationOpeningEnabled {
                let hints = package.templates.compactMap { $0.afterCreation.application }
                for app in snapshot.creationApplications where hints.contains(app.hint) {
                    if let url = try? OpenWithApplicationAccess.resolve(app.openWithApplication) {
                        let granted = url.startAccessingSecurityScopedResource()
                        defer { if granted { url.stopAccessingSecurityScopedResource() } }
                        if (try? OpenWithApplicationAccess.validate(app.openWithApplication, at: url)) != nil { validated.insert(app.id) }
                    }
                }
            }
            return try TemplateImportPlanner.plan(package, into: snapshot, choices: choices,
                adoptDefaults: adoptDefaults, copySuffix: suffix, validatedApplicationIDs: validated)
        }.value
    }
    func rebuildTemplateReview(_ review: TemplatePackageReview) {
        review.generation = UUID(); let generation = review.generation
        review.isPlanValid = false
        review.isPlanning = true
        Task {
            do {
                let plan = try await makeTemplatePlan(review.package, choices: review.choices, adoptDefaults: review.adoptDefaults)
                guard review.generation == generation else { return }
                review.plan = plan
                review.choices = Dictionary(uniqueKeysWithValues: plan.rows.map { ($0.id, $0.choice) })
                review.isPlanValid = true
                review.message = nil
                review.isPlanning = false
            } catch {
                guard review.generation == generation else { return }
                review.message = templateErrorText(error, fallback: .importFailed); review.isPlanning = false
            }
        }
    }
    func confirmTemplateImport(_ review: TemplatePackageReview) async {
        guard templateMutationAllowed, review.canConfirm, packageReview?.id == review.id else { return }
        let loaded = store.loadWithStatus()
        guard !loaded.requiresRecovery else { templateRecoveryError = text(.preferencesRecoveryRequired); return }
        do {
            if try TemplateImportPlanner.revision(loaded.preferences) != review.plan.baseRevision {
                preferences = loaded.preferences; commitFeatureState()
                review.message = workflowText(.staleReview); rebuildTemplateReview(review); return
            }
            isMutatingTemplates = true; pendingCreationWork += 1
            defer { isMutatingTemplates = false; pendingCreationWork -= 1 }
            let transaction = templateTransaction, plan = review.plan
            let receipt = try await Task.detached(priority: .userInitiated) { try transaction.commit(plan) }.value
            let current = store.loadWithStatus()
            preferences = current.requiresRecovery ? receipt.preferences : current.preferences
            commitFeatureState()
            DistributedNotificationCenter.default().post(name: Notification.Name(FileMintAppGroup.preferencesDidChangeNotification), object: nil)
            packageReview = nil
            templateRecoveryError = receipt.cleanupPending ? workflowText(.cleanupPending) : nil
            lastError = templateRecoveryError
        } catch TemplateTransactionError.staleReview {
            let loaded = store.loadWithStatus()
            guard !loaded.requiresRecovery else { templateRecoveryError = text(.preferencesRecoveryRequired); return }
            preferences = loaded.preferences; commitFeatureState()
            review.message = workflowText(.staleReview); rebuildTemplateReview(review)
        } catch {
            review.message = templateErrorText(error, fallback: .importFailed)
            if error as? TemplateTransactionError == .recoveryRequired { templateRecoveryError = workflowText(.recoveryNeeded) }
        }
    }
    func exportTemplatePackage(ids: Set<String>) async {
        guard templateMutationAllowed else { return }
        let selected = committedPreferences.templates.filter { ids.contains($0.id) }
        guard !selected.isEmpty else { lastError = workflowText(.noSelection); return }
        isMutatingTemplates = true; pendingCreationWork += 1
        defer { isMutatingTemplates = false; pendingCreationWork -= 1 }
        let picker = NSSavePanel()
        picker.title = workflowText(.exportSelection); picker.nameFieldStringValue = "Templates.filemint-templates"
        picker.allowedContentTypes = [UTType(exportedAs: "io.github.daigua.filemint.templates", conformingTo: .zip)]; picker.allowsOtherFileTypes = false; picker.canCreateDirectories = true
        guard picker.runModal() == .OK, let target = picker.url else { return }
        let granted = target.startAccessingSecurityScopedResource()
        defer { if granted { target.stopAccessingSecurityScopedResource() } }
        let assets = documentTemplates, defaults = committedPreferences.defaultTemplateIDs
        do {
            let destination = try TemplatePackageCodec.ExportDestination(target)
            try await Task.detached(priority: .userInitiated) {
                let bytes = try TemplatePackageCodec.encode(templates: selected, defaults: defaults, assets: assets)
                try Task.checkCancellation()
                try TemplatePackageCodec.write(bytes, to: destination)
            }.value
            lastError = nil
        } catch FileMintError.replacementRecoveryRequired(let url) {
            lastError = workflowText(.exportRecovery) + " " + url.path
        } catch is FileMintError {
            lastError = workflowText(.exportDestinationChanged)
        } catch {
            lastError = PublicationFailure.issue(for: error)?.message(preferences.language)
                ?? templateErrorText(error, fallback: .exportFailed)
        }
    }
    private func templateErrorText(_ error: Error, fallback: TemplateWorkflowText) -> String {
        if let error = error as? TemplatePackageError { return workflowText(error.textKey) }
        if let error = error as? DocumentTemplateError { return text(error.textKey) }
        if let error = error as? TemplateTransactionError {
            return workflowText(error == .staleReview ? .staleReview : error == .cleanupPending ? .cleanupPending : .recoveryNeeded)
        }
        return workflowText(fallback)
    }
}
