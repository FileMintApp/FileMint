import Foundation

public extension TemplateCatalog {
    static func validPins(_ ids: [String], in templates: [FileTemplate]) -> [String] {
        var available = Set(templates.lazy.filter(\.isEnabled).map(\.id))
        return ids.filter { available.remove($0) != nil }
    }
}

public extension FileMintPreferences {
    /// A literal user group such as “写作” and the preset “Writing” can coexist.
    /// Keep the original preset key visible in that case, never merge the rows.
    var libraryGroupNames: [String: String] {
        let keys = Set(templates.map(\.group))
        return Dictionary(uniqueKeysWithValues: keys.map { key in
            let label = FileMintStrings.templateGroupName(key, language: language)
            return (key, keys.contains(label) ? key : label)
        })
    }

    /// Library filters never change enablement, Finder rank or suffix defaults.
    func libraryTemplates(query: String = "", group: String? = nil, enabled: Bool? = nil) -> [FileTemplate] {
        var matches = TemplateCatalog.sortedTemplates(from: templates).filter {
            (group == nil || $0.group == group) && (enabled == nil || $0.isEnabled == enabled)
        }
        if !query.isEmpty {
            let options = matches.map { template in
                let aliases = FileFormatCatalog.builtInOptions.first { $0.templateID == template.id }?.aliases ?? []
                return FileFormatOption(fileExtension: template.fileExtension, templateID: template.id,
                    aliases: aliases + [template.displayName,
                        FileMintStrings.templateDisplayName(for: template, language: .english),
                        FileMintStrings.templateDisplayName(for: template, language: .chinese)])
            }
            let matching = Set(FileFormatCatalog.matching(query, in: options).map(\.templateID))
            matches.removeAll { !matching.contains($0.id) }
        }
        let pinned = Set(pinnedTemplateIDs)
        let byID = Dictionary(matches.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return TemplateCatalog.validPins(pinnedTemplateIDs, in: matches).compactMap { byID[$0] }
            + matches.filter { !$0.isEnabled || !pinned.contains($0.id) }
    }

    mutating func togglePin(for id: String) {
        if pinnedTemplateIDs.contains(id) { pinnedTemplateIDs.removeAll { $0 == id } }
        else if templates.contains(where: { $0.id == id && $0.isEnabled }) { pinnedTemplateIDs.append(id) }
    }

    @discardableResult
    mutating func moveLibraryTemplate(_ source: String, to target: String) -> Bool {
        guard source != target else { return false }
        if let from = pinnedTemplateIDs.firstIndex(of: source) {
            guard let to = pinnedTemplateIDs.firstIndex(of: target) else { return false }
            pinnedTemplateIDs.remove(at: from)
            pinnedTemplateIDs.insert(source, at: to)
        } else {
            let sorted = TemplateCatalog.sortedTemplates(from: templates)
            guard !pinnedTemplateIDs.contains(target),
                  let from = sorted.firstIndex(where: { $0.id == source }),
                  let to = sorted.firstIndex(where: { $0.id == target }) else { return false }
            templates = TemplateCatalog.reorderedTemplates(sorted, moving: IndexSet(integer: from),
                                                          to: to + (from < to ? 1 : 0))
        }
        return true
    }
}
