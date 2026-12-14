import AppKit
import FileMintCore
import SwiftUI
import UniformTypeIdentifiers

struct TypesPane: View {
    private enum Filter: String, CaseIterable {
        case all, enabled, disabled
        func title(chinese: Bool) -> String {
            switch self {
            case .all: chinese ? "全部模板" : "All Templates"
            case .enabled: chinese ? "已启用" : "Enabled"
            case .disabled: chinese ? "已停用" : "Disabled"
            }
        }

        var enabled: Bool? { self == .all ? nil : self == .enabled }
    }

    @Environment(\.finderMenuIconStyle) private var iconStyle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.fileMintPalette) private var palette
    @EnvironmentObject private var model: PreferencesModel
    @FocusState private var libraryFocused: Bool
    @FocusState private var searchFocused: Bool
    @State private var selection: String?
    @State private var filter = Filter.all
    @State private var group: String?
    @State private var query = ""
    @State private var showingProjects = false
    @State private var editor: TypeEditorDraft?
    @State private var preview: FileTemplate?
    @State private var exporting = false
    @State private var restoring = false
    @State private var removing = false
    @State private var draggedTemplateID: String?
    @State private var dropTargetID: String?
    private var dragAnimation: Animation? { reduceMotion ? nil : .easeInOut(duration: 0.18) }
    private var language: AppLanguage { model.preferences.language }
    private var chinese: Bool { language.resolved() == .chinese }
    private var selected: FileTemplate? { model.preferences.templates.first { $0.id == selection } }
    private var visibleTemplates: [FileTemplate] {
        model.preferences.libraryTemplates(query: query, group: group, enabled: filter.enabled)
    }

    init(selectionID: String? = nil) { _selection = State(initialValue: selectionID) }

    var body: some View {
        let templates = visibleTemplates
        let ids = templates.map(\.id)
        let groups = model.preferences.libraryGroupNames
        let defaultIDs = Set(TemplateCatalog.effectiveDefaultTemplateIDs(in: model.preferences.templates,
            defaults: model.preferences.defaultTemplateIDs).values)
        VStack(alignment: .leading, spacing: 0) {
            SettingsPageHeader(pane: .fileTypes, language: language) {
                Button { showingProjects = true } label: {
                    Label(chinese ? "项目目录" : "Project Folders", systemImage: "folder.badge.plus")
                }
                .disabled(!model.templateMutationAllowed)
                .accessibilityIdentifier("templates.projects")
                Button {
                    editor = TypeEditorDraft(reveal: model.preferences.revealAfterCreation)
                } label: {
                    Label(chinese ? "新建模板" : "New Template", systemImage: "plus")
                }
                .buttonStyle(MintButtonStyle(primary: true))
                .disabled(!model.templateMutationAllowed)
                .accessibilityIdentifier("templates.add")
            }
            if let recovery = model.templateRecoveryError {
                HStack {
                    Text(recovery).font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(model.text(.retry)) { Task { await model.recoverTemplateTransactions() } }
                }.padding(.bottom, 10)
            }
            GeometryReader { proxy in
                HStack(spacing: 0) {
                    library(templates, defaults: defaultIDs, groups: groups)
                        .frame(width: proxy.size.width * 0.47)
                    Rectangle().fill(FileMintStyle.line).frame(width: 0.7)
                    ScrollView {
                        if let selected {
                            inspector(selected, groupName: groups[selected.group] ?? selected.group)
                        } else {
                            Text(chinese ? "选择一个模板以查看详情" : "Select a template to see its details")
                                .foregroundStyle(FileMintStyle.muted).font(.system(size: 12))
                                .frame(maxWidth: .infinity, alignment: .leading).padding(20)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .clipShape(RoundedRectangle(cornerRadius: FileMintStyle.radius, style: .continuous))
                .mintContainer()
            }
        }
        .disabled(model.isMutatingTemplates)
        .overlay(alignment: .topTrailing) {
            if model.isValidatingPackage {
                Button(model.text(.cancel)) { model.cancelTemplatePackageValidation() }
                    .disabled(false).accessibilityIdentifier("templates.cancelValidation")
            }
        }
        .sheet(item: $model.packageReview) { review in TemplateImportReviewView(review: review).environmentObject(model) }
        .sheet(isPresented: $exporting) { TemplateExportSelectionView(selectedID: selection).environmentObject(model) }
        .sheet(item: $editor) { TypeEditor(draft: $0).environmentObject(model).fileMintTheme() }
        .sheet(isPresented: $showingProjects) { ProjectFoldersView().environmentObject(model).fileMintTheme() }
        .sheet(item: $preview) { template in
            VStack(alignment: .leading, spacing: 12) {
                Text(model.templateDisplayName(for: template)).font(.title2)
                if model.preferences.templatePreviewEnabled {
                    if template.filenameRule != nil {
                        FilenameExample(template: template, chinese: chinese)
                    }
                    TemplatePreviewView(template: template, assets: model.documentTemplates, language: language)
                }
                if template.filenameRule == nil {
                    Text(model.workflowText(.exampleContext)).font(.caption).foregroundStyle(FileMintStyle.muted)
                }
                HStack {
                    Spacer()
                    Button(model.text(.cancel)) { preview = nil }.keyboardShortcut(.cancelAction)
                }
            }.padding(24).frame(width: 640, height: 520).background(MintCanvas())
        }
        .onChange(of: model.preferences.templatePreviewEnabled) { enabled in if !enabled { preview = nil } }
        .alert(model.text(.restoreConfirm), isPresented: $restoring) {
            Button(model.text(.cancel), role: .cancel) {}
            Button(model.text(.restore)) { model.resetTemplates() }
        }
        .alert(model.text(.deleteTypeConfirm), isPresented: $removing) {
            Button(model.text(.cancel), role: .cancel) {}
            Button(model.text(.remove), role: .destructive) {
                if let selection { model.removeType(selection) }
            }
        }
        .onAppear { refreshSelection(in: ids) }
        .onChange(of: ids) { refreshSelection(in: $0) }
        .onChange(of: groups) { values in
            if let group, values[group] == nil { self.group = nil }
        }
    }

    private func refreshSelection(in ids: [String]) {
        if let selection, ids.contains(selection) { return }
        selection = ids.first
    }

    private func library(_ templates: [FileTemplate], defaults: Set<String>, groups: [String: String]) -> some View {
        let ids = templates.map(\.id)
        let pins = Set(model.preferences.pinnedTemplateIDs)
        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(palette.strong).accessibilityHidden(true)
                TextField(chinese ? "搜索名称或后缀" : "Search name or extension", text: $query)
                    .textFieldStyle(.plain).focused($searchFocused)
                    .accessibilityIdentifier("templates.search")
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain).accessibilityLabel(chinese ? "清除搜索" : "Clear search")
                }
            }.padding(.horizontal, 10).frame(height: 29)
                .background(FileMintStyle.background, in: RoundedRectangle(cornerRadius: 14.5, style: .continuous))
                .overlay(MintFieldOutline(focused: searchFocused, radius: 14.5))
                .padding(.horizontal, 12).padding(.top, 11)
            HStack {
                Picker(chinese ? "筛选模板" : "Filter Templates", selection: $filter) {
                    ForEach(Filter.allCases, id: \.self) { Text($0.title(chinese: chinese)).tag($0) }
                }.settingsMenu(width: nil).accessibilityIdentifier("templates.filter")
                Picker(chinese ? "分组" : "Group", selection: $group) {
                    Text(chinese ? "全部分组" : "All Groups").tag(String?.none)
                    ForEach(groups.keys.sorted(), id: \.self) { key in
                        Text(verbatim: groups[key] ?? key).tag(Optional(key))
                    }
                }.labelsHidden().pickerStyle(.menu).controlSize(.small).lineLimit(1)
                    .accessibilityIdentifier("templates.groupFilter")
                Spacer(minLength: 0)
                if model.isMutatingTemplates { ProgressView().controlSize(.small) }
                Text(templates.count.formatted()).font(.system(size: 10, design: .monospaced))
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(FileMintStyle.soft, in: Capsule())
            }.foregroundStyle(FileMintStyle.muted).padding(.horizontal, 13).frame(height: 39)
            Rectangle().fill(FileMintStyle.line).frame(height: 0.7)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 1) {
                        ForEach(templates) { template in
                            templateRow(template, groupName: groups[template.group] ?? template.group,
                                        isDefault: defaults.contains(template.id),
                                        ids: ids, pins: pins).id(template.id)
                        }
                    }.padding(5)
                    if templates.isEmpty {
                        Text(chinese ? "没有符合条件的模板" : "No matching templates")
                            .font(.system(size: 12)).foregroundStyle(FileMintStyle.muted).padding(18)
                    }
                }
                .focusable(!templates.isEmpty)
                .modifier(MintRowFocusEffect())
                .focused($libraryFocused)
                .accessibilityIdentifier("templates.library")
                .onMoveCommand { direction in
                    guard !templates.isEmpty, direction == .up || direction == .down else { return }
                    let current = templates.firstIndex { $0.id == selection } ?? 0
                    let next = min(templates.count - 1, max(0, current + (direction == .up ? -1 : 1)))
                    selection = templates[next].id
                    proxy.scrollTo(templates[next].id)
                }
                .onChange(of: ids) { visible in
                    if let id = selection, visible.contains(id) { proxy.scrollTo(id) }
                    else if let first = visible.first { proxy.scrollTo(first, anchor: .top) }
                }
            }
            Rectangle().fill(FileMintStyle.line).frame(height: 0.7)
            HStack {
                Text("\(model.enabledTemplates.count) \(model.text(.enabledTypes))")
                    .font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
                Spacer()
                manageMenu(ids: ids, pins: pins)
            }.padding(.horizontal, 13).frame(height: 35)
        }
    }

    private func manageMenu(ids: [String], pins: Set<String>) -> some View {
        let title = chinese ? "管理" : "Manage"
        let up = moveTarget(-1, ids: ids, pins: pins)
        let down = moveTarget(1, ids: ids, pins: pins)
        return Menu {
            Button(model.text(.moveUp)) { moveSelected(to: up) }.disabled(up == nil)
            Button(model.text(.moveDown)) { moveSelected(to: down) }.disabled(down == nil)
            Button(model.text(.makeDefaultTemplate)) {
                if let selected { model.setDefaultTemplate(selected) }
            }.disabled(selected.map { !$0.isEnabled || model.isDefaultTemplate($0) } ?? true)
            Button(model.text(.remove), role: .destructive) { removing = true }.disabled(selected == nil)
            Divider()
            Button(model.workflowText(.importPackage)) { model.importTemplatePackage() }
            Button(model.text(.importDocumentTemplate)) { model.importDocumentTemplate() }
            Button(model.workflowText(.exportPackage)) { exporting = true }
            Divider()
            Button(model.text(.resetBuiltIns)) { restoring = true }
        } label: {
            Label(title, systemImage: "ellipsis").font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
        }.menuStyle(.borderlessButton).fixedSize().disabled(!model.templateMutationAllowed)
            .accessibilityIdentifier("templates.manage")
    }

    private func moveTarget(_ offset: Int, ids: [String], pins: Set<String>) -> String? {
        guard let selection, let index = ids.firstIndex(of: selection), ids.indices.contains(index + offset),
              pins.contains(selection) == pins.contains(ids[index + offset]) else { return nil }
        return ids[index + offset]
    }

    private func moveSelected(to target: String?) {
        guard let selection, let target else { return }
        withAnimation(dragAnimation) { model.moveTemplate(selection, to: target) }
    }

    private func inspector(_ template: FileTemplate, groupName: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(template.document != nil ? (chinese ? "Office 文档模板" : "Office Document Template")
                : (chinese ? "文本模板" : "Text Template"))
                .font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
            Text(model.templateDisplayName(for: template))
                .font(.system(size: 21, weight: .semibold)).tracking(-0.4)
                .accessibilityAddTraits(.isHeader).padding(.top, 4).padding(.bottom, 15)
                .accessibilityIdentifier("templates.inspectorTitle")
            let pinned = model.preferences.pinnedTemplateIDs.contains(template.id)
            HStack {
                Label(groupName, systemImage: "folder").font(.caption).lineLimit(1)
                    .foregroundStyle(FileMintStyle.muted).help(groupName)
                Spacer()
                Button { model.toggleTemplatePin(template.id) } label: {
                    Label(pinned ? (chinese ? "取消置顶" : "Unpin") : (chinese ? "置顶" : "Pin"),
                          systemImage: pinned ? "pin.slash" : "pin")
                }.disabled(!template.isEnabled || !model.templateMutationAllowed)
                    .accessibilityIdentifier("templates.pin")
            }.padding(.bottom, 12)
            if model.preferences.templatePreviewEnabled {
                HStack {
                    Text(chinese ? "内容预览" : "Content Preview")
                        .font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
                    Spacer()
                    Button { preview = template } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 10))
                            .frame(width: 20, height: 20).contentShape(Rectangle())
                    }.buttonStyle(.plain).help(model.workflowText(.preview))
                        .accessibilityLabel(model.workflowText(.preview))
                        .accessibilityIdentifier("templates.fullPreview")
                }
                Group {
                    if template.document == nil {
                        Button { preview = template } label: { TemplatePaperPreview(template: template, language: language) }
                            .buttonStyle(.plain).accessibilityLabel(model.workflowText(.preview))
                    } else {
                        TemplatePreviewView(template: template, assets: model.documentTemplates, language: language)
                    }
                }
                .frame(height: 198)
                .background(FileMintStyle.background, in: RoundedRectangle(cornerRadius: 6))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(FileMintStyle.line, lineWidth: 0.7)
                    .allowsHitTesting(false))
                .accessibilityIdentifier("templates.inlinePreview")
                .padding(.bottom, 10)
            }
            inspectorRow(template.filenameRule == nil ? model.text(.defaultFileName) : (chinese ? "文件名规则" : "Filename Rule")) {
                Text(verbatim: template.suggestedFileName)
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled).lineLimit(2).truncationMode(.middle)
            }
            if template.filenameRule != nil {
                FilenameExample(template: template, chinese: chinese).padding(.bottom, 10)
            }
            Rectangle().fill(FileMintStyle.line).frame(height: 0.7)
            inspectorRow(chinese ? "Finder 菜单" : "Finder Menu") {
                CreationPlacementPicker(selection: model.templatePlacementBinding(for: template.id), language: language,
                    label: model.templateDisplayName(for: template) + " — " + model.text(.toolMenuPosition))
                    .disabled(!template.isEnabled).accessibilityIdentifier("templates.\(template.id).placement")
            }
            Rectangle().fill(FileMintStyle.line).frame(height: 0.7)
            let enabled = chinese ? "启用模板" : "Enable Template"
            inspectorRow(enabled) {
                Toggle(enabled, isOn: Binding(
                    get: { model.preferences.templates.first { $0.id == template.id }?.isEnabled ?? false },
                    set: { value in
                        guard model.templateMutationAllowed,
                              let index = model.preferences.templates.firstIndex(where: { $0.id == template.id }) else { return }
                        let previous = model.preferences
                        model.preferences.templates[index].isEnabled = value
                        if !model.save() { model.preferences = previous }
                    }
                )).labelsHidden().toggleStyle(SmallSettingsSwitchStyle())
                    .accessibilityIdentifier("templates.\(template.id).enabled")
            }
            if model.preferences.creationOpeningEnabled, let action = template.afterCreation {
                Rectangle().fill(FileMintStyle.line).frame(height: 0.7)
                inspectorRow(model.workflowText(.openingEnabled)) {
                    Text(model.workflowText(action.kind.textKey) + (action.application.map { " · " + $0.displayName } ?? ""))
                        .font(.system(size: 11)).multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Rectangle().fill(FileMintStyle.line).frame(height: 0.7)
            HStack(spacing: 7) {
                Button { editTemplate(template.id) } label: {
                    Label(chinese ? "编辑模板" : "Edit Template", systemImage: "pencil")
                }.buttonStyle(MintButtonStyle(primary: true))
                    .accessibilityIdentifier("templates.\(template.id).edit")
                Button {
                    editor = TypeEditorDraft(template, placement: model.preferences.templateMenuPlacement(for: template.id),
                                             asCopy: true, copySuffix: model.workflowText(.copySuffix))
                } label: {
                    Label(model.workflowText(.copy), systemImage: "square.on.square")
                }
            }.padding(.top, 12)
        }.padding(.horizontal, 20).padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func inspectorRow<C: View>(_ title: String, @ViewBuilder control: () -> C) -> some View {
        HStack(spacing: 10) {
            Text(title).font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
            Spacer(minLength: 0)
            control()
        }.frame(minHeight: 35)
    }

    private func editTemplate(_ id: String) {
        guard editor == nil, model.templateMutationAllowed,
              let template = model.preferences.templates.first(where: { $0.id == id }) else { return }
        selection = id
        editor = TypeEditorDraft(template, placement: model.preferences.templateMenuPlacement(for: id))
    }

    private func templateRow(_ template: FileTemplate, groupName: String, isDefault: Bool,
                             ids: [String], pins: Set<String>) -> some View {
        let name = model.templateDisplayName(for: template)
        let enabled = Filter.enabled.title(chinese: chinese)
        let disabled = Filter.disabled.title(chinese: chinese)
        let pinned = pins.contains(template.id)
        return TemplateLibraryRow(isSelected: selection == template.id, libraryFocused: libraryFocused) {
            Button {
                selection = template.id
                libraryFocused = true
            } label: {
                HStack(spacing: 10) {
                    templateIcon(template)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                        HStack(spacing: 6) {
                            Text(verbatim: "." + template.fileExtension).font(.system(size: 10, design: .monospaced))
                            Text(verbatim: groupName).font(.system(size: 10)).lineLimit(1)
                            if template.filenameRule != nil {
                                Image(systemName: "curlybraces").font(.system(size: 11))
                                    .help(chinese ? "使用文件名规则" : "Uses a filename rule")
                            }
                        }.foregroundStyle(FileMintStyle.muted)
                    }
                    Spacer(minLength: 4)
                    if pinned { Image(systemName: "pin.fill").font(.system(size: 10)).foregroundStyle(palette.strong) }
                    if isDefault {
                        Text(model.text(.defaultTemplate)).font(.system(size: 10)).foregroundStyle(FileMintStyle.muted)
                            .lineLimit(1)
                    }
                    if template.isEnabled {
                        Circle().fill(palette.accent).frame(width: 4, height: 4)
                    } else {
                        Text(disabled).font(.system(size: 10)).foregroundStyle(FileMintStyle.muted)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel([name, template.fileExtension, groupName, template.isEnabled ? enabled : disabled,
                pinned ? (chinese ? "已置顶" : "Pinned") : nil,
                template.filenameRule != nil ? (chinese ? "文件名规则" : "Filename Rule") : nil,
                isDefault ? model.text(.defaultTemplate) : nil].compactMap { $0 }.joined(separator: ", "))
            .accessibilityAddTraits(selection == template.id ? .isSelected : [])
            .accessibilityIdentifier("templates.\(template.id).select")
            .simultaneousGesture(TapGesture(count: 2).onEnded { editTemplate(template.id) })
        } reorder: {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 10)).foregroundStyle(FileMintStyle.muted)
                .frame(width: 16, height: 30).contentShape(Rectangle())
                .onDrag {
                    withAnimation(dragAnimation) { draggedTemplateID = template.id }
                    return NSItemProvider(object: template.id as NSString)
                }
                .help(model.text(.templateReorderHint)).accessibilityHidden(true)
        }
        .overlay(alignment: .top) {
            if isDropTarget(template.id, after: false, ids: ids, pins: pins) { SettingsInsertionIndicator().offset(y: -2) }
        }
        .overlay(alignment: .bottom) {
            if isDropTarget(template.id, after: true, ids: ids, pins: pins) { SettingsInsertionIndicator().offset(y: 2) }
        }
        .zIndex(dropTargetID == template.id ? 1 : 0)
        .onDrop(of: [UTType.plainText.identifier], isTargeted: Binding(
            get: { dropTargetID == template.id },
            set: { targeted in
                withAnimation(dragAnimation) {
                    if targeted { dropTargetID = template.id }
                    else if dropTargetID == template.id { dropTargetID = nil }
                }
            }
        )) { providers in dropTemplate(providers, on: template.id) }
    }

    @ViewBuilder private func templateIcon(_ template: FileTemplate) -> some View {
        if (template.customMenuIcon != nil || iconStyle == .systemMonochrome),
           let icon = FileToolAppearance.image(for: template, size: 24, style: iconStyle) {
            Image(nsImage: icon).renderingMode(iconStyle == .systemMonochrome ? .template : .original)
                .resizable().scaledToFit().frame(width: 28, height: 32).accessibilityHidden(true)
        } else {
            Image(nsImage: FileMintStyle.documentGlyph(template.fileExtension))
                .resizable().scaledToFit().frame(width: 29, height: 34).accessibilityHidden(true)
        }
    }

    private func isDropTarget(_ targetID: String, after: Bool, ids: [String], pins: Set<String>) -> Bool {
        guard dropTargetID == targetID, let draggedTemplateID,
              pins.contains(draggedTemplateID) == pins.contains(targetID),
              let source = ids.firstIndex(of: draggedTemplateID), let target = ids.firstIndex(of: targetID),
              source != target else { return false }
        return (source < target) == after
    }

    private func dropTemplate(_ providers: [NSItemProvider], on targetID: String) -> Bool {
        defer {
            withAnimation(dragAnimation) {
                draggedTemplateID = nil
                dropTargetID = nil
            }
        }
        guard let sourceID = draggedTemplateID,
              model.preferences.pinnedTemplateIDs.contains(sourceID) == model.preferences.pinnedTemplateIDs.contains(targetID),
              let provider = providers.first(where: { $0.canLoadObject(ofClass: NSString.self) }) else { return false }
        provider.loadObject(ofClass: NSString.self) { object, _ in
            guard object as? String == sourceID else { return }
            DispatchQueue.main.async {
                withAnimation(dragAnimation) {
                    model.moveTemplate(sourceID, to: targetID)
                }
            }
        }
        return true
    }
}
private struct TemplateLibraryRow<Title: View, Reorder: View>: View {
    @Environment(\.fileMintPalette) private var palette
    @State private var hovering = false
    let isSelected: Bool
    let libraryFocused: Bool
    @ViewBuilder var title: Title
    @ViewBuilder var reorder: Reorder

    var body: some View {
        HStack(spacing: 5) {
            title
            reorder.opacity(hovering ? 1 : 0).allowsHitTesting(hovering)
        }
        .padding(.leading, 9).padding(.trailing, 5)
        .foregroundStyle(isSelected ? palette.strong : FileMintStyle.ink)
        .background(isSelected ? palette.selection : hovering ? FileMintStyle.soft : Color.clear,
                    in: RoundedRectangle(cornerRadius: FileMintStyle.rowRadius, style: .continuous))
        .overlay(MintSelectionOutline(selected: isSelected, focused: isSelected && libraryFocused,
                                      radius: FileMintStyle.rowRadius))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }
}

private struct TemplatePaperPreview: View {
    @Environment(\.fileMintPalette) private var palette
    let template: FileTemplate
    let language: AppLanguage

    private var excerpt: String {
        do { return try TemplateRenderer.excerpt(template) }
        catch { return error.message(language) }
    }

    var body: some View {
        let sample = excerpt
        let lines = String(sample.prefix(840)).split(separator: "\n", maxSplits: 5, omittingEmptySubsequences: false).prefix(5)
        ZStack {
            Canvas { context, size in
                var dots = Path()
                for x in stride(from: 4.0, to: size.width, by: 7) {
                    for y in stride(from: 4.0, to: size.height, by: 7) {
                        dots.addEllipse(in: CGRect(x: x, y: y, width: 1.3, height: 1.3))
                    }
                }
                context.fill(dots, with: .color(palette.accent.opacity(0.21)))
            }.background(palette.selection.opacity(0.65))
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: template.fileExtension.uppercased()).font(.system(size: 8, weight: .semibold, design: .monospaced))
                    .tracking(0.8).foregroundStyle(Color(nsColor: FileMintStyle.srgbColor(0x536B59)))
                Rectangle().fill(Color(nsColor: FileMintStyle.srgbColor(0xC9D2C6))).frame(height: 0.7)
                if sample.isEmpty {
                    ForEach(0..<3) { index in
                        Rectangle().fill(Color(nsColor: FileMintStyle.srgbColor(0xC9D2C6)))
                            .frame(width: index == 2 ? 88 : 128, height: 0.7).padding(.top, 4)
                    }
                } else {
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        Text(verbatim: line.isEmpty ? " " : String(line))
                            .font(.system(size: 10, weight: line.hasPrefix("#") ? .semibold : .regular, design: .monospaced))
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16).padding(.vertical, 13).frame(width: 186, height: 117, alignment: .topLeading)
            .foregroundStyle(Color(nsColor: FileMintStyle.srgbColor(0x35453D)))
            .background(LinearGradient(colors: [Color(nsColor: FileMintStyle.srgbColor(0xFFFEFA)),
                Color(nsColor: FileMintStyle.srgbColor(0xF5F4ED))], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 2))
            .overlay(alignment: .topTrailing) {
                Path { fold in
                    fold.move(to: .zero); fold.addLine(to: CGPoint(x: 16, y: 16))
                    fold.addLine(to: CGPoint(x: 0, y: 16)); fold.closeSubpath()
                }.fill(Color(nsColor: FileMintStyle.srgbColor(0xC8D8C9))).frame(width: 16, height: 16)
            }
            .rotationEffect(.degrees(-5)).shadow(color: .black.opacity(0.17), radius: 5, x: -2, y: 5)
        }.accessibilityHidden(true)
    }
}

private struct FilenameExample: View {
    @Environment(\.fileMintPalette) private var palette
    let template: FileTemplate
    let chinese: Bool

    var body: some View {
        let example = template.filenameExample
        let context = (chinese ? "示例" : "Example") + " · 2026-01-01 UTC"
            + (example.sampleProject.map { (chinese ? " · 示例项目 " : " · Sample project ") + $0 } ?? "")
        VStack(alignment: .leading, spacing: 4) {
            Text(context).font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
            Text(verbatim: example.name).font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(palette.strong).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("template.filenameExample")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(palette.selection.opacity(0.6), in: RoundedRectangle(cornerRadius: 7))
    }
}

private struct TypeEditorDraft: Identifiable {
    let id = UUID()
    enum Mode { case new, edit(String), copy(String) }
    var mode: Mode = .new
    var original: FileTemplate?
    var templateID: String? { if case .edit(let id) = mode { return id }; return nil }
    var copySourceID: String? { if case .copy(let id) = mode { return id }; return nil }
    var copiedTemplate: FileTemplate? { copySourceID == nil ? nil : original }
    var action = TemplateCreationAction.basic(reveal: true)
    var application: CreationApplication?
    var name = ""
    var group = "Custom"
    var typedGroup: String?
    var suffix = ""
    var content = ""
    var suggestedFileName = ""
    var expandVariables = true
    var defaultProject = ""
    var containsVariables: Bool { suggestedFileName.contains("{{") || suggestedFileName.contains("}}") }
    var usesProject: Bool { expandVariables && suggestedFileName.contains("{{project}}") }
    var filenameRule: FilenameRule? {
        guard expandVariables && containsVariables else { return nil }
        return FilenameRule(defaultProject: usesProject ? defaultProject : nil)
    }
    var isDocument = false
    var customMenuIcon: MenuIconCustomization?
    var menuPlacement: CreationMenuPlacement = .submenu
    init(reveal: Bool = true) { action = .basic(reveal: reveal) }
    init(_ source: FileTemplate, placement: CreationMenuPlacement = .submenu, asCopy: Bool = false, copySuffix: String = "Copy") {
        let type = asCopy ? TemplateCatalog.copyDraft(source, copySuffix: copySuffix) : source
        mode = asCopy ? .copy(source.id) : .edit(source.id)
        original = type
        action = type.afterCreation ?? .basic(reveal: true)
        name = type.displayName
        group = type.group
        suffix = type.fileExtension
        suggestedFileName = type.suggestedFileName
        expandVariables = type.filenameRule != nil || !containsVariables
        defaultProject = type.filenameRule?.defaultProject ?? ""
        content = type.content
        isDocument = type.document != nil
        customMenuIcon = type.customMenuIcon
        menuPlacement = placement
    }

    mutating func insertVariable(_ token: String) {
        // Keep the complete typed suffix in place, including during a format change.
        let stem = FilenameRule.stem(suggestedFileName, fileExtension: suffix, replacing: original?.fileExtension)
        let separator = stem.last.map { $0.isLetter || $0.isNumber || $0 == "}" } == true ? "-" : ""
        suggestedFileName.insert(contentsOf: separator + token, at: suggestedFileName.index(suggestedFileName.startIndex, offsetBy: stem.count))
        expandVariables = true
    }
}

private struct TypeEditor: View {
    @EnvironmentObject private var model: PreferencesModel
    @Environment(\.dismiss) private var dismiss
    @State var draft: TypeEditorDraft
    @State private var error: String?
    @State private var isSaving = false
    @FocusState private var nameFocused: Bool
    private var chinese: Bool { model.preferences.language.resolved() == .chinese }

    private var heading: String {
        switch draft.mode {
        case .new: chinese ? "新建文本模板" : "New Text Template"
        case .edit: chinese ? "编辑模板" : "Edit Template"
        case .copy: chinese ? "复制模板" : "Copy Template"
        }
    }

    var body: some View {
        let preview = editorPreview
        VStack(alignment: .leading, spacing: 14) {
            Text(heading).font(.system(size: 18, weight: .semibold)).accessibilityAddTraits(.isHeader)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 7) {
                            Text(model.text(.displayName)).font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
                            TextField(model.text(.displayName), text: $draft.name).focused($nameFocused)
                        }
                        VStack(alignment: .leading, spacing: 7) {
                            Text(model.text(.extensionLabel)).font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
                            TextField(model.text(.extensionLabel), text: $draft.suffix).disabled(draft.isDocument)
                        }.frame(width: 106)
                    }
                    filenameFields(template: preview.template, message: preview.error)
                    Divider()
                    groupField
                    PreferenceRow(title: model.text(.toolMenuPosition)) {
                        CreationPlacementPicker(selection: $draft.menuPlacement, language: model.preferences.language,
                            label: model.text(.toolMenuPosition)).accessibilityIdentifier("templateEditor.placement")
                    }
                    HStack {
                        Text(chinese ? "菜单图标" : "Menu icon")
                        Spacer()
                        MenuIconControl(template: iconPreviewTemplate, customization: $draft.customMenuIcon,
                            language: model.preferences.language)
                    }
                    if model.preferences.creationOpeningEnabled {
                        Picker(model.workflowText(.openingEnabled), selection: Binding(
                            get: { draft.action.kind }, set: { draft.action = .init($0, application: draft.action.application, localApplicationID: draft.action.localApplicationID) })) {
                            ForEach(TemplateCreationAction.Kind.allCases, id: \.self) { kind in Text(model.workflowText(kind.textKey)).tag(kind) }
                        }
                        if draft.action.kind == .openWithApplication {
                            HStack {
                                VStack(alignment: .leading) {
                                    CreationApplicationLabel(
                                        name: draft.action.application?.displayName ?? model.workflowText(.selectedApp),
                                        application: selectedApplication)
                                    if draft.action.localApplicationID == nil { Text(model.workflowText(.unresolvedApp)).font(.caption).foregroundStyle(.secondary) }
                                }
                                Spacer()
                                Button(model.workflowText(.chooseApp)) {
                                    Task {
                                        do {
                                            if let app = try await model.chooseCreationApplication() {
                                                draft.application = app
                                                draft.action = .init(.openWithApplication, application: app.hint, localApplicationID: app.id)
                                            }
                                        } catch { self.error = error.localizedDescription }
                                    }
                                }
                            }
                        }
                    }
                    if draft.isDocument {
                        Text(model.text(.documentTemplateHint)).font(.callout).foregroundStyle(.secondary)
                    } else {
                        Text(model.text(.initialContent)).font(.callout)
                            .padding(.top, 2)
                        HStack(alignment: .top, spacing: 12) {
                            PlainTextEditor(text: $draft.content, label: model.text(.initialContent))
                                .frame(height: 145).clipShape(RoundedRectangle(cornerRadius: 7))
                            if model.preferences.templatePreviewEnabled, let template = preview.template {
                                TemplatePreviewView(template: template, assets: model.documentTemplates, language: model.preferences.language)
                                    .frame(height: 145)
                            }
                        }
                        Text(model.text(.customTypeHint)).font(.caption).foregroundStyle(.secondary)
                    }
                    if model.preferences.templatePreviewEnabled {
                        if draft.isDocument, let original = draft.original {
                            TemplatePreviewView(template: original, assets: model.documentTemplates, language: model.preferences.language)
                                .frame(height: 180)
                        }
                        if preview.template?.filenameRule == nil, preview.error == nil {
                            Text(model.workflowText(.exampleContext)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }.padding(1)
            }.frame(minHeight: 260, maxHeight: 440)
            if let error { Text(error).foregroundStyle(.red).font(.callout) }
            HStack {
                Spacer()
                Button(model.text(.cancel)) { dismiss() }.keyboardShortcut(.cancelAction).buttonStyle(MintButtonStyle())
                    .accessibilityIdentifier("templateEditor.cancel")
                Button(model.text(.save)) { Task { await save() } }.keyboardShortcut(.defaultAction).buttonStyle(MintButtonStyle(primary: true))
                    .disabled(!draft.action.isValid || preview.error != nil)
            }
        }.disabled(isSaving).padding(26).frame(width: model.preferences.templatePreviewEnabled && !draft.isDocument ? 680 : 470).background(MintCanvas())
            .onAppear { nameFocused = true; model.hasTemplateModalWork = true }
            .onDisappear { model.hasTemplateModalWork = false }
    }

    private var groupField: some View {
        let groups = model.preferences.libraryGroupNames
        let label = groups[draft.group] ?? FileMintStrings.templateGroupName(draft.group, language: model.preferences.language)
        return HStack {
            Text(chinese ? "分组" : "Group")
            TextField(chinese ? "输入分组名称" : "Enter a group name", text: Binding(
                get: { draft.typedGroup ?? label },
                set: { draft.typedGroup = $0 == label ? nil : $0 }
            )).accessibilityIdentifier("templateEditor.group")
            Menu(chinese ? "选择已有分组" : "Existing Groups") {
                ForEach(groups.keys.sorted(), id: \.self) { key in
                    Button(groups[key] ?? key) {
                        draft.group = key
                        draft.typedGroup = nil
                    }
                }
            }.fixedSize()
        }
    }

    private func filenameFields(template: FileTemplate?, message: String?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(model.text(.defaultFileName)).font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
            TextField(model.text(.defaultFileName), text: $draft.suggestedFileName,
                prompt: Text("Untitled.\(draft.suffix.isEmpty ? "txt" : draft.suffix)"))
                .font(.system(size: 13, design: .monospaced))
                .accessibilityIdentifier("templateEditor.filename")
                .onChange(of: draft.containsVariables) { if !$0 { draft.expandVariables = true } }
            HStack(spacing: 6) {
                Text(chinese ? "插入" : "Insert").foregroundStyle(FileMintStyle.muted)
                variableButton(chinese ? "日期" : "Date", token: "date")
                variableButton(chinese ? "年份" : "Year", token: "year")
                variableButton(chinese ? "项目" : "Project", token: "project")
                Spacer(minLength: 4)
                if draft.containsVariables {
                    Toggle(chinese ? "展开变量" : "Use variables", isOn: $draft.expandVariables)
                        .toggleStyle(.checkbox).accessibilityIdentifier("templateEditor.expandVariables")
                }
            }.font(.system(size: 12)).controlSize(.small)
            if draft.usesProject {
                let label = chinese ? "默认项目" : "Default project"
                HStack {
                    Text(label).font(.system(size: 12))
                    TextField(label, text: $draft.defaultProject,
                        prompt: Text(chinese ? "留空则在创建时填写" : "Leave blank to ask when creating"))
                        .accessibilityIdentifier("templateEditor.defaultProject")
                }
            }
            if let message {
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.callout).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("templateEditor.filenameError")
            } else if let template, template.filenameRule != nil {
                FilenameExample(template: template, chinese: chinese)
            }
        }
    }

    private func variableButton(_ title: String, token: String) -> some View {
        let variable = "{{" + token + "}}"
        return Button(title) { draft.insertVariable(variable) }
            .help(variable).accessibilityLabel((chinese ? "插入" : "Insert ") + title)
            .accessibilityIdentifier("templateEditor.insert." + token)
    }

    private var iconPreviewTemplate: FileTemplate {
        FileTemplate(id: draft.templateID ?? "preview", displayName: draft.name,
            suggestedFileName: draft.suggestedFileName, group: "Custom", content: "",
            rank: 0, fileExtension: draft.suffix)
    }

    private var selectedApplication: CreationApplication? {
        ([draft.application].compactMap { $0 } + model.preferences.creationApplications).first {
            $0.id == draft.action.localApplicationID && $0.hint == draft.action.application
        }
    }

    private var editorPreview: (template: FileTemplate?, error: String?) {
        do {
            // Validate the filename independently while the display name is still empty.
            let placeholder = draft.suffix.isEmpty && draft.suggestedFileName.isEmpty
            let template = try TemplateCatalog.customTemplate(name: "Preview", fileExtension: placeholder ? "txt" : draft.suffix,
                content: draft.content, id: "preview", in: [], suggestedFileName: draft.suggestedFileName,
                replacingFileExtension: draft.original?.fileExtension, filenameRule: draft.filenameRule)
            return (template, nil)
        } catch let issue as FilenameRuleError {
            return (nil, issue.message(model.preferences.language))
        } catch {
            return (nil, model.text(.invalidFileExtension))
        }
    }
    private func save() async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await model.saveType(name: draft.name, suffix: draft.suffix, content: draft.content, id: draft.templateID,
                suggestedFileName: draft.suggestedFileName, filenameRule: draft.filenameRule, customMenuIcon: draft.customMenuIcon,
                copy: draft.copiedTemplate, sourceID: draft.copySourceID, action: draft.action, application: draft.application,
                menuPlacement: draft.menuPlacement, group: draft.typedGroup ?? draft.group)
            if let error = model.lastError { self.error = error } else { dismiss() }
        } catch TemplateValidationError.duplicateExtension { error = model.text(.duplicateType) }
        catch TemplateValidationError.emptyName { error = model.text(.emptyTypeName) }
        catch TemplateValidationError.invalidExtension { self.error = model.text(.invalidFileExtension) }
        catch let issue as FilenameRuleError { self.error = issue.message(model.preferences.language) }
        catch is TemplateCreationActionError { self.error = model.workflowText(.applicationRequired) }
        catch { self.error = model.lastError ?? (error as? DocumentTemplateError).map { model.text($0.textKey) } ?? error.localizedDescription }
    }
}
