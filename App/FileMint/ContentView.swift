import AppKit
import FileMintCore
import SwiftUI

struct ContentView: View {
    @Environment(\.fileMintPalette) private var palette
    var launchResourceTool: (ResourceTool) -> Void = { FileOperationCoordinator.shared.chooseImages(for: $0) }
    var favoriteLocations: FavoriteLocationsModel = .shared
    var quickSearch: QuickSearchPanelController = .shared
    @EnvironmentObject private var model: PreferencesModel
    @EnvironmentObject private var updater: UpdateModel
    @FocusState private var sidebarFocused: Bool
    @State private var sidebarFrames: [PreferencesModel.Pane: CGRect] = [:]

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Rectangle().fill(FileMintStyle.line).frame(width: 0.7)
            VStack(alignment: .leading, spacing: 0) {
                if model.selectedPane != .fileTypes {
                    SettingsPageHeader(pane: model.selectedPane, language: model.preferences.language) { EmptyView() }
                }
                page
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                if let error = model.lastError {
                    Text(error).foregroundStyle(.red).font(.callout).textSelection(.enabled)
                        .padding([.horizontal, .bottom], 28)
                }
            }
            .padding(.horizontal, 28).padding(.top, 25).padding(.bottom, 30)
            .background(MintCanvas())
        }
        .foregroundStyle(FileMintStyle.ink)
        .environment(\.finderMenuIconStyle, model.preferences.finderMenuIconStyle)
        .buttonStyle(MintButtonStyle())
        .ignoresSafeArea(.container, edges: .top)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshStatus()
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable().frame(width: 36, height: 36)
                    .rotationEffect(.degrees(-6))
                    .shadow(color: FileMintStyle.shadow.opacity(0.15), radius: 3, y: 2)
                    .accessibilityHidden(true)
                Text("FileMint").font(.system(size: 19, weight: .bold)).tracking(-0.6)
                Image(systemName: "sparkle").font(.system(size: 12, weight: .bold))
                    .foregroundStyle(palette.accent).offset(x: -4, y: -7).accessibilityHidden(true)
            }.padding(.horizontal, 16).padding(.top, 38).padding(.bottom, 10)
            Button {
                quickSearch.show(settings: model, favorites: favoriteLocations)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(palette.strong).accessibilityHidden(true)
                    Text(QuickSearchText.title.text(model.preferences.language)).lineLimit(1)
                    Spacer(minLength: 0)
                    // The File menu owns this binding, independently of the optional global hotkey.
                    MintKeycap(text: "⇧⌘K", compact: true)
                }
            }
            .buttonStyle(MintButtonStyle())
            .padding(.horizontal, 12).padding(.bottom, 4)
            .accessibilityIdentifier("settings.quickSearch")
            GeometryReader { viewport in
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(PreferencesModel.Pane.allCases) { pane in
                                if pane == .fileTypes || pane == .fileTools || pane == .general {
                                    Text(pane.groupTitle(model.preferences.language))
                                        .font(.system(size: 11, weight: .semibold)).foregroundStyle(FileMintStyle.muted)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 10).padding(.top, 10).padding(.bottom, 4)
                                        .accessibilityAddTraits(.isHeader)
                                }
                                SettingsSidebarButton(title: model.text(pane.title), symbol: pane.symbol,
                                                      isSelected: model.selectedPane == pane,
                                                      isFocused: sidebarFocused && model.selectedPane == pane) {
                                    model.selectedPane = pane
                                    sidebarFocused = true
                                }
                                .modifier(MintRowFocusEffect())
                                .accessibilityIdentifier("settings.\(pane.rawValue)")
                                .id(pane)
                                .background(GeometryReader { row in
                                    Color.clear.preference(key: SidebarRowFrames.self,
                                        value: [pane: row.frame(in: .named("settings-sidebar"))])
                                })
                            }
                        }.padding(.horizontal, 10).padding(.bottom, 6)
                    }
                    .coordinateSpace(name: "settings-sidebar")
                    .focusable()
                    .modifier(MintRowFocusEffect())
                    .focused($sidebarFocused)
                    .onPreferenceChange(SidebarRowFrames.self) { sidebarFrames = $0 }
                    .onMoveCommand { direction in
                        let offset: Int
                        switch direction {
                        case .up: offset = -1
                        case .down: offset = 1
                        default: return
                        }
                        // A key burst must advance from the synchronously committed
                        // selection, not a per-row SwiftUI focus update from the last frame.
                        let panes = PreferencesModel.Pane.allCases
                        guard let index = panes.firstIndex(of: model.selectedPane) else { return }
                        model.selectedPane = panes[max(0, min(panes.count - 1, index + offset))]
                    }
                    .onChange(of: model.selectedPane) { pane in
                        guard let row = sidebarFrames[pane] else { return }
                        // Keep visible rows stationary; moving native focus between
                        // every row otherwise starts an unnecessary scroll on each key.
                        if row.minY < 0 || row.maxY > viewport.size.height {
                            proxy.scrollTo(pane, anchor: row.minY < 0 ? .top : .bottom)
                        }
                    }
                }
            }
            Rectangle().fill(FileMintStyle.line).frame(height: 0.7)
            VStack(alignment: .leading, spacing: 8) {
                if let update = updater.update, model.selectedPane != .about {
                    Button { model.selectedPane = .about } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Label("\(model.text(.availableVersion)) \(update.version.description)", systemImage: "arrow.down.circle")
                                .font(.caption).fixedSize(horizontal: false, vertical: true)
                            if let summary = update.releaseNotes?.summary(for: model.preferences.language) {
                                Text(verbatim: summary.headline).font(.caption).foregroundStyle(Color.secondary)
                                    .lineLimit(2).multilineTextAlignment(.leading)
                            }
                        }
                    }.buttonStyle(.plain).foregroundStyle(palette.accent)
                        .accessibilityIdentifier("update.openSummary")
                        .accessibilityLabel("\(model.text(.availableVersion)) \(update.version.description). \(update.releaseNotes?.summary(for: model.preferences.language)?.headline ?? "")")
                }
                HStack(spacing: 0) {
                    Button { model.newFile() } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "doc.badge.plus").accessibilityHidden(true)
                            Text(model.text(.customNewFile)).lineLimit(1)
                            Spacer(minLength: 2)
                            Text("⌘N").font(.system(size: 11)).foregroundStyle(palette.strong)
                                .accessibilityHidden(true)
                        }.font(.system(size: 12, weight: .medium)).padding(.horizontal, 10).frame(height: 28)
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityIdentifier("settings.newFile")
                    Rectangle().fill(palette.accent.opacity(0.4)).frame(width: 1, height: 16)
                    Menu {
                        Button(model.text(.newFileFromClipboard)) { model.newFileFromClipboard() }
                        Button(model.text(.pasteImageFile)) { model.pasteImageFile() }
                    } label: {
                        Label(model.preferences.language.resolved() == .chinese ? "更多新建操作" : "More Creation Actions",
                            systemImage: "chevron.down").labelStyle(.iconOnly).font(.system(size: 10, weight: .semibold))
                            .frame(width: 26, height: 28).contentShape(Rectangle())
                    }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                        .accessibilityLabel(model.preferences.language.resolved() == .chinese ? "更多新建操作" : "More Creation Actions")
                        .accessibilityIdentifier("settings.moreCreation")
                }
                .foregroundStyle(palette.strong)
                .background(palette.glow, in: Capsule())
                .overlay(Capsule().strokeBorder(palette.accent.opacity(0.38), lineWidth: 0.8).allowsHitTesting(false))
                Button { model.selectedPane = .folders } label: {
                    HStack(spacing: 6) {
                        Image(systemName: model.extensionEnabled ? "checkmark.circle.fill" : "puzzlepiece.extension")
                            .foregroundStyle(model.extensionEnabled ? palette.accent : FileMintStyle.muted)
                            .accessibilityHidden(true)
                        Text((model.extensionEnabled ? InterfaceText.enabledFinder : .disabledFinder).text(model.preferences.language))
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.system(size: 9, weight: .medium))
                            .accessibilityHidden(true)
                    }
                    .font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
                    .frame(minHeight: 20).contentShape(Rectangle())
                }.buttonStyle(.plain)
            }.padding(.horizontal, 12).padding(.vertical, 10)
        }.frame(width: 192).background(MintCanvas(base: FileMintStyle.sidebar))
    }

    @ViewBuilder private var page: some View {
        switch model.selectedPane {
        case .general: GeneralPane(favorites: favoriteLocations, searchController: quickSearch)
        case .shortcuts: IntegrationsPane(settings: model, favorites: favoriteLocations, page: .shortcuts)
        case .launchers: IntegrationsPane(settings: model, favorites: favoriteLocations, page: .launchers)
        case .creation: CreationSettingsPane()
        case .fileTypes: TypesPane()
        case .folders: FoldersPane()
        case .fileAccess: FileAccessPane()
        case .fileTools: FileToolsPane()
        case .resourceTools: ResourceToolsPane(launchTool: launchResourceTool)
        case .openWith: OpenWithPane()
        case .fileDrawer: FileDrawerSettingsPane()
        case .favoriteLocations: FavoriteLocationsPane(favorites: favoriteLocations)
        case .about: AboutPane()
        }
    }
}

struct SettingsPageHeader<Trailing: View>: View {
    let pane: PreferencesModel.Pane
    let language: AppLanguage
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            MintPanelHeading(title: FileMintStrings.text(pane.title, language: language),
                             subtitle: pane.subtitleText(language), symbol: pane.symbol,
                             group: pane.groupTitle(language))
            Spacer(minLength: 0)
            trailing.fixedSize()
        }.padding(.bottom, 20)
    }
}

private struct SidebarRowFrames: PreferenceKey {
    static let defaultValue: [PreferencesModel.Pane: CGRect] = [:]
    static func reduce(value: inout [PreferencesModel.Pane: CGRect],
                       nextValue: () -> [PreferencesModel.Pane: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

private struct SettingsSidebarButton: View {
    @Environment(\.fileMintPalette) private var palette
    let title: String
    let symbol: String
    let isSelected: Bool
    let isFocused: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol).font(.system(size: 13, weight: .medium))
                    .frame(width: 19, height: 19)
                    .foregroundStyle(isSelected ? palette.strong : FileMintStyle.muted)
                    .background(isSelected ? FileMintStyle.surface : Color.clear, in: Circle())
                    .accessibilityHidden(true)
                Text(title).font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? palette.strong : FileMintStyle.ink)
                    .lineLimit(1).minimumScaleFactor(0.85)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10).frame(height: 29)
            .background {
                RoundedRectangle(cornerRadius: FileMintStyle.rowRadius, style: .continuous)
                    .fill(isSelected ? palette.glow : isHovered ? FileMintStyle.soft : Color.clear)
            }
            .overlay(MintSelectionOutline(selected: isSelected, focused: isFocused, radius: FileMintStyle.rowRadius))
            .overlay(alignment: .leading) {
                if isSelected {
                    Capsule().fill(palette.accent).frame(width: 3, height: 15)
                        .padding(.leading, 3).accessibilityHidden(true)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: FileMintStyle.rowRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension PreferencesModel.Pane {
    func groupTitle(_ language: AppLanguage) -> String {
        switch self {
        case .fileTypes, .creation: InterfaceText.fileCreation.text(language)
        case .fileTools, .resourceTools, .openWith, .favoriteLocations, .fileDrawer, .shortcuts, .launchers: FileMintStrings.text(.extensions, language: language)
        default: InterfaceText.preferences.text(language)
        }
    }

    func subtitleText(_ language: AppLanguage) -> String {
        switch self {
        case .general: InterfaceText.generalSubtitle.text(language)
        case .shortcuts: language.resolved() == .chinese ? "用原生动作连接工作流，把名称与文本带入 FileMint 草稿。" : "Connect native actions to bring names and workflow text into FileMint drafts."
        case .launchers: LauncherText.subtitle.text(language)
        case .creation: InterfaceText.creationSubtitle.text(language)
        case .fileTypes: InterfaceText.typesSubtitle.text(language)
        case .folders: InterfaceText.foldersSubtitle.text(language)
        case .fileAccess: FileMintStrings.text(.fileAccessHint, language: language)
        case .fileTools: InterfaceText.filesSubtitle.text(language)
        case .resourceTools: InterfaceText.resourceSubtitle.text(language)
        case .openWith: FileMintStrings.text(.openWithAppsHint, language: language)
        case .fileDrawer: FileMintStrings.text(.fileDrawerHint, language: language)
        case .favoriteLocations: FavoriteText.subtitle.text(language)
        case .about: language.resolved() == .chinese ? "查看应用信息、更新与使用指南。" : "App information, updates and the user guide."
        }
    }
    var title: FileMintTextKey {
        switch self {
        case .general: .general
        case .shortcuts: .shortcuts
        case .launchers: .launchers
        case .creation: .creationSettings
        case .fileTypes: .templatesAndTypes
        case .folders: .finderAndFolders
        case .fileAccess: .fileAccess
        case .fileTools: .fileTools
        case .resourceTools: .resourceTools
        case .openWith: .openWithApps
        case .fileDrawer: .fileDrawer
        case .favoriteLocations: .favoriteLocations
        case .about: .about
        }
    }

    var subtitle: FileMintTextKey {
        switch self {
        case .general: .generalSettingsHint
        case .shortcuts, .launchers: .launcherSettingsHint
        case .creation: .creationSettingsHint
        case .fileTypes: .fileTypeHint
        case .folders: .finderFoldersHint
        case .fileAccess: .fileAccessHint
        case .fileTools: .fileToolsHint
        case .resourceTools: .resourceToolsHint
        case .openWith: .openWithAppsHint
        case .fileDrawer: .fileDrawerHint
        case .favoriteLocations: .favoriteLocations
        case .about: .productTagline
        }
    }

    var symbol: String {
        switch self {
        case .general: "slider.horizontal.3"
        case .shortcuts: "command"
        case .launchers: "terminal"
        case .creation: "doc.badge.plus"
        case .fileTypes: "doc.on.doc"
        case .folders: "folder"
        case .fileAccess: "lock"
        case .fileTools: "wrench.and.screwdriver"
        case .resourceTools: "photo.on.rectangle"
        case .openWith: FileToolAppearance.openWithSymbol
        case .fileDrawer: "sidebar.right"
        case .favoriteLocations: "star"
        case .about: "info.circle"
        }
    }
}
