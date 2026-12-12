import AppKit
import FileMintCore
import SwiftUI

@MainActor
struct FileDrawerActionPalette: View {
    @ObservedObject var model: FileDrawerModel
    let session: FileDrawerActionSession
    let chinese: Bool
    let showsHints: Bool
    let availableHeight: CGFloat
    @Environment(\.fileMintPalette) private var palette
    @State private var query = ""
    @State private var highlighted: FileDrawerAction?

    private var pageID: UUID? { model.applicationList?.id ?? model.moveDestinationList?.id }
    private var folderName: String {
        let url = session.location.folder.url
        return url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent
    }

    private var scope: String {
        if model.moveDestinationList != nil { return model.text("Move \(session.items.count) Items", "移动 \(session.items.count) 项") }
        if model.applicationList != nil { return model.text("Open With", "打开方式") }
        if session.items.isEmpty { return model.text("Current Folder", "当前目录") }
        if session.items.count > 1 { return model.text("Multiple Selection", "多项选择") }
        return session.items[0].isDirectory ? model.text("Selected Folder", "已选文件夹") : model.text("Selected File", "已选文件")
    }

    private func title(for action: FileDrawerAction, chinese: Bool) -> String {
        action.title(chinese, selectionCount: session.items.count, isFolder: session.items.first?.isDirectory == true)
    }

    private var matches: [FileDrawerAction] {
        let first: [FileDrawerAction]
        if session.items.isEmpty { first = [.newFolderHere, .copyDirectoryPath, .findInFolder, .newFileHere] }
        else if session.items.count > 1 { first = [.copyPaths, .moveTo, .copyTo, .openWith, .collect] }
        else if session.items[0].isDirectory { first = [.open, .copyPaths, .newFileInFolder, .rename, .collect] }
        else { first = [.copyPaths, .rename, .preview, .open, .openWith, .collect] }
        let words = query.split(whereSeparator: \.isWhitespace)
        let actions = first + FileDrawerAction.allCases.filter { !first.contains($0) }
        return actions.filter { action in
            guard action.enabled(model) else { return false }
            let names = [title(for: action, chinese: false), title(for: action, chinese: true), action.searchAliases]
                .joined(separator: " ")
            return words.allSatisfy { names.localizedStandardContains(String($0)) }
        }
    }

    var body: some View {
        let title = session.items.first.flatMap { session.items.count == 1 ? $0.name : nil }
            ?? (session.items.isEmpty ? folderName : model.text("\(session.items.count) items selected", "已选 \(session.items.count) 项"))
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                if model.applicationList != nil {
                    Button(action: model.backFromApplications) { Image(systemName: "chevron.backward") }
                        .buttonStyle(.borderless).accessibilityLabel(model.text("Back to Actions", "返回操作"))
                        .accessibilityIdentifier("drawer.openWithBack")
                } else {
                    contextIcon
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(scope).font(.system(size: 11, weight: .medium)).foregroundStyle(FileMintStyle.muted)
                        .accessibilityIdentifier("drawer.actionScope")
                    Text(verbatim: title).lineLimit(1).truncationMode(.middle)
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(FileMintStyle.ink)
                        .accessibilityAddTraits(.isHeader).accessibilityIdentifier("drawer.actionTarget")
                }
                Spacer(minLength: 4)
                Button(action: model.closeActionPalette) { Image(systemName: "xmark.circle") }
                    .buttonStyle(.borderless).accessibilityLabel(model.text("Close Actions", "关闭操作面板"))
                    .disabled(model.writing)
            }.padding(.horizontal, 5)
            if let page = model.applicationList {
                FileDrawerApplicationPicker(model: model, page: page, availableHeight: availableHeight,
                                            showsHints: showsHints, focus: { focus($0, page: page.id) })
                    .id(page.id)
            } else if let page = model.moveDestinationList {
                FileDrawerMovePicker(model: model, page: page, source: folderName, items: session.items,
                                     availableHeight: availableHeight, showsHints: showsHints,
                                     focus: { focus($0, page: page.id) })
                    .id(page.id)
            } else {
                actionRows
            }
        }
        .padding(9)
        .font(.system(size: 13))
        .background {
            RoundedRectangle(cornerRadius: 11).fill(FileMintStyle.surface)
                .shadow(color: .black.opacity(0.20), radius: 9, y: 3)
        }
        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(FileMintStyle.line))
        .onExitCommand {
            guard !model.writing else { return }
            if model.applicationList != nil { model.backFromApplications() }
            else { model.closeActionPalette() }
        }
    }

    @ViewBuilder private var contextIcon: some View {
        Group {
            if session.items.count > 1 {
                Image(systemName: "square.stack").font(.system(size: 19)).foregroundStyle(palette.strong)
            } else if let item = session.items.first, !item.isDirectory {
                Image(nsImage: FileMintStyle.documentGlyph(item.url.pathExtension)).resizable().scaledToFit()
            } else {
                Image(nsImage: palette.folderGlyph).resizable().scaledToFit()
            }
        }.frame(width: 28, height: 26).accessibilityHidden(true)
    }

    @ViewBuilder private var actionRows: some View {
        let rows = matches
        let selected = highlighted ?? rows.first
        Group {
            QuickSearchInputField(text: Binding(get: { query }, set: { query = $0; highlighted = nil }),
                placeholder: model.text("Search actions", "搜索操作"), move: move, submit: submit,
                cancel: model.closeActionPalette, onCreate: { field in
                    field.setAccessibilityIdentifier("drawer.actionSearch")
                    field.setAccessibilityLabel(model.text("Search actions", "搜索操作"))
                }, onAttach: { focus($0, page: nil) })
                .frame(height: 28)
                .accessibilityIdentifier("drawer.actionSearch")
            if rows.isEmpty {
                Text(model.text("No matching actions", "没有匹配的操作"))
                    .foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 48)
                    .accessibilityIdentifier("drawer.noMatchingActions")
            } else {
                ScrollViewReader { reader in
                    ScrollView {
                        VStack(spacing: 2) {
                            ForEach(rows, id: \.self) { action in
                                Button { run(action) } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: action.symbol).frame(width: 20)
                                        Text(title(for: action, chinese: chinese)).lineLimit(1).truncationMode(.tail)
                                        Spacer(minLength: 2)
                                        if showsHints {
                                            Group {
                                                if selected == action { Text("↩") }
                                                else if let binding = FileDrawerCommand.bindings.first(where: {
                                                    $0.paletteAction == (action == .copyDirectoryPath ? .copyPaths : action)
                                                }) {
                                                    Text(binding.keys)
                                                }
                                            }.font(.system(size: 12)).foregroundStyle(.secondary).accessibilityHidden(true)
                                        }
                                    }
                                    .padding(.horizontal, 7).frame(minHeight: 31)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(MintSelectionRowStyle(selected: selected == action)).id(action)
                                .accessibilityAddTraits(selected == action ? .isSelected : [])
                                .accessibilityIdentifier("drawer.action." + action.identifier)
                            }
                        }
                    }
                    .onChange(of: selected) { if let action = $0 { reader.scrollTo(action) } }
                }
                .frame(height: min(CGFloat(rows.count) * 33 - 2, 260, max(32, availableHeight - 120)))
            }
            if showsHints {
                Divider()
                Text(rows.isEmpty ? model.text("Esc Back", "Esc 返回")
                     : model.text("↑↓ Select    ↩ Run    Esc Back", "↑↓ 选择　↩ 执行　Esc 返回"))
                    .font(.system(size: 11)).foregroundStyle(FileMintStyle.muted).lineLimit(1)
            }
        }
    }

    private func focus(_ field: NSSearchField, page: UUID?) {
        guard let window = field.window, window === model.window, model.actionPalette?.id == session.id,
              pageID == page else { return }
        window.makeFirstResponder(field)
        let id = session.id
        DispatchQueue.main.async { [weak field, weak model, weak window] in
            guard model?.actionPalette?.id == id,
                  (model?.applicationList?.id ?? model?.moveDestinationList?.id) == page,
                  let window, window.isKeyWindow, window.attachedSheet == nil,
                  let field, field.window === window, field.currentEditor() == nil else { return }
            window.makeFirstResponder(field)
        }
    }

    private func move(_ delta: Int) {
        let rows = matches
        guard !rows.isEmpty else { return }
        let index = highlighted.flatMap { rows.firstIndex(of: $0) } ?? 0
        highlighted = rows[min(rows.count - 1, max(0, index + delta))]
    }

    private func submit() {
        let rows = matches
        if let action = highlighted ?? rows.first, rows.contains(action) { run(action) }
    }

    private func run(_ action: FileDrawerAction) {
        model.performPaletteAction(action, session: session.id)
    }
}

private extension FileDrawerAction {
    var searchAliases: String {
        switch self {
        case .copyPaths: "拷贝路径 拷贝文件路径 复制路径 copy paths"
        case .copyDirectoryPath: "拷贝当前目录路径 复制目录路径 拷贝文件夹路径 复制路径 copy directory path"
        case .rename: "改名 rename"
        case .preview: "查看 quick look"
        case .moveTo: "移动到… 移至 归档 archive move"
        case .copyTo: "复制到 复制到文件夹 copy to"
        case .collect: "暂存 收集区 shelf collect stash"
        case .copy: "复制项目"
        case .cut: "剪切 cut"
        case .newFolderHere: "创建文件夹 新建目录 create directory"
        case .findInFolder: "搜索当前目录 查找 filter search"
        default: ""
        }
    }
}

@MainActor
private struct FileDrawerMovePicker: View {
    let model: FileDrawerModel
    let page: FileDrawerMoveDestinationList
    let source: String
    let items: [FileDrawerEntry]
    let availableHeight: CGFloat
    let showsHints: Bool
    let focus: (NSSearchField) -> Void
    @Environment(\.fileMintPalette) private var palette
    @State private var query = ""
    @State private var highlighted: Row?

    private enum Row: Hashable { case folder(URL), other }
    private var folders: [FileDrawerEntry] {
        let words = query.split(whereSeparator: \.isWhitespace)
        return page.folders.filter { folder in words.allSatisfy { folder.name.localizedStandardContains(String($0)) } }
    }
    private var selected: Row? {
        highlighted ?? folders.first.map { .folder($0.url) } ?? (query.isEmpty ? .other : nil)
    }

    var body: some View {
        let names = items.map(\.name).joined(separator: "、")
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: names).font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
                .lineLimit(1).truncationMode(.middle).help(names).accessibilityIdentifier("drawer.moveItems")
            if case let .folder(url) = selected, let folder = folders.first(where: { $0.url == url }) {
                Text(verbatim: "\(source) → \(folder.name)").font(.system(size: 12, weight: .semibold))
                    .lineLimit(1).truncationMode(.middle).accessibilityIdentifier("drawer.moveTarget")
            }
            QuickSearchInputField(text: Binding(get: { query }, set: { query = $0; highlighted = nil }),
                placeholder: model.text("Search destination folders", "搜索目标文件夹"), move: move, submit: submit,
                cancel: { if !model.writing { model.closeActionPalette() } }, onCreate: {
                    $0.setAccessibilityIdentifier("drawer.moveSearch")
                    $0.setAccessibilityLabel(model.text("Search destination folders", "搜索目标文件夹"))
                }, onAttach: focus)
                .frame(height: 28).accessibilityIdentifier("drawer.moveSearch")
            if !folders.isEmpty {
                ScrollViewReader { reader in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(folders) { folder in
                                row(folder.name, at: .folder(folder.url))
                                    .id(Row.folder(folder.url)).accessibilityIdentifier("drawer.moveCandidate")
                            }
                        }
                    }
                    .onChange(of: selected) { if let row = $0, row != .other { reader.scrollTo(row) } }
                }
                .frame(height: min(CGFloat(folders.count) * 33 - 2, 170, max(31, availableHeight - 210)))
            } else {
                Text(model.text("No matching folders here", "这里没有匹配的文件夹"))
                    .font(.callout).foregroundStyle(FileMintStyle.muted)
            }
            row(model.text("Choose Other Folder…", "选择其他文件夹…"), at: .other)
                .accessibilityIdentifier("drawer.moveOther")
            if let error = page.error {
                Text(verbatim: error).font(.callout).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("drawer.moveError")
            }
            if model.writing {
                ProgressView().controlSize(.small)
            } else {
                HStack {
                    Spacer()
                    Button(model.text("Cancel", "取消"), action: model.closeActionPalette)
                    Button(selected == .other ? model.text("Choose…", "选择…") : model.text("Move", "移动"), action: submit)
                        .disabled(selected == nil).accessibilityIdentifier("drawer.confirmMove")
                }.controlSize(.small)
            }
            if showsHints && !model.writing {
                Divider()
                Text(model.text("↑↓ Choose Folder    ↩ Confirm    Esc Cancel", "↑↓ 选目录　↩ 确认　Esc 取消"))
                    .font(.system(size: 11)).foregroundStyle(FileMintStyle.muted).lineLimit(1)
            }
        }
    }

    private func row(_ title: String, at row: Row) -> some View {
        Button { highlighted = row } label: {
            HStack(spacing: 8) {
                if row == .other {
                    Image(systemName: "folder").foregroundStyle(palette.strong).frame(width: 23)
                } else {
                    Image(nsImage: palette.folderGlyph).resizable().scaledToFit().frame(width: 23, height: 18)
                }
                Text(verbatim: title).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                if showsHints && row == selected {
                    Text("↩").font(.system(size: 12)).foregroundStyle(FileMintStyle.muted).accessibilityHidden(true)
                }
            }.padding(.horizontal, 7).frame(minHeight: 31).contentShape(Rectangle())
        }
        .buttonStyle(MintSelectionRowStyle(selected: row == selected))
        .accessibilityAddTraits(row == selected ? .isSelected : [])
        .disabled(model.busy)
    }

    private func move(_ delta: Int) {
        guard !model.busy else { return }
        let rows = folders.map { Row.folder($0.url) } + [.other]
        let current = selected.flatMap { rows.firstIndex(of: $0) } ?? -1
        highlighted = rows[max(0, min(current + delta, rows.count - 1))]
    }

    private func submit() {
        guard !model.busy else { return }
        if let event = NSApp.currentEvent, event.type == .keyDown, event.isARepeat { return }
        switch selected {
        case let .folder(url):
            if let folder = folders.first(where: { $0.url == url }) { model.confirmPaletteMove(to: folder, page: page.id) }
        case .other: model.confirmPaletteMove(to: nil, page: page.id)
        case nil: break
        }
    }
}
