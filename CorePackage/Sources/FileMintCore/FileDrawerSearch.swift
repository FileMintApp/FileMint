import Foundation

private extension String {
    func foldedForDrawer(_ locale: Locale) -> String {
        folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: locale)
    }
}

extension FileDrawerEntry {
    func kindKey(locale: Locale) -> String {
        isDirectory ? "" : url.pathExtension.foldedForDrawer(locale)
    }

    func precedesByName(_ other: Self, ascending: Bool = true) -> Bool {
        let order = name.localizedStandardCompare(other.name)
        if order == .orderedSame { return name.utf8.lexicographicallyPrecedes(other.name.utf8) }
        return order == (ascending ? .orderedAscending : .orderedDescending)
    }
}

public struct FileDrawerSearchQuery: Sendable {
    public enum Filter: Equatable, Sendable {
        case file, folder, fileExtension(String)

        fileprivate init?(_ term: String) {
            switch term {
            case "kind:file", "类型:文件": self = .file
            case "kind:folder", "类型:文件夹": self = .folder
            default:
                guard let colon = term.firstIndex(of: ":"), ["ext", "扩展名"].contains(term[..<colon]) else { return nil }
                var suffix = term[term.index(after: colon)...]
                if suffix.first == "." { suffix = suffix.dropFirst() }
                guard Self.validExtension(suffix) else { return nil }
                self = .fileExtension(String(suffix))
            }
        }

        fileprivate static func validExtension(_ suffix: Substring) -> Bool {
            !suffix.isEmpty && !suffix.contains { $0.isWhitespace || ".:/".contains($0) }
        }

        public func token(chinese: Bool) -> String {
            switch self {
            case .file: chinese ? "类型:文件" : "kind:file"
            case .folder: chinese ? "类型:文件夹" : "kind:folder"
            case .fileExtension(let suffix): (chinese ? "扩展名:" : "ext:") + suffix
            }
        }
    }

    public private(set) var filters: [Filter] = []
    private var words: [String] = []
    fileprivate var foldedWords: [String] = []

    public init(_ query: String, locale: Locale = .current) {
        for term in query.split(whereSeparator: \.isWhitespace) {
            let folded = String(term).foldedForDrawer(locale)
            if let filter = Filter(folded) {
                filters.append(filter)
            } else {
                words.append(String(term))
                foldedWords.append(folded)
            }
        }
    }

    public func replacingFilters(with filter: Filter?, chinese: Bool) -> String {
        var terms = words
        if let filter { terms.append(filter.token(chinese: chinese)) }
        return terms.joined(separator: " ")
    }
}

public struct FileDrawerSearchResults: Sendable {
    public static let empty = Self(entries: [], positions: [:])
    public let entries: [FileDrawerEntry]
    private let positions: [URL: Int]

    fileprivate init(entries: [FileDrawerEntry], positions: [URL: Int]) {
        self.entries = entries
        self.positions = positions
    }

    public func index(of url: URL) -> Int? { positions[url] }
    public func entry(at url: URL) -> FileDrawerEntry? { positions[url].map { entries[$0] } }

    public func preceding(_ item: FileDrawerEntry) -> FileDrawerEntry? {
        guard let index = positions[item.url], index > 0, entries[index].isSameItem(as: item) else { return nil }
        return entries[index - 1]
    }
}

/// An in-memory snapshot of a single listing. Queries operate on prepared names
/// and retain the exact directory entries that the file-operation layer captured.
public struct FileDrawerSearchIndex: Sendable {
    private struct Row: Sendable {
        let entry: FileDrawerEntry
        let foldedName: String
        let kind: String
    }
    public let sort: FileDrawerSort
    public let ascending: Bool
    public let foldersFirst: Bool
    public let all: FileDrawerSearchResults
    public let suggestedExtensions: [String]
    private let rows: [Row]
    private let locale: Locale

    public init(_ entries: [FileDrawerEntry], sort: FileDrawerSort, ascending: Bool, foldersFirst: Bool = false) throws {
        let locale = Locale.current
        var counts: [String: Int] = [:]
        let rows = try entries.map { entry in
            try Task.checkCancellation()
            let kind = entry.kindKey(locale: locale)
            if entry.isRegular, kind.count <= 20, FileDrawerSearchQuery.Filter.validExtension(kind[...]) {
                counts[kind, default: 0] += 1
            }
            return Row(entry: entry, foldedName: entry.name.foldedForDrawer(locale), kind: kind)
        }
        // Bound the menu independently of the listing. Any other suffix can be typed.
        let suggestions = try counts.sorted { lhs, rhs in
            try Task.checkCancellation()
            return lhs.value == rhs.value ? lhs.key < rhs.key : lhs.value > rhs.value
        }.prefix(8).map(\.key)
        try self.init(rows: rows, sort: sort, ascending: ascending, foldersFirst: foldersFirst,
                      locale: locale, suggestedExtensions: suggestions)
    }

    private init(rows: [Row], sort: FileDrawerSort, ascending: Bool, foldersFirst: Bool,
                 locale: Locale, suggestedExtensions: [String]) throws {
        self.sort = sort
        self.ascending = ascending
        self.foldersFirst = foldersFirst
        self.locale = locale
        self.suggestedExtensions = suggestedExtensions
        self.rows = try rows.sorted { left, right in
            try Task.checkCancellation()
            let lhs = left.entry, rhs = right.entry
            if foldersFirst, lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory }
            switch sort {
            case .kind where left.kind != right.kind:
                return ascending ? left.kind < right.kind : left.kind > right.kind
            case .size where lhs.size != rhs.size:
                return ascending ? (lhs.size ?? -1) < (rhs.size ?? -1) : (lhs.size ?? -1) > (rhs.size ?? -1)
            case .date where lhs.modified != rhs.modified:
                return ascending ? (lhs.modified ?? .distantPast) < (rhs.modified ?? .distantPast)
                    : (lhs.modified ?? .distantPast) > (rhs.modified ?? .distantPast)
            default:
                return lhs.precedesByName(rhs, ascending: sort != .name || ascending)
            }
        }
        var entries: [FileDrawerEntry] = []
        var positions: [URL: Int] = [:]
        entries.reserveCapacity(rows.count)
        positions.reserveCapacity(rows.count)
        for (index, row) in self.rows.enumerated() {
            try Task.checkCancellation()
            entries.append(row.entry)
            positions[row.entry.url] = index
        }
        all = .init(entries: entries, positions: positions)
    }

    public func ordered(by sort: FileDrawerSort, ascending: Bool, foldersFirst: Bool? = nil) throws -> Self {
        let foldersFirst = foldersFirst ?? self.foldersFirst
        if sort == self.sort && ascending == self.ascending && foldersFirst == self.foldersFirst { return self }
        return try Self(rows: rows, sort: sort, ascending: ascending, foldersFirst: foldersFirst,
                        locale: locale, suggestedExtensions: suggestedExtensions)
    }

    public func matching(_ query: String) throws -> FileDrawerSearchResults {
        try Task.checkCancellation()
        let search = FileDrawerSearchQuery(query, locale: locale)
        guard !search.filters.isEmpty || !search.foldedWords.isEmpty else { return all }
        var matches: [FileDrawerEntry] = []
        var positions: [URL: Int] = [:]
        for row in rows {
            try Task.checkCancellation()
            let allowed = search.filters.allSatisfy { filter in
                switch filter {
                case .file: row.entry.isRegular
                case .folder: row.entry.isDirectory
                case .fileExtension(let suffix): row.entry.isRegular && row.kind == suffix
                }
            }
            if allowed && search.foldedWords.allSatisfy({ row.foldedName.contains($0) }) {
                positions[row.entry.url] = matches.count
                matches.append(row.entry)
            }
        }
        return .init(entries: matches, positions: positions)
    }

}
