import Foundation

/// Only effective rule parameters belong here. A preview, selection or name
/// list must never become part of the reusable library.
public struct BatchRenamePreset: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let name: String
    public let rules: [BatchRenameRule]
    public let order: BatchRenameOrder

    public init(id: UUID = UUID(), name: String, rules: [BatchRenameRule], order: BatchRenameOrder = .ascending) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.rules = rules
        self.order = order
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id && lhs.name.utf8.elementsEqual(rhs.name.utf8) && lhs.rules == rhs.rules && lhs.order == rhs.order
    }
}

public typealias BatchRenamePresetError = PresetStoreError

public struct BatchRenamePresetStore: Sendable {
    public static let maximumCount = 32
    public static let maximumBytes = 4 * 1024 * 1024
    public let file: URL

    public init(file: URL = FileMintStorage.directory.appendingPathComponent("batch-rename-presets.json")) {
        self.file = file
    }

    private func validate(_ presets: [BatchRenamePreset]) throws {
        guard presets.count <= Self.maximumCount else { throw BatchRenamePresetError.full }
        var ids = Set<UUID>(), names = Set<String>()
        for preset in presets {
            let name = preset.name
            guard (1...128).contains(name.utf8.count), name == name.trimmingCharacters(in: .whitespacesAndNewlines),
                  name.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil else {
                throw BatchRenamePresetError.invalidName
            }
            guard ids.insert(preset.id).inserted else { throw BatchRenamePresetError.unavailable }
            let key = name.folding(options: .caseInsensitive, locale: Locale(identifier: "en_US_POSIX"))
            guard names.insert(key).inserted else { throw BatchRenamePresetError.duplicateName }
            // Two is the smallest supported batch. Larger selections are checked at preview time.
            guard !preset.rules.isEmpty,
                  (try? BatchRenameRuleEngine.validate(preset.rules, rowCount: 2)) != nil else {
                throw BatchRenamePresetError.invalidRules
            }
        }
    }

    private var storage: PrivatePresetFile<BatchRenamePreset> {
        PrivatePresetFile(file: file, maximumBytes: Self.maximumBytes, validate: validate)
    }

    public func load() throws -> [BatchRenamePreset] { try storage.load() }

    public func save(_ presets: [BatchRenamePreset], replacing previous: [BatchRenamePreset]) throws {
        try storage.save(presets, replacing: previous)
    }
}
