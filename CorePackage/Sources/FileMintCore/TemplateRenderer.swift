import Foundation

public struct TemplateContext: Sendable {
    public var fileName: String
    public var createdAt: Date

    public init(fileName: String, createdAt: Date) {
        self.fileName = fileName
        self.createdAt = createdAt
    }
}

public enum TemplateRenderer {
    private static let tokenPattern = try! NSRegularExpression(pattern: #"\{\{(fileName|date|isoDate|year)\}\}"#)

    public static func render(_ template: FileTemplate, context: TemplateContext) -> String {
        guard template.content.contains("{{") else { return template.content }
        let source = template.content as NSString
        let matches = tokenPattern.matches(in: template.content, range: NSRange(location: 0, length: source.length))
        guard !matches.isEmpty else { return template.content }
        return substitute(in: source, matches: matches) { token in
            switch token {
            case "fileName": context.fileName
            case "date": formattedDate(context.createdAt)
            case "isoDate": isoDate(context.createdAt)
            default: year(context.createdAt)
            }
        }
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
