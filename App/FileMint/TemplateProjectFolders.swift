import AppKit
import FileMintCore
import SwiftUI

/// Keeps the native picker's session access until the last worker has stopped.
@MainActor
final class ProjectFolderSession: ObservableObject {
    @Published private(set) var parent: URL?
    @Published private(set) var preview: ProjectFolderPreview?
    @Published private(set) var created: URL?
    @Published private(set) var busy = false
    @Published var error: String?
    private var work: Task<Void, Never>?
    private var closing = false

    func select(_ url: URL) {
        guard !busy else { return }
        parent?.stopAccessingSecurityScopedResource()
        parent = url
        reset()
    }

    func reset() {
        preview = nil
        created = nil
        error = nil
    }

    func prepare(_ structure: ProjectFolderTemplate, root: String, client: String = "",
                 date: Date = Date(), model: PreferencesModel) {
        guard !busy, let parent else { return }
        reset()
        let templates = model.committedPreferences.templates
        let assets = model.documentTemplates
        run(model) {
            let plan = try await model.performProjectWork {
                try ProjectFolderPreview(structure: structure, rootName: root, parent: parent,
                                         templates: templates, assets: assets, capturedAt: date, client: client)
            }
            try Task.checkCancellation()
            self.preview = plan
        }
    }

    func create(model: PreferencesModel) {
        guard !busy, let preview else { return }
        let preferences = model.committedPreferences
        run(model) {
            self.created = try await model.performProjectWork {
                try preview.create(in: preferences)
            }
            self.preview = nil
        }
    }

    private func run(_ model: PreferencesModel, operation: @escaping @MainActor () async throws -> Void) {
        busy = true
        error = nil
        work = Task {
            defer {
                busy = false
                work = nil
                if closing { close() }
            }
            do { try await operation() }
            catch is CancellationError { reset() }
            catch {
                preview = nil
                self.error = Self.message(for: error, model: model)
            }
        }
    }

    static func message(for error: Error, model: PreferencesModel) -> String {
        let language = model.preferences.language
        if let issue = error as? ProjectFolderError { return issue.message(language) }
        if let issue = error as? DocumentTemplateError { return model.text(issue.textKey) }
        if let issue = error as? TemplateRenderError { return issue.message(language) }
        if error is TemplateTransactionError { return model.workflowText(.recoveryNeeded) }
        if let issue = CreationRecovery.issue(for: error) { return issue.message(language) }
        return ProjectFolderError.destinationChanged.message(language)
    }

    func cancel() { work?.cancel() }

    func close() {
        closing = true
        if busy { cancel(); return }
        parent?.stopAccessingSecurityScopedResource()
        parent = nil
        reset()
    }
}

struct ProjectFoldersView: View {
    @EnvironmentObject private var model: PreferencesModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.fileMintPalette) private var palette
    @StateObject private var session = ProjectFolderSession()
    @State private var selection: UUID?
    @State private var draft: ProjectFolderTemplate?
    @State private var rootName = ""
    @State private var client = ""
    @State private var projectDate = Date()
    @State private var deleting = false
    private var zh: Bool { model.preferences.language.resolved() == .chinese }
    private var structures: [ProjectFolderTemplate] { model.committedPreferences.projectTemplates }
    private var selected: ProjectFolderTemplate? { structures.first { $0.id == selection } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            MintPanelHeading(title: zh ? "项目目录" : "Project Folders",
                subtitle: zh ? "在新文件夹中创建目录和起始文件，已有内容保持不变。" :
                    "Create a new folder with subfolders and starter files. Existing items stay intact.",
                symbol: "folder.badge.plus")
            Group {
                if let draft {
                    ProjectStructureEditor(value: draft, error: $session.error,
                        cancel: { self.draft = nil; session.reset() }, save: save)
                        .id(draft.id)
                } else {
                    controls
                    if let preview = session.preview {
                        previewList(preview)
                    } else if let created = session.created {
                        VStack(alignment: .leading, spacing: 10) {
                            Label(zh ? "项目已创建" : "Project created", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(palette.strong).font(.headline)
                            Text(verbatim: created.path).textSelection(.enabled)
                        }.mintSurface().accessibilityIdentifier("project.created")
                        Spacer()
                    } else if let selected {
                        structureList(selected)
                    } else {
                        Text(zh ? "新建一套可重复使用的目录结构。" : "Add a reusable folder structure.")
                            .foregroundStyle(.secondary).mintSurface()
                        Spacer()
                    }
                }
            }.disabled(session.busy)
            if draft == nil, let error = session.error {
                Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("project.error")
            }
            if draft == nil { footer }
        }
        .padding(24).frame(width: 670, height: 535)
        .background(FileMintStyle.background).buttonStyle(MintButtonStyle())
        .interactiveDismissDisabled()
        .onAppear {
            model.hasTemplateModalWork = true
            selection = structures.first?.id
            if structures.isEmpty { addStructure() }
        }
        .onDisappear { session.close(); model.hasTemplateModalWork = false }
        .onChange(of: selection) { _ in
            session.reset()
            client = ""
            projectDate = Date()
        }
        .alert(zh ? "移除这套目录模板？" : "Remove this structure?", isPresented: $deleting) {
            Button(model.text(.cancel), role: .cancel) {}
            Button(model.text(.remove), role: .destructive) {
                guard let selected else { return }
                do {
                    try model.updateProjectTemplate(selected, deleting: true)
                    selection = structures.first?.id
                    session.reset()
                } catch { session.error = model.lastError ?? ProjectFolderSession.message(for: error, model: model) }
            }
        } message: {
            Text(verbatim: (selected?.name ?? "") + "\n\n" + (zh
                ? "已创建的文件和文件夹不会被删除。" : "Created files and folders will remain on disk."))
        }
    }

    private func input<Value>(_ field: Binding<Value>) -> Binding<Value> {
        Binding(get: { field.wrappedValue }, set: { value in
            guard !session.busy else { return }
            session.reset()
            field.wrappedValue = value
        })
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                if !structures.isEmpty {
                    Picker(zh ? "目录模板" : "Structure", selection: $selection) {
                        ForEach(structures) { Text(verbatim: $0.name).tag(Optional($0.id)) }
                    }.controlSize(.small).lineLimit(1).accessibilityIdentifier("project.structure")
                }
                Button(zh ? "新建结构" : "New Structure", action: addStructure)
                    .disabled(structures.count >= ProjectFolderTemplate.maximumTemplates)
                Button(zh ? "编辑" : "Edit") { session.reset(); draft = selected }.disabled(selected == nil)
                Button(model.text(.remove), role: .destructive) { deleting = true }.disabled(selected == nil)
            }
            if let selected {
                HStack {
                    let title = selected.rootPattern == nil ? (zh ? "新文件夹名称" : "New folder name")
                        : (zh ? "项目名称" : "Project name")
                    Text(title)
                    TextField(zh ? "例如 海岸手记" : "e.g. Coastal Journal", text: input($rootName))
                        .accessibilityLabel(title).accessibilityIdentifier("project.name")
                    if selected.rootPattern != nil {
                        DatePicker(zh ? "日期 (UTC)" : "Date (UTC)", selection: input($projectDate),
                                   displayedComponents: .date)
                            .environment(\.timeZone, TimeZone(secondsFromGMT: 0)!)
                            .fixedSize().accessibilityIdentifier("project.date")
                    }
                }
                if let pattern = selected.rootPattern {
                    HStack {
                        Text(zh ? "客户名称" : "Client")
                        TextField(zh ? "使用 {{client}} 时填写" : "Required for {{client}}", text: input($client))
                            .accessibilityLabel(zh ? "客户名称" : "Client name")
                            .accessibilityIdentifier("project.client")
                        Text(verbatim: pattern).font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                            .frame(maxWidth: 250, alignment: .trailing).help(pattern)
                    }
                }
                HStack {
                    Image(systemName: "folder").foregroundStyle(palette.strong).accessibilityHidden(true)
                    Text(verbatim: session.parent?.path ?? (zh ? "选择保存位置" : "Choose a destination"))
                        .lineLimit(1).truncationMode(.middle).help(session.parent?.path ?? "")
                    Spacer()
                    Button(zh ? "选择位置…" : "Choose Location…", action: chooseParent)
                        .accessibilityIdentifier("project.choose")
                }
            }
        }.mintSurface()
    }

    private func structureList(_ value: ProjectFolderTemplate) -> some View {
        let templates = model.enabledTemplates
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
                ForEach(value.entries) { entry in
                    let template = templates.first { $0.id == entry.templateID }
                    itemRow(entry.path, source: template, missing: entry.templateID != nil && template == nil)
                }
            }.padding(4)
        }
    }

    private func previewList(_ preview: ProjectFolderPreview) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(zh ? "确认创建内容" : "Review before creating").font(.headline)
                Spacer()
                let count = preview.items.count
                let summary = zh ? "\(count) 项" : (count == 1 ? "1 item" : "\(count) items")
                Text(summary + " · " + ByteCountFormatter.string(fromByteCount: Int64(preview.byteCount), countStyle: .file))
                    .font(.callout).foregroundStyle(.secondary)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: preview.parent.appendingPathComponent(preview.rootName).path)
                        .textSelection(.enabled).font(.callout).foregroundStyle(palette.strong)
                    ForEach(preview.items) { item in
                        if preview.structure.rootPattern != nil, let excerpt = item.textExcerpt {
                            DisclosureGroup {
                                Text(verbatim: excerpt.isEmpty ? (zh ? "空文件" : "Empty file") : excerpt)
                                    .font(.system(size: 12, design: .monospaced)).textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading).padding(8)
                                    .background(FileMintStyle.sidebar, in: RoundedRectangle(cornerRadius: 6))
                            } label: {
                                itemRow(item.path, source: item.source)
                            }
                            .accessibilityIdentifier("project.previewText")
                        } else {
                            itemRow(item.path, source: item.source)
                        }
                    }
                }.padding(4)
            }
        }.accessibilityIdentifier("project.previewTree")
    }

    private func itemRow(_ path: String, source: FileTemplate?, missing: Bool = false) -> some View {
        HStack {
            Image(systemName: missing ? "exclamationmark.triangle" : (source == nil ? "folder" : "doc"))
                .frame(width: 18).foregroundStyle(missing ? Color.orange : palette.strong)
            Text(verbatim: path).font(.system(size: 12, design: .monospaced)).textSelection(.enabled)
            Spacer()
            if let source { Text(model.templateDisplayName(for: source)).foregroundStyle(.secondary) }
            if missing { Text(zh ? "请重新选择模板" : "Choose another template").foregroundStyle(.orange) }
        }
    }

    private var footer: some View {
        HStack {
            if session.busy {
                ProgressView().controlSize(.small)
                Text(session.preview == nil ? (zh ? "正在准备预览…" : "Preparing preview…")
                    : (zh ? "正在创建项目…" : "Creating project…"))
                Spacer()
                Button(model.text(.cancel)) { session.cancel() }.keyboardShortcut(.cancelAction)
            } else {
                Button(zh ? "关闭" : "Close") { dismiss() }.keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("project.close")
                Spacer()
                if session.preview != nil {
                    Button(zh ? "返回" : "Back") { session.reset() }
                    Button(zh ? "创建项目" : "Create Project") {
                        guard let preview = session.preview, preview.structure == selected,
                              preview.projectName.utf8.elementsEqual(rootName.utf8),
                              preview.structure.rootPattern == nil ||
                                (preview.client.utf8.elementsEqual(client.utf8) && preview.capturedAt == projectDate)
                        else { session.reset(); return }
                        session.create(model: model)
                    }
                        .keyboardShortcut(.return, modifiers: .command)
                        .buttonStyle(MintButtonStyle(primary: true)).accessibilityIdentifier("project.create")
                } else if let selected, session.created == nil {
                    Button(zh ? "预览" : "Preview") {
                        session.prepare(selected, root: rootName, client: client,
                                        date: selected.rootPattern == nil ? Date() : projectDate, model: model)
                    }
                        .keyboardShortcut(.defaultAction).buttonStyle(MintButtonStyle(primary: true))
                        .disabled(session.parent == nil || rootName.isEmpty).accessibilityIdentifier("project.preview")
                }
            }
        }
    }

    private func chooseParent() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = false
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = false
        panel.message = zh ? "选择新项目的上层文件夹。仅本次使用，不保存授权。" :
            "Select the parent folder for this project. Access is temporary."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        session.select(url)
    }

    private func addStructure() {
        session.reset()
        var entries: [ProjectFolderTemplate.Entry] = [.init(path: zh ? "资料" : "Assets")]
        if model.enabledTemplates.contains(where: { $0.id == "markdown" && $0.fileExtension == "md" }) {
            entries.append(.init(path: "README.md", templateID: "markdown"))
        }
        draft = .init(name: "", entries: entries)
    }

    private func save(_ value: ProjectFolderTemplate) {
        do {
            try model.updateProjectTemplate(value)
            draft = nil
            selection = value.id
            session.reset()
        } catch let issue as ProjectFolderError { session.error = issue.message(model.preferences.language) }
        catch { session.error = model.lastError ?? ProjectFolderSession.message(for: error, model: model) }
    }
}

private struct ProjectStructureEditor: View {
    @EnvironmentObject private var model: PreferencesModel
    @State var value: ProjectFolderTemplate
    @State private var lastPattern = "{{project}}"
    @Binding var error: String?
    let cancel: () -> Void
    let save: (ProjectFolderTemplate) -> Void
    private var zh: Bool { model.preferences.language.resolved() == .chinese }

    var body: some View {
        let sources = model.enabledTemplates
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text(zh ? "目录模板名称" : "Structure name")
                TextField(zh ? "例如 采风项目" : "e.g. Field trip", text: $value.name)
                    .accessibilityLabel(zh ? "目录模板名称" : "Structure name")
                    .accessibilityIdentifier("project.structureName")
            }
            Toggle(zh ? "使用项目变量" : "Use project variables", isOn: Binding(
                get: { value.rootPattern != nil },
                set: { enabled in
                    if let previous = value.rootPattern { lastPattern = previous }
                    value.rootPattern = enabled ? lastPattern : nil
                }))
                .toggleStyle(.checkbox).accessibilityIdentifier("project.variables")
            if value.rootPattern != nil {
                HStack {
                    Text(zh ? "根目录名称" : "Root folder name")
                    TextField("{{project}}", text: Binding(get: { value.rootPattern ?? "" }, set: { value.rootPattern = $0 }))
                        .accessibilityLabel(zh ? "根目录名称" : "Root folder name")
                        .accessibilityIdentifier("project.pattern")
                }
                Text(zh ? "根目录名称须含 {{project}}。相对路径和起始文本可使用 {{project}}、{{client}}、{{date}}、{{year}}。Office 文档只替换路径。" :
                     "Include {{project}} in the root name. Paths and starter text accept {{project}}, {{client}}, {{date}} and {{year}}. Office contents stay intact.")
                    .font(.callout).foregroundStyle(FileMintStyle.muted).fixedSize(horizontal: false, vertical: true)
            }
            Text(zh ? "每行填写相对路径，例如「笔记/简报.md」。文件名须带后缀，文件夹末尾不加斜杠。缺少的父目录会自动创建。" :
                "Use relative paths like Notes/Brief.md. Include file extensions and omit trailing slashes on folders. Parent folders are added automatically.")
                .font(.callout).foregroundStyle(FileMintStyle.muted).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Text(zh ? "相对路径" : "Relative path").frame(maxWidth: .infinity, alignment: .leading)
                Text(zh ? "起始模板" : "Starter template").frame(width: 205, alignment: .leading)
                Color.clear.frame(width: 28, height: 1)
            }.font(.caption).foregroundStyle(FileMintStyle.muted).padding(.horizontal, 4)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach($value.entries) { $entry in
                            HStack(spacing: 10) {
                                TextField(zh ? "相对路径" : "Relative path", text: $entry.path)
                                    .font(.system(size: 12, design: .monospaced))
                                    .accessibilityIdentifier("project.path")
                                Picker(zh ? "起始模板" : "Starter template", selection: $entry.templateID) {
                                    Text(zh ? "文件夹" : "Folder").tag(String?.none)
                                    if let id = entry.templateID, !sources.contains(where: { $0.id == id }) {
                                        Text(zh ? "模板不可用" : "Unavailable template").tag(Optional(id))
                                    }
                                    ForEach(sources) { template in
                                        Text(model.templateDisplayName(for: template) + " (." + template.fileExtension + ")")
                                            .tag(Optional(template.id))
                                    }
                                }.labelsHidden().pickerStyle(.menu).controlSize(.small).tint(.primary)
                                    .frame(width: 205, alignment: .leading).accessibilityIdentifier("project.source")
                                let id = entry.id
                                Button { value.entries.removeAll { $0.id == id } } label: {
                                    Image(systemName: "minus.circle")
                                }.frame(width: 28)
                                    .accessibilityLabel((zh ? "移除此行 " : "Remove row ") + entry.path)
                            }.id(entry.id)
                        }
                    }.padding(4)
                }
                .onChange(of: value.entries.count) { _ in
                    if let last = value.entries.last, last.path.isEmpty { proxy.scrollTo(last.id) }
                }
            }
            if let error {
                Label(error, systemImage: "exclamationmark.triangle").font(.callout).foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("project.error")
            }
            HStack {
                Button {
                    value.entries.append(.init(path: ""))
                } label: { Label(zh ? "添加一行" : "Add Row", systemImage: "plus") }
                    .disabled(value.entries.count >= ProjectFolderTemplate.maximumItems)
                    .accessibilityIdentifier("project.addRow")
                Spacer()
                Button(model.text(.cancel), action: cancel).keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("project.cancelEdit")
                Button(model.text(.save)) { save(value) }.keyboardShortcut(.defaultAction)
                    .buttonStyle(MintButtonStyle(primary: true))
                    .disabled(value.entries.isEmpty || value.name.isEmpty)
                    .accessibilityIdentifier("project.save")
            }
        }.onChange(of: value) { _ in error = nil }
    }
}
