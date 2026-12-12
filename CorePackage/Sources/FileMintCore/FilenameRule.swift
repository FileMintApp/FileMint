import Foundation

public enum FilenameRuleError: Error, LocalizedError, Equatable, Sendable {
    case missingProject, missingName, invalidToken, unsafeName, tooLong

    public var errorDescription: String? { message(.english) }

    public func message(_ language: AppLanguage) -> String {
        let chinese = language.resolved() == .chinese
        switch self {
        case .missingProject:
            return chinese ? "填写项目名称，或直接输入文件名。" : "Enter a project or type a filename."
        case .missingName:
            return chinese ? "请输入文件名或恢复规则。" : "Type a filename or use the rule."
        case .invalidToken:
            return chinese ? "请检查双花括号，仅支持 {{date}}、{{year}} 和 {{project}}。"
                : "Check the braces. Use only {{date}}, {{year}} or {{project}}."
        case .unsafeName:
            return chinese ? "文件名和项目名称不能包含 /、\\、冒号或控制字符。"
                : "Remove slashes, backslashes, colons and control characters from the name or project."
        case .tooLong:
            return chinese ? "文件名太长，请缩短名称、规则或项目名称。" : "Shorten the filename, pattern or project."
        }
    }
}

/// Presence opts a template into expansion. Older literal names can contain braces.
public struct FilenameRule: Codable, Equatable, Sendable {
    public var defaultProject: String?

    public init(defaultProject: String? = nil) {
        self.defaultProject = defaultProject
    }

    private static let tokens = try! NSRegularExpression(pattern: #"\{\{(date|year|project)\}\}|\{\{|\}\}"#)

    /// Remove only a recognized complete suffix. A dotted stem may end in a token.
    public static func stem(_ pattern: String, fileExtension: String, replacing previous: String?) -> String {
        let suffixes = [fileExtension, previous].compactMap { $0.flatMap(FilenamePolicy.normalizedFileExtension) }
        let matches = suffixes.filter { !$0.contains("{{") && !$0.contains("}}") && pattern.lowercased().hasSuffix("." + $0.lowercased()) }
        guard let suffix = matches.max(by: { $0.count < $1.count }) else { return pattern }
        return String(pattern.dropLast(suffix.count + 1))
    }

    static func checkedInput(_ value: String) throws -> String {
        guard value.utf8.count <= 1024 else { throw FilenameRuleError.tooLong }
        guard !value.unicodeScalars.contains(where: { forbidden.contains($0) }) else {
            throw FilenameRuleError.unsafeName
        }
        return value.trimmingCharacters(in: .whitespaces)
    }

    private static let forbidden = CharacterSet(charactersIn: "/:\\").union(.controlCharacters).union(.newlines)

    func example(_ pattern: String, fileExtension: String) throws -> (name: String, sampleProject: String?) {
        let sample = defaultProject == nil && pattern.contains("{{project}}") ? "FileMint" : nil
        func name(_ project: String?) throws -> String {
            try render(pattern, fileExtension: fileExtension, capturedAt: CreationContentResolver.exampleDate, project: project)
        }
        do { return (try name(sample), sample) }
        catch FilenameRuleError.tooLong where sample != nil {
            // A longer example must not prevent a valid one-character project.
            return (try name("X"), "X")
        }
    }

    func render(_ pattern: String, fileExtension: String, capturedAt: Date, project: String?) throws -> String {
        let source = try Self.checkedInput(pattern)
        guard !source.contains("{{{"), !source.contains("}}}"),
              !fileExtension.contains("{{"), !fileExtension.contains("}}"),
              source.lowercased().hasSuffix("." + fileExtension.lowercased()),
              FilenamePolicy.normalizedFileExtension(fileExtension) == fileExtension else {
            throw FilenameRuleError.invalidToken
        }
        let ns = source as NSString
        let matches = Self.tokens.matches(in: source, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty, matches.allSatisfy({ $0.range(at: 1).location != NSNotFound }) else {
            throw FilenameRuleError.invalidToken
        }
        // Only ranges in the source are visited, even if a project contains tokens.
        let result = try TemplateRenderer.substitute(in: ns, matches: matches) { token in
            switch token {
            case "date": return TemplateRenderer.formattedDate(capturedAt)
            case "year": return TemplateRenderer.year(capturedAt)
            default:
                let value = try Self.checkedInput(project ?? defaultProject ?? "")
                guard !value.isEmpty else { throw FilenameRuleError.missingProject }
                return value
            }
        }
        guard result.utf8.count <= FilenamePolicy.maximumDefaultNameBytes else { throw FilenameRuleError.tooLong }
        return FilenamePolicy.sanitizedFileName(result)
    }
}

extension FileTemplate {
    public var usesProject: Bool { filenameRule != nil && suggestedFileName.contains("{{project}}") }

    public func resolvedFileName(capturedAt: Date, project: String? = nil) throws -> String {
        guard let filenameRule else {
            guard suggestedFileName.utf8.count <= FilenamePolicy.maximumDefaultNameBytes else { throw FilenameRuleError.tooLong }
            return suggestedFileName
        }
        return try filenameRule.render(suggestedFileName, fileExtension: fileExtension,
                                       capturedAt: capturedAt, project: project)
    }

    public var filenameExample: (name: String, sampleProject: String?) {
        (try? filenameRule?.example(suggestedFileName, fileExtension: fileExtension)) ?? (suggestedFileName, nil)
    }

    public var exampleFileName: String { filenameExample.name }
}
