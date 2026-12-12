import Foundation

public struct TemplateContext: Sendable {
    public var fileName: String
    public var createdAt: Date

    public init(fileName: String, createdAt: Date) {
        self.fileName = fileName
        self.createdAt = createdAt
    }
}

public enum TemplateRenderError: Error, LocalizedError, Sendable {
    case filenameTooLong, tooLarge

    public var errorDescription: String? { message(.english) }
    public func message(_ language: AppLanguage) -> String {
        switch self {
        case .filenameTooLong: return FilenameRuleError.tooLong.message(language)
        case .tooLarge:
            return language.resolved() == .chinese
                ? "展开后的内容超过 32 MiB，请缩短文件名或编辑模板内容。"
                : "Expanded content exceeds 32 MiB. Shorten the filename or edit the template."
        }
    }
}

public enum TemplateRenderer {
    public static let maximumBytes = 32 * 1024 * 1024
    private static let tokenPattern = try! NSRegularExpression(pattern: #"\{\{(fileName|date|isoDate|year)\}\}"#)

    private static let projectTokenPattern = try! NSRegularExpression(
        pattern: #"\{\{(fileName|date|isoDate|year|project|client)\}\}"#)

    static func renderProject(_ template: FileTemplate, context: TemplateContext,
                              project: String, client: String) throws -> String {
        if client.isEmpty, template.content.range(of: "{{client}}", options: .literal) != nil {
            throw ProjectFolderError.missingClient
        }
        return try expand(template.content, context: context, excerpt: false,
                          variables: ["project": project, "client": client])
    }

    public static func render(_ template: FileTemplate, context: TemplateContext) throws(TemplateRenderError) -> String {
        try expand(template.content, context: context, excerpt: false)
    }

    public static func excerpt(_ template: FileTemplate) throws(TemplateRenderError) -> String {
        let context = TemplateContext(fileName: template.exampleFileName, createdAt: CreationContentResolver.exampleDate)
        return try expand(template.content, context: context, excerpt: true)
    }

    /// Stop enumeration at the budget. Never construct an array of all matches
    /// or the full expanded text for a short inspector excerpt.
    private static func expand(_ content: String, context: TemplateContext, excerpt: Bool,
                               variables: [String: String] = [:]) throws(TemplateRenderError) -> String {
        guard context.fileName.utf8.count <= FilenamePolicy.maximumDefaultNameBytes else { throw .filenameTooLong }
        let limit = excerpt ? 4_096 : maximumBytes
        if content.utf8.count <= limit, !content.contains("{{") { return content }
        let source = content as NSString
        var output = "", consumed = 0, remaining = limit
        var replacements = variables
        func append(_ value: String) -> Bool {
            if value.utf8.count <= remaining {
                output.append(value)
                remaining -= value.utf8.count
                return true
            }
            if excerpt {
                for scalar in value.unicodeScalars {
                    guard scalar.utf8.count <= remaining else { break }
                    output.unicodeScalars.append(scalar)
                    remaining -= scalar.utf8.count
                }
            }
            return false
        }
        func literal(until end: Int) -> Bool {
            guard end > consumed else { return true }
            // A UTF-16 unit needs at least one UTF-8 byte. Bound any slice
            // before bridging a potentially large literal to Swift.
            let count = end - consumed
            var length = min(count, remaining)
            if length < count {
                guard excerpt, length > 0 else { return false }
                if (0xD800...0xDBFF).contains(source.character(at: consumed + length - 1)) { length -= 1 }
            }
            return append(source.substring(with: NSRange(location: consumed, length: length))) && length == count
        }
        var stopped = false
        let pattern = variables.isEmpty ? tokenPattern : projectTokenPattern
        pattern.enumerateMatches(in: content, range: NSRange(location: 0, length: source.length)) { match, _, stop in
            guard let match else { return }
            let token = source.substring(with: match.range(at: 1))
            if replacements[token] == nil {
                replacements[token] = switch token {
                case "fileName": context.fileName
                case "date": formattedDate(context.createdAt)
                case "isoDate": isoDate(context.createdAt)
                default: year(context.createdAt)
                }
            }
            guard literal(until: match.range.location), append(replacements[token]!) else {
                stopped = true
                stop.pointee = true
                return
            }
            consumed = NSMaxRange(match.range)
        }
        if stopped || !literal(until: source.length) {
            guard excerpt else { throw .tooLarge }
        }
        return output
    }

    static func substitute(in source: NSString, matches: [NSTextCheckingResult],
                           resolve: (String) throws -> String) rethrows -> String {
        let output = NSMutableString(capacity: source.length)
        var consumedLength = 0
        var replacements: [String: String] = [:]
        // Append from the original source so replacement text stays literal and
        // growing substitutions never repeatedly shift the rendered suffix.
        for match in matches {
            output.append(source.substring(with: NSRange(location: consumedLength,
                length: match.range.location - consumedLength)))
            let token = source.substring(with: match.range(at: 1))
            let replacement: String
            if let cached = replacements[token] { replacement = cached }
            else {
                replacement = try resolve(token)
                replacements[token] = replacement
            }
            output.append(replacement)
            consumedLength = NSMaxRange(match.range)
        }
        output.append(source.substring(from: consumedLength))
        return output as String
    }

    static func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private static func isoDate(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }

    static func year(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return String(calendar.component(.year, from: date))
    }
}
