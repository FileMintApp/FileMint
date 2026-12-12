import Foundation
import UniformTypeIdentifiers

public enum ProjectFolderError: Error, Equatable, Sendable {
    case invalidStructureName, invalidName, invalidPath, conflictingPaths, tooLarge, unavailableTemplate, wrongExtension
    case invalidPattern, invalidClient, missingClient
    case unsupportedParent, destinationChanged, occupied, stalePreview, cleanupRequired(String)

    public func message(_ language: AppLanguage) -> String {
        let zh = language.resolved() == .chinese
        switch self {
        case .invalidPattern:
            return zh ? "根目录名称须包含 {{project}}。路径变量仅支持 {{project}}、{{client}}、{{date}} 和 {{year}}。" :
                "Include {{project}} in the root name. Use only {{project}}, {{client}}, {{date}} and {{year}} in paths."
        case .missingClient: return zh ? "这套结构或起始文件使用了 {{client}}，请填写客户名称。" : "This structure or a starter uses {{client}}. Enter a client name."
        case .invalidClient: return zh ? "请检查客户名称，不能包含路径分隔符、控制字符或首尾空格，最多 255 字节。" : "Use up to 255 bytes for the client name without separators, controls or outer spaces."
        case .invalidStructureName: return zh ? "请填写目录模板名称，最多 255 个 UTF-8 字节，不能包含控制字符。" : "Enter a structure name up to 255 UTF-8 bytes without control characters."
        case .invalidName: return zh ? "请检查新文件夹名称。不能以点号开头，不能包含路径分隔符或使用应用包后缀，最多 255 个 UTF-8 字节。" : "Check the new folder name. Use up to 255 UTF-8 bytes without a leading period, path separators or a package extension."
        case .invalidPath: return zh ? "请使用相对路径。每层最多 255 字节，不能使用空名称、首尾空格、.. 或应用包目录。" : "Use relative paths with names up to 255 bytes. Avoid empty names, outer spaces, .. and package folders."
        case .conflictingPaths: return zh ? "路径重复，或同一路径既是文件又是文件夹。请检查大小写和父目录。" : "Check for repeated paths, inconsistent capitalization or a file used as a folder."
        case .tooLarge: return zh ? "最多保存 64 套结构。每套支持 1–128 个项目、12 层目录和 128 MiB 内容。" : "Save up to 64 structures. Each supports 1–128 items, 12 levels and 128 MiB of content."
        case .unavailableTemplate: return zh ? "起始文件的模板已停用或找不到。请在编辑中重新选择。" : "A starter template is disabled or missing. Edit the structure and choose another template."
        case .wrongExtension: return zh ? "起始文件的完整后缀必须和所选模板一致。" : "Match each starter filename to the full extension of its template."
        case .unsupportedParent: return zh ? "请选择可写的本地普通文件夹。请避开链接、应用包和云端占位目录。" : "Choose a writable local folder. Avoid links, packages and cloud placeholders."
        case .destinationChanged: return zh ? "目录或临时内容已变化。请重新选择位置并预览。" : "The folder or staged items changed. Choose the location and preview again."
        case .occupied: return zh ? "已存在同名项目。请更改项目名或选择其他位置。" : "That name is taken. Change the project name or choose another location."
        case .stalePreview: return zh ? "模板已变化。请重新预览。" : "A template changed. Preview again."
        case .cleanupRequired(let name): return zh ? "项目未创建。部分临时内容已保留，请在所选目录按 ⇧⌘. 检查 \(name)。" : "The project was not created. Press ⇧⌘. in the chosen folder and inspect \(name) for items that could not be removed safely."
        }
    }
}

/// Only structure and stable source IDs are saved. The root and destination
/// belong to a single creation, never to a reusable template.
public struct ProjectFolderTemplate: Identifiable, Codable, Equatable, Sendable {
    public struct Entry: Identifiable, Codable, Equatable, Sendable {
        public let id: UUID
        public var path: String
        public var templateID: String?

        public init(path: String, templateID: String? = nil) {
            id = UUID()
            self.path = path
            self.templateID = templateID
        }
    }

    public static let maximumTemplates = 64
    public static let maximumItems = 128
    public let id: UUID
    public var name: String
    public var entries: [Entry]
    /// Absence keeps even names containing double braces literal on upgrade.
    public var rootPattern: String?

    public init(name: String, entries: [Entry], rootPattern: String? = nil) {
        id = UUID()
        self.name = name
        self.entries = entries
        self.rootPattern = rootPattern
    }

    public func validate(templates: [FileTemplate]) throws {
        _ = try expanded(templates: templates)
        if let rootPattern {
            guard Self.validRootName(rootPattern) else {
                throw ProjectFolderError.invalidName
            }
            guard rootPattern.contains("{{project}}") else { throw ProjectFolderError.invalidPattern }
            _ = try Self.tokens(in: rootPattern)
            for entry in entries {
                _ = try Self.tokens(in: entry.path)
            }
        }
    }

    private static let pattern = try! NSRegularExpression(pattern: #"\{\{(project|client|date|year)\}\}|\{\{|\}\}"#)

    private static func tokens(in path: String) throws -> [NSTextCheckingResult] {
        let matches = pattern.matches(in: path, range: NSRange(path.startIndex..., in: path))
        guard !path.contains("{{{"), !path.contains("}}}"),
              matches.allSatisfy({ $0.range(at: 1).location != NSNotFound }) else {
            throw ProjectFolderError.invalidPattern
        }
        return matches
    }

    /// Resolve once from the original pattern. Values cannot introduce path
    /// separators, and braces in user input never become another substitution.
    func resolve(project: String, client: String, date: Date, templates: [FileTemplate]) throws -> (String, Self) {
        guard let rootPattern else { return (project, self) }
        try validate(templates: templates)
        guard Self.validComponent(project, directory: false) else { throw ProjectFolderError.invalidName }
        guard client.isEmpty || Self.validComponent(client, directory: false) else { throw ProjectFolderError.invalidClient }
        let day = TemplateRenderer.formattedDate(date), year = TemplateRenderer.year(date)
        func resolve(_ path: String) throws -> String {
            try TemplateRenderer.substitute(in: path as NSString, matches: Self.tokens(in: path)) { token in
                switch token {
                case "project": return project
                case "client":
                    guard !client.isEmpty else { throw ProjectFolderError.missingClient }
                    return client
                case "date": return day
                default: return year
                }
            }
        }
        let root = try resolve(rootPattern)
        var resolved = self
        resolved.rootPattern = nil
        for index in entries.indices {
            resolved.entries[index].path = try resolve(entries[index].path)
        }
        return (root, resolved)
    }

    static func validRootName(_ name: String) -> Bool {
        // A combining mark can join the period in the first Swift Character.
        name.utf8.first != 0x2E && validComponent(name, directory: true)
    }

    static func validComponent(_ name: String, directory: Bool) -> Bool {
        guard !name.isEmpty, name.utf8.count <= FilenamePolicy.maximumDefaultNameBytes,
              FilenamePolicy.sanitizedFileName(name).utf8.elementsEqual(name.utf8) else { return false }
        guard directory else { return true }
        let suffix = (name as NSString).pathExtension.lowercased()
        guard !suffix.isEmpty else { return true }
        return !["app", "appex", "bundle", "framework", "plugin", "pkg", "xpc", "kext"].contains(suffix)
            && UTType(filenameExtension: suffix)?.conforms(to: .package) != true
    }

    struct Item {
        let path: String
        let source: FileTemplate?
    }

    /// Implicit parents can also be specified once explicitly, in any order.
    /// Reject distinct spellings even if the current volume is case-sensitive.
    func expanded(templates: [FileTemplate]) throws -> [Item] {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              name.utf8.count <= 255, name.rangeOfCharacter(from: .controlCharacters) == nil else {
            throw ProjectFolderError.invalidStructureName
        }
        guard (1...Self.maximumItems).contains(entries.count) else { throw ProjectFolderError.tooLarge }
        guard Set(entries.map(\.id)).count == entries.count else { throw ProjectFolderError.conflictingPaths }
        let sources = Dictionary(grouping: templates, by: \.id)
        var items = [Item]()
        var byPath = [Data: Item]()
        var explicit = Set<Data>()
        for entry in entries {
            guard entry.path.utf8.count <= 12 * 256 else { throw ProjectFolderError.tooLarge }
            let components = entry.path.components(separatedBy: "/")
            guard components.count <= 12 else { throw ProjectFolderError.tooLarge }
            var path = ""
            for (index, component) in components.enumerated() {
                let leaf = index == components.count - 1
                let sourceID = leaf ? entry.templateID : nil
                guard Self.validComponent(component, directory: sourceID == nil) else { throw ProjectFolderError.invalidPath }
                path += (index == 0 ? "" : "/") + component
                let key = RenameNamePolicy.namespaceKey(path, caseSensitive: false)
                if leaf, !explicit.insert(key).inserted { throw ProjectFolderError.conflictingPaths }
                if let existing = byPath[key] {
                    guard existing.path.utf8.elementsEqual(path.utf8), sourceID == nil, existing.source == nil else {
                        throw ProjectFolderError.conflictingPaths
                    }
                    continue
                }
                var source: FileTemplate?
                if let sourceID {
                    guard let matches = sources[sourceID], matches.count == 1, let match = matches.first,
                          match.isEnabled else { throw ProjectFolderError.unavailableTemplate }
                    guard rootPattern == nil || (!match.fileExtension.contains("{{") && !match.fileExtension.contains("}}")),
                          FilenamePolicy.normalizedFileExtension(match.fileExtension) == match.fileExtension,
                          component.lowercased().hasSuffix("." + match.fileExtension.lowercased()),
                          match.document == nil || match.document?.kind.rawValue == match.fileExtension else {
                        throw ProjectFolderError.wrongExtension
                    }
                    source = match
                }
                guard items.count < Self.maximumItems else { throw ProjectFolderError.tooLarge }
                let item = Item(path: path, source: source)
                items.append(item)
                byPath[key] = item
            }
        }
        return items
    }
}

public extension FileMintPreferences {
    mutating func saveProjectTemplate(_ value: ProjectFolderTemplate) throws {
        try value.validate(templates: templates)
        if let index = projectTemplates.firstIndex(where: { $0.id == value.id }) {
            projectTemplates[index] = value
        } else {
            guard projectTemplates.count < ProjectFolderTemplate.maximumTemplates else { throw ProjectFolderError.tooLarge }
            projectTemplates.append(value)
        }
    }
}
