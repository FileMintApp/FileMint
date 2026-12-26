import AppKit
import FileMintCore
import SwiftUI

/// A command palette must accept keyboard focus even when opened while another
/// app is active. Do not rely on NSPanel inferring this from hosted controls.
private final class QuickSearchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) {
        guard (firstResponder as? NSTextView)?.hasMarkedText() != true else { return }
        performClose(sender)
    }
}

private struct QuickSearchResumeState {
    var query: String
    var scope: QuickSearchGroup?
    var selection: QuickSearchSelection
}

@MainActor
final class QuickSearchPanelController: NSObject, NSWindowDelegate {
    struct OperationContext {
        fileprivate let generation: UInt64
        fileprivate let owner: NSPanel?
    }

    static let shared = QuickSearchPanelController()
    private(set) var panel: NSPanel?
    private weak var searchField: NSSearchField?
    private var savedSearch: QuickSearchResumeState?
    private var generation: UInt64 = 0
    private var selectQueryOnFocus = false
    private var relatedInteractions = 0
    private var trackedMenus: Set<ObjectIdentifier> = []
    private var frontmostApplicationAtPresentation: pid_t?
    private let performFavoriteActivation: @MainActor (UUID, Bool, FavoriteLocationsModel) async throws -> Void
    private let openSettings: (PreferencesModel.Pane) -> Void
    private let openDrawer: () -> Void
    private let chooseImages: (ResourceTool) throws -> Bool

    init(openSettings: @escaping (PreferencesModel.Pane) -> Void = { SettingsWindowController.shared.show(pane: $0) },
         openDrawer: @escaping () -> Void = { FileDrawerController.shared.show() },
         chooseImages: @escaping (ResourceTool) throws -> Bool = { tool in
             let coordinator = FileOperationCoordinator.shared
             guard !coordinator.isBusy else { throw QuickSearchExecutionError.busy }
             NSApp.activate(ignoringOtherApps: true)
             return coordinator.chooseImages(for: tool)
         },
         activateFavorite: @escaping @MainActor (UUID, Bool, FavoriteLocationsModel) async throws -> Void = { id, openFile, favorites in
        if openFile { try await favorites.openFile(id) }
        else { try await favorites.locate(id) }
    }) {
        self.performFavoriteActivation = activateFavorite
        self.openSettings = openSettings
        self.openDrawer = openDrawer
        self.chooseImages = chooseImages
        super.init()
    }

    private var presentationScreen: NSScreen? {
        #if FILEMINT_NATIVE_QA
        if let screen = NativeQADisplay.screen { return screen }
        #endif
        return NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
    }

    func show(settings: PreferencesModel = .shared, favorites: FavoriteLocationsModel = .shared) {
        if let modal = NSApp.modalWindow ?? NSApp.windows.compactMap(\.attachedSheet).first {
            NSApp.activate(ignoringOtherApps: true); modal.makeKeyAndOrderFront(nil)
            return
        }
        generation &+= 1
        frontmostApplicationAtPresentation = NSWorkspace.shared.frontmostApplication?.processIdentifier
        if let panel {
            selectQueryOnFocus = true
            panel.makeKeyAndOrderFront(nil); focusSearch()
            return
        }
        selectQueryOnFocus = true
        let visible = presentationScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 900, height: 700)
        let size = NSSize(width: min(680, visible.width), height: min(500, visible.height))
        let window = QuickSearchPanel(contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel], backing: .buffered, defer: false)
        window.identifier = NSUserInterfaceItemIdentifier("io.github.daigua.filemint.quick-search")
        window.title = QuickSearchText.title.text(settings.preferences.language)
        window.contentMinSize = NSSize(width: min(520, size.width), height: min(360, size.height))
        window.titleVisibility = .hidden; window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(button)?.isHidden = true
        }
        window.isReleasedWhenClosed = false; window.isRestorable = false
        window.isFloatingPanel = true
        window.becomesKeyOnlyIfNeeded = false
        window.hidesOnDeactivate = false; window.level = .floating
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.backgroundColor = FileMintStyle.backgroundNS; window.delegate = self
        panel = window
        window.contentView = NSHostingView(rootView: QuickSearchView(settings: settings, favorites: favorites,
            controller: self, initialState: savedSearch, createdField: { [weak self, weak window] field in
                guard let self, let window, self.panel === window, field.window === window else { return }
                self.searchField = field
                window.initialFirstResponder = field
                self.focusSearch()
            }, rememberState: { [weak self, weak window] state in
                guard let self, let window, self.panel === window else { return }
                self.savedSearch = state
            }).fileMintTheme())
        window.setFrameOrigin(NSPoint(x: visible.midX - window.frame.width / 2,
                                      y: visible.midY - window.frame.height / 2))
        // A nonactivating panel takes keyboard focus directly. Requesting app
        // activation as well races macOS's asynchronous activation decision.
        window.makeKeyAndOrderFront(nil)
        focusSearch()
        startObservingDismissal()
    }

    func toggle(settings: PreferencesModel = .shared, favorites: FavoriteLocationsModel = .shared) {
        if panel?.isKeyWindow == true, relatedInteractions == 0,
           NSApp.modalWindow == nil, panel?.attachedSheet == nil {
            close()
        } else {
            show(settings: settings, favorites: favorites)
        }
    }

    func showFromExternal(settings: PreferencesModel, favorites: FavoriteLocationsModel) async throws -> ExternalSearchResult {
        guard NSApp.modalWindow == nil, NSApp.windows.allSatisfy({ $0.attachedSheet == nil }) else { return .busy }
        try Task.checkCancellation()
        let previous = panel
        show(settings: settings, favorites: favorites)
        guard let owner = panel else { return .unavailable }
        let shownGeneration = generation
        func closeNewPresentation() {
            if previous == nil, panel === owner, generation == shownGeneration,
               owner.attachedSheet == nil, relatedInteractions == 0 { close() }
        }
        let deadline = ContinuousClock.now.advanced(by: .seconds(2))
        do {
            while ContinuousClock.now < deadline {
                try Task.checkCancellation()
                guard panel === owner, generation == shownGeneration, owner.isVisible else { return .unavailable }
                if NSApp.modalWindow != nil || NSApp.windows.contains(where: { $0.attachedSheet != nil }) {
                    closeNewPresentation()
                    return .busy
                }
                if owner.isKeyWindow, let field = searchField, field.window === owner,
                   let editor = field.currentEditor(), owner.firstResponder === editor {
                    return previous == nil ? .shown : .alreadyVisible
                }
                try await Task.sleep(for: .milliseconds(20))
            }
        } catch {
            closeNewPresentation()
            throw error
        }
        closeNewPresentation()
        return .unavailable
    }

    func close() { panel?.close() }
    func focusSearch() {
        guard let panel else { return }
        if let searchField, searchField.window === panel { focus(searchField, in: panel) }
        // Hosting can mount the field after show(), and a SwiftUI Button can
        // update focus after its action returns. Finish focus in that same panel
        // on the next turn; never resurrect a closed or replaced search session.
        DispatchQueue.main.async { [weak self, weak panel] in
            guard let self, let panel, self.panel === panel, panel.isVisible,
                  panel.isKeyWindow, let field = self.searchField, field.window === panel else { return }
            self.focus(field, in: panel)
        }
    }
    private func focus(_ field: NSSearchField, in panel: NSPanel) {
        if panel.firstResponder !== field.currentEditor() { panel.makeFirstResponder(field) }
        if selectQueryOnFocus, let editor = field.currentEditor() as? NSTextView, !editor.hasMarkedText() {
            editor.setSelectedRange(NSRange(location: 0, length: editor.string.utf16.count))
            selectQueryOnFocus = false
        }
    }
    func windowDidBecomeKey(_ notification: Notification) {
        guard notification.object as? NSWindow === panel else { return }
        focusSearch()
    }
    func windowDidResignKey(_ notification: Notification) {
        guard notification.object as? NSWindow === panel else { return }
        scheduleDismissal()
    }
    func windowWillClose(_ notification: Notification) {
        guard notification.object as? NSWindow === panel else { return }
        stopObservingDismissal()
        panel = nil; searchField = nil
        relatedInteractions = 0; trackedMenus.removeAll()
        selectQueryOnFocus = false
    }

    /// Acquire before scheduling the relink task: its first await can otherwise
    /// leave a gap between the context menu closing and its picker appearing.
    func beginRelatedInteraction() -> @MainActor () -> Void {
        guard let owner = panel else { return {} }
        relatedInteractions += 1
        var finished = false
        return { [weak self, weak owner] in
            guard !finished else { return }
            finished = true
            guard let self, let owner, self.panel === owner else { return }
            self.relatedInteractions -= 1
            if self.relatedInteractions == 0, NSApp.isActive,
               NSApp.keyWindow == nil || NSApp.keyWindow === owner,
               NSApp.modalWindow == nil, owner.attachedSheet == nil {
                owner.makeKeyAndOrderFront(nil)
                self.focusSearch()
            } else {
                self.scheduleDismissal()
            }
        }
    }

    /// AppKit can promote the main settings window when a modal picker ends.
    /// Restore its search owner at that precise boundary, before any later I/O;
    /// finishing background work must never perform this focus transfer.
    func relatedPickerDidClose(_ context: OperationContext) {
        guard generation == context.generation, let owner = context.owner,
              panel === owner, owner.isVisible, relatedInteractions > 0,
              NSApp.isActive, NSApp.modalWindow == nil else { return }
        owner.makeKeyAndOrderFront(nil)
        focusSearch()
    }

    private func startObservingDismissal() {
        NotificationCenter.default.addObserver(self, selector: #selector(menuBegan(_:)),
            name: NSMenu.didBeginTrackingNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(menuEnded(_:)),
            name: NSMenu.didEndTrackingNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(applicationChanged(_:)),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(spaceChanged),
            name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    }

    private func stopObservingDismissal() {
        for name in [NSMenu.didBeginTrackingNotification, NSMenu.didEndTrackingNotification] {
            NotificationCenter.default.removeObserver(self, name: name, object: nil)
        }
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification] {
            NSWorkspace.shared.notificationCenter.removeObserver(self, name: name, object: nil)
        }
    }

    @objc private func menuBegan(_ notification: Notification) {
        guard let panel, panel.isVisible, let menu = notification.object as? NSMenu,
              panel.isKeyWindow || !trackedMenus.isEmpty else { return }
        trackedMenus.insert(ObjectIdentifier(menu))
    }

    @objc private func menuEnded(_ notification: Notification) {
        guard let menu = notification.object as? NSMenu,
              trackedMenus.remove(ObjectIdentifier(menu)) != nil else { return }
        scheduleDismissal()
    }

    @objc private func applicationChanged(_ notification: Notification) {
        guard let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              application.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              application.processIdentifier != frontmostApplicationAtPresentation else { return }
        scheduleDismissal()
    }
    @objc private func spaceChanged() { scheduleDismissal(leavingSpace: true) }

    private func scheduleDismissal(leavingSpace: Bool = false) {
        guard let owner = panel else { return }
        // AppKit may temporarily transfer key status to a menu or IME. Let the
        // native event finish, then check the same window and related UI again.
        DispatchQueue.main.async { [weak self, weak owner] in
            guard let self, let owner, self.panel === owner, owner.isVisible,
                  leavingSpace || !owner.isKeyWindow,
                  self.relatedInteractions == 0, self.trackedMenus.isEmpty,
                  owner.attachedSheet == nil,
                  (self.searchField?.currentEditor() as? NSTextView)?.hasMarkedText() != true else { return }
            owner.close()
        }
    }

    func captureOperation() -> OperationContext { .init(generation: generation, owner: panel) }

    fileprivate func isCurrent(_ context: OperationContext) -> Bool {
        generation == context.generation && panel != nil && panel === context.owner
    }

    private func completeSearch(_ context: OperationContext) {
        guard generation == context.generation else { return }
        savedSearch = nil
        if let owner = context.owner, panel === owner { owner.close() }
    }

    func activateFavorite(_ id: UUID, openFile: Bool = false, favorites: FavoriteLocationsModel,
                          context: OperationContext? = nil) async throws {
        guard favorites.catalog.items.contains(where: { $0.id == id }) else { throw QuickSearchExecutionError.unavailable }
        guard !favorites.isBusy else { throw QuickSearchExecutionError.busy }
        let context = context ?? captureOperation()
        try await performFavoriteActivation(id, openFile, favorites)
        // The user may have closed this search and opened another while the
        // bookmark or catalog operation was pending. That new query is theirs.
        completeSearch(context)
    }

    /// Revalidate the stable identity using committed state, never the row title,
    /// current Finder selection or the last search-result position.
    func execute(_ id: QuickSearchID, settings: PreferencesModel, favorites: FavoriteLocationsModel,
                 context: OperationContext? = nil, pasteboard: NSPasteboard? = nil) async throws {
        let context = context ?? captureOperation()
        let presentation: PreferencesModel.CreationPresentation
        switch id {
        case .command(let action):
            switch action {
            case .newFile: presentation = settings.newFile()
            case .clipboardText:
                presentation = settings.presentClipboardText(in: nil, pasteboard: pasteboard ?? .general, showErrorAlert: false)
            case .clipboardImage:
                presentation = await settings.presentClipboardImage(in: settings.initialCreationDirectory,
                    pasteboard: pasteboard ?? .general, showErrorAlert: false) {
                    self.isCurrent(context)
                }
            case .openFileDrawer:
                guard settings.committedPreferences.fileDrawer.enabled,
                      context.owner == nil || isCurrent(context) else { throw QuickSearchExecutionError.unavailable }
                guard NSApp.modalWindow == nil, NSApp.windows.allSatisfy({ $0.attachedSheet == nil }) else {
                    throw QuickSearchExecutionError.busy
                }
                completeSearch(context)
                openDrawer()
                return
            }
        case .imageTool(let tool):
            guard isCurrent(context) else { throw QuickSearchExecutionError.unavailable }
            guard NSApp.modalWindow == nil, NSApp.windows.allSatisfy({ $0.attachedSheet == nil }) else {
                throw QuickSearchExecutionError.busy
            }
            let finishInteraction = beginRelatedInteraction()
            defer { finishInteraction() }
            if try chooseImages(tool) {
                completeSearch(context)
            } else {
                relatedPickerDidClose(context)
            }
            return
        case .template(let templateID):
            guard settings.committedPreferences.templates.contains(where: { $0.id == templateID && $0.isEnabled }) else {
                throw QuickSearchExecutionError.unavailable
            }
            presentation = settings.newFile(templateID: templateID)
        case .favorite(let itemID):
            try await activateFavorite(itemID, favorites: favorites, context: context)
            return
        case .settings(let name):
            guard let pane = PreferencesModel.Pane(rawValue: name) else { throw QuickSearchExecutionError.unavailable }
            completeSearch(context)
            settings.selectedPane = pane; openSettings(pane)
            return
        }
        switch presentation {
        case .presented: completeSearch(context)
        case .busy: throw QuickSearchExecutionError.busy
        case .failed(let key): throw QuickSearchExecutionError.creation(key)
        }
    }
}

enum QuickSearchExecutionError: Error { case unavailable, busy, creation(FileMintTextKey) }

@MainActor
enum QuickSearchSettingsCatalog {
    static func entries(language: AppLanguage) -> [QuickSearchResult] {
        PreferencesModel.Pane.allCases.map { pane in
            let aliases: [String] = switch pane {
            case .general: ["appearance", "theme", "language", "startup", "login", "shortcut", "hotkey", "menu bar", "外观", "主题", "语言", "开机", "快捷键", "菜单栏"]
            case .shortcuts: ["shortcuts", "workflow", "快捷指令", "联动", "工作流"]
            case .launchers: ["launchers", "raycast", "script", "url", "启动器", "脚本", "链接"]
            case .fileTypes: ["templates", "types", "filename rules", "file name rules", "模板", "类型", "文件名规则", "命名规则"]
            case .creation: ["creation", "collision", "preview", "新建", "创建", "重名", "预览"]
            case .folders: ["folders", "finder", "menu locations", "目录", "菜单范围", "扩展"]
            case .fileAccess: ["permission", "authorization", "folder access", "授权", "权限", "目录授权", "读写"]
            case .fileTools: ["rename", "checksum", "hash", "move", "file info", "scan qr code", "qrcode",
                              "finder path bar", "navigation bar", "重命名", "校验", "移动", "文件信息", "扫描二维码", "扫码",
                              "路径栏", "导航条", "导航栏"]
            case .resourceTools: ["images", "ocr", "compress", "convert", "图片", "压缩", "转换", "文字识别"]
            case .openWith: ["open with", "terminal", "应用", "终端"]
            case .fileDrawer: ["drawer", "preview", "file drawer settings", "文件抽屉", "文件抽屉设置", "预览"]
            case .favoriteLocations: ["favorites", "locations", "常用", "收藏", "分组"]
            case .about: ["about", "version", "update", "license", "关于", "版本", "更新", "许可"]
            }
            return QuickSearchResult(id: .settings(pane.rawValue), title: FileMintStrings.text(pane.title, language: language),
                detail: pane.groupTitle(language), symbol: pane.symbol,
                keywords: aliases + [FileMintStrings.text(pane.title, language: .english), FileMintStrings.text(pane.title, language: .chinese)])
        }
    }
}

private struct QuickSearchView: View {
    @Environment(\.fileMintPalette) private var palette
    @ObservedObject var settings: PreferencesModel
    @ObservedObject var favorites: FavoriteLocationsModel
    let controller: QuickSearchPanelController
    let createdField: (NSSearchField) -> Void
    let rememberState: (QuickSearchResumeState) -> Void
    private let restoresSelection: Bool
    @State private var query = ""
    @State private var scope: QuickSearchGroup?
    @State private var results: [QuickSearchResult] = []
    @State private var selection = QuickSearchSelection()
    @State private var message: String?
    @State private var executing = false
    private var language: AppLanguage { settings.preferences.language }
    private var isEmptyQuery: Bool { query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var selectedResult: QuickSearchResult? { results.first { $0.id == selection.id } }

    init(settings: PreferencesModel, favorites: FavoriteLocationsModel,
         controller: QuickSearchPanelController, initialState: QuickSearchResumeState?,
         createdField: @escaping (NSSearchField) -> Void,
         rememberState: @escaping (QuickSearchResumeState) -> Void) {
        self.settings = settings; self.favorites = favorites; self.controller = controller
        self.createdField = createdField; self.rememberState = rememberState
        restoresSelection = initialState != nil
        _query = State(initialValue: initialState?.query ?? "")
        _scope = State(initialValue: initialState?.scope)
        _selection = State(initialValue: initialState?.selection ?? QuickSearchSelection())
    }

    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                searchHeader(move: { offset in
                    selection.move(offset, in: results)
                    remember()
                    scrollToSelection(proxy)
                })
                scopeBar
                Rectangle().fill(FileMintStyle.line).frame(height: 1)
                if results.isEmpty {
                    GeometryReader { geometry in
                        ScrollView {
                            emptyState.frame(maxWidth: .infinity).frame(minHeight: geometry.size.height)
                        }
                    }
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 3) {
                            ForEach(QuickSearchGroup.allCases, id: \.self) { group in
                                let rows = results.filter { $0.group == group }
                                if !rows.isEmpty {
                                    sectionHeader(group, count: rows.count).id(group.rawValue)
                                    ForEach(rows) { result in row(result).id(result.id) }
                                }
                            }
                        }.padding(.horizontal, 12)
                    }.padding(.bottom, 12)
                }
                if let message {
                    Label {
                        Text(message).foregroundStyle(FileMintStyle.ink)
                    } icon: {
                        Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
                    }.font(.system(size: 12))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20).padding(.vertical, 10)
                        .accessibilityIdentifier("quickSearch.feedback")
                }
                footer
            }
            .onChange(of: query) { _ in scrollToResultsStart(proxy) }
            .onChange(of: scope) { _ in scrollToResultsStart(proxy) }
            .onAppear {
                rebuild(reset: !restoresSelection)
                scrollToSelection(proxy)
            }
        }
        .foregroundStyle(FileMintStyle.ink).background(MintCanvas(base: FileMintStyle.surface)).ignoresSafeArea()
        .onReceive(settings.$committedPreferences) { snapshot in rebuild(preferences: snapshot) }
        .onReceive(favorites.$catalog) { snapshot in rebuild(catalog: snapshot) }
    }

    private func searchHeader(move: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 21, weight: .semibold)).foregroundStyle(palette.strong)
                .frame(width: 28, height: 37)
                .accessibilityHidden(true)
            QuickSearchInputField(text: Binding(get: { query }, set: { value in
                query = value
                // AppKit may deliver Return before SwiftUI's next update.
                // Rebuild from this exact input and scope in the same callback.
                rebuild(query: value, reset: true)
            }), placeholder: QuickSearchText.placeholder.text(language), move: move,
                submit: executeSelected, cancel: controller.close, onCreate: createdField, paletteStyle: true)
                .frame(height: 34).accessibilityIdentifier("quickSearch.query")
                .accessibilityLabel(QuickSearchText.title.text(language))
            Button(action: controller.close) {
                Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary).frame(width: 26, height: 26)
                    .background(FileMintStyle.soft, in: Circle())
            }.buttonStyle(.plain).help(QuickSearchText.close.text(language))
                .accessibilityLabel(QuickSearchText.close.text(language))
                .accessibilityIdentifier("quickSearch.close")
        }
        .padding(.horizontal, 13).padding(.vertical, 7)
        .mintPill()
        .padding(.horizontal, 14).padding(.top, 14).padding(.bottom, 10)
    }

    private var scopeBar: some View {
        HStack(spacing: 5) {
            scopeButton(nil, index: 1)
            ForEach(Array(QuickSearchGroup.allCases.enumerated()), id: \.element) { index, group in
                scopeButton(group, index: index + 2)
            }
            Spacer(minLength: 0)
        }.padding(.horizontal, 14).padding(.bottom, 10)
    }

    private func scopeButton(_ group: QuickSearchGroup?, index: Int) -> some View {
        let title = scopeTitle(group)
        return Button { changeScope(group) } label: {
            HStack(spacing: 6) {
                Text(title).font(.system(size: 12, weight: scope == group ? .semibold : .regular))
                Text("⌘" + String(index)).font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(scope == group ? palette.strong : FileMintStyle.muted).accessibilityHidden(true)
            }.fixedSize().padding(.horizontal, 8).padding(.vertical, 5)
        }
        .buttonStyle(QuickSearchScopeStyle(selected: scope == group))
        .keyboardShortcut(KeyEquivalent(Character(String(index))), modifiers: .command)
        .accessibilityLabel(title)
        .accessibilityAddTraits(scope == group ? [.isSelected] : [])
        .accessibilityIdentifier("quickSearch.scope." + (group?.rawValue ?? "all"))
        .help(title + " · ⌘" + String(index))
    }

    private func sectionHeader(_ group: QuickSearchGroup, count: Int) -> some View {
        HStack(spacing: 6) {
            Text(scope == nil && isEmptyQuery && group == .actions
                 ? QuickSearchText.suggestions.text(language) : scopeTitle(group))
                .fontWeight(.semibold)
            Text("\(count)").monospacedDigit().fontWeight(.medium)
                .padding(.horizontal, 5).background(FileMintStyle.soft, in: Capsule())
        }
        .font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
        .padding(.horizontal, 9).padding(.top, 12).padding(.bottom, 3)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }

    private func row(_ result: QuickSearchResult) -> some View {
        let unavailable: Bool = if case .favorite(let id) = result.id { favorites.unavailableIDs.contains(id) } else { false }
        let selected = selection.id == result.id
        let compact = result.group == .templates || result.group == .settings
        let title = Text(result.title).font(.system(size: 13, weight: .semibold))
            .foregroundStyle(FileMintStyle.ink).lineLimit(1).truncationMode(.middle)
        let description = detail(result)
        return Button {
            selection.select(result.id); remember(); executeSelected()
        } label: {
            HStack(spacing: 12) {
                resultIcon(result)
                if compact {
                    title
                    Spacer(minLength: 0)
                    Text(result.detail)
                        .font(.system(size: 11, design: result.group == .templates ? .monospaced : .default))
                        .foregroundStyle(FileMintStyle.muted).lineLimit(1).truncationMode(.middle)
                        .accessibilityLabel(description)
                } else {
                    VStack(alignment: .leading, spacing: 3) {
                        title
                        Text(description).font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
                            .lineLimit(1).truncationMode(.middle)
                    }
                    Spacer(minLength: 0)
                }
                if unavailable {
                    Image(systemName: "exclamationmark.circle").foregroundStyle(.orange)
                        .accessibilityLabel(FavoriteText.unavailable.text(language))
                }
                Image(systemName: "return").font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.accent).opacity(selected ? 1 : 0)
                    .frame(width: 18).accessibilityHidden(true)
            }.padding(.horizontal, 9).padding(.vertical, compact ? 4 : 8)
                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }
        .buttonStyle(MintSelectionRowStyle(selected: selected)).disabled(executing)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
        .help(result.title + " — " + description)
        .contextMenu {
            if case .favorite(let id) = result.id {
                Button(FavoriteText.relink.text(language)) {
                    let finish = controller.beginRelatedInteraction()
                    let context = controller.captureOperation()
                    Task {
                        defer { finish() }
                        await favorites.relink(id, language: language, pickerDidClose: {
                            controller.relatedPickerDidClose(context)
                            finish()
                        })
                    }
                }.disabled(favorites.isBusy)
                if favorites.catalog.items.first(where: { $0.id == id })?.kind == .file {
                    Button(FavoriteText.openFile.text(language)) {
                        let context = controller.captureOperation()
                        Task {
                            do { try await controller.activateFavorite(id, openFile: true, favorites: favorites, context: context) }
                            catch {
                                if controller.isCurrent(context) { message = QuickSearchText.unavailable.text(language) }
                            }
                        }
                    }.disabled(favorites.isBusy)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass").font(.system(size: 28, weight: .light))
                .foregroundStyle(palette.accent).padding(16)
                .background(FileMintStyle.soft, in: Circle()).accessibilityHidden(true)
            Text((isEmptyQuery ? QuickSearchText.emptyCategory : .noResults).text(language))
                .font(.system(size: 15, weight: .medium))
                .accessibilityIdentifier("quickSearch.empty")
            Text(QuickSearchText.emptyHint.text(language)).font(.system(size: 12)).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                if !isEmptyQuery {
                    Button(QuickSearchText.clear.text(language)) {
                        query = ""; rebuild(query: "", reset: true); controller.focusSearch()
                    }.buttonStyle(MintButtonStyle()).accessibilityIdentifier("quickSearch.clear")
                }
                if scope != nil {
                    Button(QuickSearchText.showAll.text(language)) { changeScope(nil) }
                        .buttonStyle(MintButtonStyle())
                }
            }.padding(.top, 3)
        }.padding(20)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            Rectangle().fill(FileMintStyle.line).frame(height: 1)
            HStack(spacing: 12) {
                ViewThatFits(in: .horizontal) {
                    navigationHints(showLabels: true)
                    navigationHints(showLabels: false)
                }
                Spacer(minLength: 4)
                Button(action: executeSelected) {
                    HStack(spacing: 8) {
                        if executing { ProgressView().controlSize(.mini) }
                        Text(executing ? QuickSearchText.working.text(language) : actionTitle)
                            .font(.system(size: 11, weight: .medium))
                        keycap("↵")
                    }.foregroundStyle(selectedResult == nil ? Color.secondary : palette.strong)
                        .fixedSize(horizontal: true, vertical: false)
                }.buttonStyle(.plain).disabled(executing || selectedResult == nil).layoutPriority(1)
                    .accessibilityIdentifier("quickSearch.primaryAction")
            }.font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
                .padding(.horizontal, 20).frame(height: 48)
                .background(FileMintStyle.background)
        }
    }

    private func navigationHints(showLabels: Bool) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 5) {
                keycap("↑↓")
                if showLabels { Text(QuickSearchText.navigate.text(language)) }
            }.accessibilityElement(children: .ignore)
                .accessibilityLabel(QuickSearchText.navigate.text(language) + " ↑↓")
            HStack(spacing: 5) {
                keycap("esc")
                if showLabels { Text(QuickSearchText.close.text(language)) }
            }.accessibilityElement(children: .ignore)
                .accessibilityLabel(QuickSearchText.close.text(language) + " Escape")
        }.fixedSize()
    }

    private func keycap(_ text: String) -> some View {
        MintKeycap(text: text)
    }

    private var actionTitle: String {
        guard let result = selectedResult else { return QuickSearchText.results.text(language) }
        switch result.id {
        case .command(.openFileDrawer):
            return FileMintStrings.text(.openFileDrawer, language: language)
        case .command, .template: return QuickSearchText.create.text(language)
        case .imageTool: return ResourceText.chooseImages.text(language)
        case .favorite: return QuickSearchText.locate.text(language)
        case .settings: return QuickSearchText.openSettings.text(language)
        }
    }

    private func scopeTitle(_ group: QuickSearchGroup?) -> String {
        guard let group else { return QuickSearchText.all.text(language) }
        return group == .favorites ? QuickSearchText.favorites.text(language) : group.title(language)
    }

    @ViewBuilder private func resultIcon(_ result: QuickSearchResult) -> some View {
        if result.group == .templates {
            Image(nsImage: FileMintStyle.documentGlyph(String(result.detail.dropFirst())))
                .resizable().scaledToFit().frame(width: 32, height: 32).accessibilityHidden(true)
        } else {
            MintSymbolTile(symbol: result.symbol, size: 32)
        }
    }

    private func detail(_ result: QuickSearchResult) -> String {
        switch result.id {
        case .command(.newFile): return CreationMenuAction.newFile.detail(language)
        case .command(.clipboardText): return CreationMenuAction.clipboardText.detail(language)
        case .command(.clipboardImage): return CreationMenuAction.clipboardImage.detail(language)
        case .command(.openFileDrawer):
            return language.resolved() == .chinese ? "打开或聚焦文件抽屉" : "Open or focus the file drawer"
        case .template: return result.detail + " · " + QuickSearchText.templateDetail.text(language)
        case .favorite: return (result.detail as NSString).abbreviatingWithTildeInPath
        default: return result.detail
        }
    }

    private func changeScope(_ group: QuickSearchGroup?) {
        scope = group
        rebuild(reset: true)
        controller.focusSearch()
    }

    private func scrollToResultsStart(_ proxy: ScrollViewProxy) {
        if let group = results.first?.group { proxy.scrollTo(group.rawValue, anchor: .top) }
    }

    private func scrollToSelection(_ proxy: ScrollViewProxy) {
        guard let id = selection.id else { return }
        if id == results.first?.id {
            // Include the first section's heading when returning to the top.
            scrollToResultsStart(proxy)
        } else {
            proxy.scrollTo(id)
        }
    }

    private func rebuild(query: String? = nil, preferences: FileMintPreferences? = nil,
                         catalog: FavoriteLocationsCatalog? = nil, reset: Bool = false) {
        let snapshot = preferences ?? settings.committedPreferences
        let matches = QuickSearchCatalog.search(query ?? self.query, preferences: snapshot, favorites: catalog ?? favorites.catalog,
            settings: QuickSearchSettingsCatalog.entries(language: snapshot.language), scope: scope)
        results = matches
        selection.reconcile(matches, reset: reset)
        message = nil
        remember()
    }

    private func remember() {
        rememberState(.init(query: query, scope: scope, selection: selection))
    }

    private func executeSelected() {
        guard !executing, let id = selection.id, results.contains(where: { $0.id == id }) else { return }
        executing = true
        let context = controller.captureOperation()
        Task { @MainActor in
            defer { executing = false }
            do { try await controller.execute(id, settings: settings, favorites: favorites, context: context) }
            catch QuickSearchExecutionError.busy {
                if controller.isCurrent(context) { message = QuickSearchText.busy.text(language) }
            }
            catch QuickSearchExecutionError.creation(let key) {
                if controller.isCurrent(context) { message = settings.text(key) }
            }
            catch {
                if controller.isCurrent(context) { message = QuickSearchText.unavailable.text(language) }
            }
        }
    }
}

private struct QuickSearchScopeStyle: ButtonStyle {
    @Environment(\.fileMintPalette) private var palette
    let selected: Bool
    @Environment(\.isFocused) private var focused
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(selected ? palette.strong : FileMintStyle.muted)
            .background(selected ? FileMintStyle.surface : hovered ? FileMintStyle.soft : Color.clear, in: Capsule())
            .overlay(MintSelectionOutline(selected: selected, focused: focused, radius: 14))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .onHover { hovered = $0 }
    }
}
