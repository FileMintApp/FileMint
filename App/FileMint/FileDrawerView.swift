import AppKit
import FileMintCore
import QuickLookUI
import SwiftUI

@MainActor
struct FileDrawerView: View {
    @Environment(\.fileMintPalette) private var palette
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @ObservedObject var model: FileDrawerModel
    @ObservedObject var settings: PreferencesModel
    let browserFocus: FileDrawerBrowserFocus
    @State private var showingShortcuts = false
    @State private var restoringActionFocus = false

    private var chinese: Bool { settings.preferences.language.resolved() == .chinese }
    private func label(_ english: String, _ mandarin: String) -> String { chinese ? mandarin : english }
    private var showsHints: Bool { settings.preferences.fileDrawer.showsShortcutHints }

    var body: some View {
        Group {
            if showsHints && showingShortcuts {
                FileDrawerShortcutGuide(chinese: chinese) { showingShortcuts = false }
            } else {
                contents
            }
        }
        .disabled(model.actionPalette != nil)
        .accessibilityHidden(model.actionPalette != nil)
        .overlay {
            if let session = model.actionPalette {
                GeometryReader { frame in
                    ZStack(alignment: .bottomTrailing) {
                        Color.clear.contentShape(Rectangle()).onTapGesture { if !model.writing { model.closeActionPalette() } }
                            .accessibilityHidden(true)
                        FileDrawerActionPalette(model: model, session: session, chinese: chinese, showsHints: showsHints,
                                                availableHeight: frame.size.height - 56)
                            .id(session.id)
                            .frame(width: max(1, min(model.applicationList == nil && model.moveDestinationList == nil ? 300 : 360,
                                                     frame.size.width - 24)))
                            .padding(.trailing, 12).padding(.bottom, 44)
                    }
                }
            }
        }
        .onChange(of: model.actionPalette?.id) { id in
            if id != nil {
                restoringActionFocus = false
                showingShortcuts = false
            } else if model.busy || model.isSearching {
                restoringActionFocus = true
            } else {
                browserFocus.restore(model, search: model.actionReturnsToSearch)
            }
        }
        .onChange(of: model.busy || model.isSearching) { loading in
            if !loading, restoringActionFocus {
                restoringActionFocus = false
                browserFocus.restore(model, search: model.actionReturnsToSearch)
            }
        }
        .onChange(of: showsHints) { if !$0 { showingShortcuts = false } }
    }

    // Keep the live glass visible under the section colors, including in Genie snapshots.
    private var sectionTone: Double {
        settings.preferences.fileDrawer.glass && !reduceTransparency ? 0.07 : 0.19
    }

    private var contents: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 15).frame(height: 56)
                .background(FileMintStyle.surface.opacity(sectionTone))
            Divider()
            navigation
                .padding(.horizontal, 10).frame(height: 39)
                .background(FileMintStyle.background.opacity(sectionTone))
            Divider()
            GeometryReader { frame in
                let narrow = frame.size.width < 440
                let placesOnly = narrow && model.placesVisible
                HStack(alignment: .top, spacing: 0) {
                    if model.placesVisible {
                        FileDrawerPlacesSidebar(model: model, favorites: model.favorites,
                            activePlace: model.activePlace, currentRoot: model.rootURL,
                            showsHints: showsHints, chinese: chinese,
                            didChoose: { if narrow && model.directory != nil { model.placesVisible = false } })
                            .padding(.horizontal, 9).padding(.top, 15).padding(.bottom, 8)
                            .frame(width: placesOnly ? frame.size.width : min(142, frame.size.width * 0.28))
                            .frame(maxHeight: .infinity, alignment: .topLeading)
                            .background(FileMintStyle.sidebar.opacity(sectionTone))
                            .disabled(model.busy || model.interacting)
                        if !placesOnly { Divider() }
                    }
                    if !placesOnly {
                        VStack(alignment: .leading, spacing: 8) {
                            if model.directory != nil {
                                browser
                            } else {
                                Spacer()
                                if model.placesVisible {
                                    Text(label("Choose a location in the sidebar", "从侧栏选择要浏览的位置"))
                                        .foregroundStyle(.secondary).frame(maxWidth: .infinity)
                                } else {
                                    Button(label("Show Locations", "显示位置"), action: model.togglePlaces)
                                        .frame(maxWidth: .infinity)
                                }
                                Spacer()
                            }
                        }
                        .padding(.horizontal, 14).padding(.bottom, 7)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(FileMintStyle.surface.opacity(sectionTone))
                    }
                }
                .onChange(of: model.directory) { url in
                    if narrow, url != nil { model.placesVisible = false }
                }
            }
            if model.directory == nil, !model.busy, let url = model.defaultLocationNeedingAccess {
                Button(label("Authorize Default Location…", "授权默认抽屉激活位置…"), action: model.authorizeDefaultLocation)
                    .disabled(model.interacting).help(url.path).accessibilityIdentifier("drawer.authorizeDefaultLocation")
                    .padding(.horizontal, 14).padding(.vertical, 6)
            }
            if let message = model.message {
                Text(message).font(.system(size: 12)).foregroundStyle(FileMintStyle.ink).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("drawer.feedback")
                    .padding(.horizontal, 14).padding(.vertical, 6)
            }
            Divider()
            footer
                .padding(.horizontal, 14).frame(minHeight: 44)
                .background(FileMintStyle.background.opacity(sectionTone))
        }
        .font(.system(size: 13))
        .foregroundStyle(FileMintStyle.ink)
        .controlSize(.regular)
        .disabled(model.pathMenu != nil)
        .accessibilityHidden(model.pathMenu != nil)
        .overlayPreferenceValue(FileDrawerPathAnchor.self) { anchor in
            if let anchor, let menu = model.pathMenu {
                GeometryReader { frame in
                    let top = min(frame[anchor].maxY + 3, max(4, frame.size.height - 170))
                    let width = max(1, min(frame.size.width - 16, 350))
                    ZStack(alignment: .topLeading) {
                        Color.clear.contentShape(Rectangle()).onTapGesture { model.closePathMenu(menu.id) }
                            .accessibilityHidden(true)
                        FileDrawerPathDropdown(model: model, menu: menu, availableHeight: max(100, frame.size.height - top - 8))
                            .id(menu.id)
                            .frame(width: width, alignment: .leading)
                            .offset(x: min(max(8, frame[anchor].minX), frame.size.width - width - 8), y: top)
                    }
                }
            }
        }
        .onChange(of: model.pathMenu?.id) { current in
            if current == nil { browserFocus.restore(model) }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "sidebar.right").font(.system(size: 17, weight: .medium))
                .foregroundStyle(palette.strong).accessibilityHidden(true)
            Text(label("File Drawer", "文件抽屉")).font(.system(size: 16, weight: .semibold)).lineLimit(1)
                .minimumScaleFactor(0.85).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 2)
            Menu {
                Button(FileDrawerCommand.newFile.hint(for: label("New File…", "新建文件…"), shown: showsHints), action: model.newFile)
                Button(FileDrawerCommand.newFolder.hint(for: label("New Folder…", "新建文件夹…"), shown: showsHints), action: model.newFolder)
            } label: {
                Label(label("New", "新建"), systemImage: "plus")
                    .font(.system(size: 12, weight: .medium)).padding(.leading, 6)
            }.menuStyle(.borderlessButton).fixedSize()
                .padding(.vertical, 4).padding(.trailing, 4)
                .background(FileMintStyle.background, in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(FileMintStyle.line, lineWidth: 0.7)
                    .allowsHitTesting(false))
                .disabled(model.directory == nil || model.busy || model.interacting)
                .accessibilityIdentifier("drawer.new")
            iconButton(model.pinned ? "pin.fill" : "pin", model.pinned ? label("Unpin", "取消固定") : label("Pin", "固定"),
                       id: "drawer.pin", command: .pin) { model.pinned.toggle() }
            iconButton("xmark", label("Close Drawer", "收起抽屉"), id: "drawer.close", command: .close, action: model.close)
        }
    }

    private var navigation: some View {
        HStack(spacing: 2) {
            iconButton("sidebar.left", model.placesVisible ? label("Hide Locations", "折叠位置") : label("Show Locations", "展开位置"),
                       id: "drawer.places.toggle", command: .togglePlaces, action: model.togglePlaces)
                .background(model.placesVisible ? palette.selection : .clear, in: RoundedRectangle(cornerRadius: 5))
                .disabled(model.interacting)
            iconButton("chevron.left", label("Back", "后退"), id: "drawer.back", command: .back, action: model.back)
                .disabled(!model.canBack)
            iconButton("chevron.right", label("Forward", "前进"), id: "drawer.forward", command: .forward, action: model.forward)
                .disabled(!model.canForward)
            iconButton("arrow.up", label("Parent Folder", "上一级"), id: "drawer.up", action: model.up)
                .disabled(!model.canUp)
            Rectangle().fill(FileMintStyle.line).frame(width: 0.7, height: 16).padding(.horizontal, 5)
            if let directory = model.directory {
                FileDrawerPathBar(model: model, directory: directory)
            } else {
                Spacer(minLength: 0)
            }
            iconButton("folder", label("Choose Folder…", "选择文件夹…"), id: "drawer.chooseFolder",
                       command: .chooseFolder, action: model.chooseFolder)
            if model.busy { ProgressView().controlSize(.small) }
            iconButton("arrow.clockwise", label("Refresh", "刷新"), id: "drawer.refresh", command: .refresh, action: model.refresh)
                .disabled(model.directory == nil)
        }.disabled(model.busy || model.interacting)
    }

    @ViewBuilder private var browser: some View {
        let entries = model.visibleEntries
        if let directory = model.directory {
            let name = directory.lastPathComponent.isEmpty ? directory.path : directory.lastPathComponent
            HStack(spacing: 8) {
                Image(nsImage: palette.folderGlyph).resizable().scaledToFit()
                    .frame(width: 29, height: 24).accessibilityHidden(true)
                Text(verbatim: name).font(.system(size: 18, weight: .semibold))
                    .lineLimit(1).truncationMode(.middle).help(name)
                    .accessibilityAddTraits(.isHeader).accessibilityIdentifier("drawer.directoryTitle")
                Spacer(minLength: 0)
            }.padding(.horizontal, 3).padding(.top, 12).padding(.bottom, 2)
        }
        HStack(spacing: 5) {
            HStack(spacing: 4) {
                iconButton("magnifyingglass", label("Find in Folder", "搜索当前文件夹"), id: "drawer.find", command: .find) {
                    browserFocus.focusSearch(in: model)
                }.keyboardShortcut("f", modifiers: .command).disabled(model.interacting)
                FileDrawerSearchField(model: model, focus: browserFocus,
                                      placeholder: label("Search this folder", "搜索当前文件夹"))
                    .frame(maxWidth: .infinity)
                if showsHints { keycap("⌘F").padding(.trailing, 6) }
            }.frame(height: 28)
                .background(FileMintStyle.background, in: RoundedRectangle(cornerRadius: 6))
                .overlay(FileDrawerSearchOutline(focus: browserFocus).allowsHitTesting(false).accessibilityHidden(true))
            Menu {
                Picker(label("Sort by", "排序方式"), selection: $model.sort) {
                    Text(label("Name", "名称")).tag(FileDrawerSort.name)
                    Text(label("Kind (extension)", "类型（扩展名）")).tag(FileDrawerSort.kind)
                    Text(label("Size", "大小")).tag(FileDrawerSort.size)
                    Text(label("Modified", "修改时间")).tag(FileDrawerSort.date)
                }.pickerStyle(.inline)
                Divider()
                Picker(label("Sort order", "排序顺序"), selection: $model.sortAscending) {
                    Text(label("Ascending", "升序")).tag(true)
                    Text(label("Descending", "降序")).tag(false)
                }.pickerStyle(.inline)
                Divider()
                Toggle(label("Folders First", "文件夹置顶"), isOn: $model.foldersFirst)
            } label: {
                Text(sortTitle + (model.sortAscending ? " ↑" : " ↓"))
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(FileMintStyle.muted)
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .accessibilityLabel(label("Sort by", "排序方式")).accessibilityIdentifier("drawer.sort")
            .help(label("Sort by", "排序方式"))
            Menu {
                Picker(label("View", "显示方式"),
                       selection: Binding(get: { model.viewMode }, set: { model.setViewMode($0) })) {
                    ForEach(FileDrawerViewMode.allCases, id: \.self) { mode in
                        Label(mode.command.hint(for: mode.command.title(chinese), shown: showsHints), systemImage: mode.symbol).tag(mode)
                    }
                }.pickerStyle(.inline)
            } label: { Image(systemName: model.viewMode.symbol).foregroundStyle(FileMintStyle.muted) }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .accessibilityLabel(label("View", "显示方式")).accessibilityIdentifier("drawer.view")
            .help(label("View", "显示方式"))
        }.disabled(model.interacting)
        ZStack {
            FileDrawerBrowser(model: model, entries: entries, resultsVersion: model.resultsVersion,
                              mode: model.viewMode, chinese: chinese, focus: browserFocus) {
                browserFocus.focusSearch(in: model)
            }
                .accessibilityIdentifier("drawer.files")
                .opacity(model.isSearching ? 0 : 1)
                .allowsHitTesting(!model.isSearching)
                .accessibilityHidden(model.isSearching)
            if model.isSearching {
                ProgressView().controlSize(.small)
            } else if entries.isEmpty && !model.busy {
                Text(model.query.isEmpty ? label("This folder is empty", "文件夹为空") : label("No matching items", "没有匹配的项目"))
                    .font(.callout).foregroundStyle(.secondary).allowsHitTesting(false)
            }
        }
        if let url = model.inlinePreviewURL {
            Divider()
            HStack {
                Text(url.lastPathComponent).font(.body.weight(.medium)).lineLimit(1).truncationMode(.middle)
                Spacer()
                iconButton("xmark.circle", label("Close Preview", "关闭预览"), id: "drawer.closePreview", action: model.closePreview)
            }
            FileDrawerPreview(url: url, grant: model.location?.grant)
                .id(url).frame(minHeight: 72, idealHeight: 150, maxHeight: 200)
                .accessibilityIdentifier("drawer.quickLook")
        }
        if model.selection.isEmpty && model.clipboardAvailable {
            Button(FileDrawerAction.paste.title(chinese), action: model.paste).disabled(model.busy)
        }
    }

    private var sortTitle: String {
        switch model.sort {
        case .name: label("Name", "名称")
        case .kind: label("Kind", "类型")
        case .size: label("Size", "大小")
        case .date: label("Modified", "修改时间")
        }
    }

    private var footer: some View {
        HStack(spacing: 5) {
            if model.directory != nil {
                Text(model.selection.isEmpty
                     ? label("\(model.visibleEntries.count) items", "\(model.visibleEntries.count) 项")
                     : label("\(model.selection.count) selected", "已选 \(model.selection.count) 项"))
                    .font(.system(size: 11)).foregroundStyle(FileMintStyle.muted).lineLimit(1)
            }
            Spacer(minLength: 1)
            if model.directory != nil {
                let title = label("Actions", "操作")
                Button(action: model.toggleActionPalette) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 5) {
                            Image(systemName: "list.bullet").accessibilityHidden(true)
                            Text(title)
                            if showsHints { keycap("⌘K") }
                        }.fixedSize()
                        Image(systemName: "ellipsis.circle").frame(width: 24)
                    }
                }
                .buttonStyle(.borderless).foregroundStyle(palette.strong)
                .disabled(model.busy || model.isSearching || model.interacting)
                .help(FileDrawerCommand.actions.hint(for: title, shown: showsHints)).accessibilityLabel(title)
                .accessibilityIdentifier("drawer.actions")
            }
            if showsHints {
                iconButton("keyboard", label("Keyboard Shortcuts", "快捷键用法"), id: "drawer.shortcuts") {
                    showingShortcuts = true
                }.disabled(model.interacting)
            }
            Toggle(label("Automatic Preview", "自动预览"),
                   isOn: Binding(get: { settings.preferences.fileDrawer.autoPreview }, set: { model.setAutoPreview($0) }))
                .toggleStyle(SmallSettingsSwitchStyle()).font(.system(size: 11)).accessibilityIdentifier("drawer.autoPreview")
        }
    }

    private func keycap(_ keys: String) -> some View {
        Text(keys).font(.system(size: 9, design: .monospaced)).foregroundStyle(FileMintStyle.muted)
            .padding(.horizontal, 3).padding(.vertical, 2)
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(FileMintStyle.line, lineWidth: 0.7))
            .accessibilityHidden(true)
    }

    private func iconButton(_ symbol: String, _ title: String, id: String, command: FileDrawerCommand? = nil,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 13, weight: .medium))
                .foregroundStyle(FileMintStyle.muted).frame(width: 26, height: 27).contentShape(Rectangle())
        }
            .buttonStyle(.borderless).accessibilityLabel(title)
            .help(command?.hint(for: title, shown: showsHints) ?? title).accessibilityIdentifier(id)
    }
}

private extension FileDrawerViewMode {
    var command: FileDrawerCommand {
        switch self { case .list: .listView; case .icons: .iconView; case .compact: .compactView }
    }
    var symbol: String {
        switch self { case .list: "list.bullet"; case .icons: "square.grid.2x2"; case .compact: "line.3.horizontal" }
    }
}

private struct FileDrawerPreview: NSViewRepresentable {
    let url: URL
    let grant: FileDrawerGrant?

    final class Coordinator {
        var grant: FileDrawerGrant?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        context.coordinator.grant = grant
        let container = NSView()
        if let preview = QLPreviewView(frame: .zero, style: .compact) {
            preview.shouldCloseWithWindow = false
            preview.autostarts = false
            preview.frame = container.bounds
            preview.autoresizingMask = [.width, .height]
            container.addSubview(preview)
            preview.previewItem = url as NSURL
        }
        return container
    }

    func updateNSView(_ view: NSView, context: Context) {}

    static func dismantleNSView(_ view: NSView, coordinator: Coordinator) {
        (view.subviews.first as? QLPreviewView)?.close()
        coordinator.grant = nil
    }
}

enum FileDrawerAction: Int, CaseIterable {
    case open, openWith, newFileInFolder, preview, rename, copyPaths, favorite, reveal, copy, cut, paste, copyTo, moveTo, trash, restore
    case newFolderHere, copyDirectoryPath, findInFolder, newFileHere

    var identifier: String { String(describing: self) }
    var command: FileDrawerCommand { self == .preview ? .togglePreview : .file(self) }
    var symbol: String {
        switch self {
        case .open: "arrow.up.forward.app"
        case .openWith: "square.and.arrow.up"
        case .newFileInFolder, .newFileHere: "doc.badge.plus"
        case .newFolderHere: "folder.badge.plus"
        case .preview: "eye"
        case .rename: "pencil"
        case .copy, .copyTo: "doc.on.doc"
        case .copyPaths, .copyDirectoryPath: "link"
        case .cut: "scissors"
        case .moveTo: "folder"
        case .favorite: "star"
        case .reveal, .findInFolder: "magnifyingglass"
        case .paste: "doc.on.clipboard"
        case .trash: "trash"
        case .restore: "arrow.uturn.backward"
        }
    }

    func title(_ chinese: Bool, selectionCount: Int? = nil, isFolder: Bool = false) -> String {
        let pair: (String, String) = switch self {
        case .open: ("Open", "打开")
        case .openWith: ("Open With…", "打开方式…")
        case .newFileInFolder: ("New File from Template Here…", "在此文件夹从模板新建…")
        case .preview: ("Preview", "预览")
        case .rename: ("Rename…", "重命名…")
        case .copyPaths:
            if let count = selectionCount, count > 1 { ("Copy \(count) Paths", "复制 \(count) 个路径") }
            else if selectionCount == 1 { isFolder ? ("Copy Folder Path", "复制文件夹路径") : ("Copy File Path", "复制文件路径") }
            else { ("Copy Paths", "复制路径") }
        case .favorite: ("Add to Favorite Locations", "添加到常用文件（夹）")
        case .reveal: ("Show in Finder", "在 Finder 中显示")
        case .copy: ("Copy Items", "拷贝项目")
        case .cut: ("Prepare to Move", "准备移动")
        case .paste: ("Paste Here", "粘贴到此处")
        case .copyTo: ("Copy to Folder…", "拷贝到文件夹…")
        case .moveTo: ("Move to Folder…", "移动到文件夹…")
        case .trash: ("Move to Trash…", "移到废纸篓…")
        case .restore: ("Put Back Last Trashed Items", "放回上次移到废纸篓的项目")
        case .newFolderHere: ("New Folder…", "新建文件夹…")
        case .copyDirectoryPath: ("Copy Current Folder Path", "复制当前目录路径")
        case .findInFolder: ("Find in Folder", "筛选当前目录")
        case .newFileHere: ("New File…", "新建文件…")
        }
        return chinese ? pair.1 : pair.0
    }

    @MainActor func enabled(_ model: FileDrawerModel) -> Bool {
        guard !model.busy, !model.isSearching, !model.interacting else { return false }
        switch self {
        case .newFolderHere, .copyDirectoryPath, .findInFolder, .newFileHere:
            return model.directory != nil && model.selection.isEmpty
        case .rename: return model.selection.count == 1
        case .open:
            guard model.selection.count == 1, let item = model.selectedEntries.first else { return false }
            return item.canEnterDirectory || (item.isRegular && !item.isLink && !item.isOffline)
        case .newFileInFolder:
            return model.selection.count == 1 && model.selectedEntries.first?.canEnterDirectory == true
        case .favorite, .reveal: return model.directory != nil
        case .preview: return model.selection.count == 1 && model.selectedEntries.first?.canPreview == true
        case .paste: return model.directory != nil && model.clipboardAvailable
        case .restore: return model.canRestore
        default: return !model.selection.isEmpty
        }
    }

    @MainActor func run(_ model: FileDrawerModel) {
        guard enabled(model) else { return }
        switch self {
        case .open: model.openSelection()
        case .openWith: model.requestOpenWith()
        case .newFileInFolder: model.newFileInSelectedFolder()
        case .preview: model.preview()
        case .rename: model.rename()
        case .copyPaths: model.copyPaths()
        case .favorite: model.favorite()
        case .reveal: model.reveal()
        case .copy: model.copySelection(move: false)
        case .cut: model.copySelection(move: true)
        case .paste: model.paste()
        case .copyTo: model.chooseDestination(move: false)
        case .moveTo: model.chooseDestination(move: true)
        case .trash: model.trash()
        case .restore: model.restore()
        case .newFolderHere: model.newFolder()
        case .copyDirectoryPath: model.copyDirectoryPath()
        case .newFileHere: model.newFile()
        case .findInFolder: break // The palette hands focus to the folder search after closing.
        }
    }
}
