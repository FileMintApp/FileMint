import Foundation

public struct ImageExportPreset: Codable, Equatable, Identifiable, Sendable {
    private enum Recipe: Codable, Equatable, Sendable {
        case compress(quality: Double)
        case limitedJPEG(JPEGSizeLimit)
        case convert(format: ImageOutputFormat, quality: Double?)
        case resize(format: ImageOutputFormat, quality: Double?, edges: [Int])
    }

    public let name: String
    public var id: String { name.folding(options: .caseInsensitive, locale: Locale(identifier: "en_US_POSIX")) }
    private let recipe: Recipe

    public init(name: String, tool: ResourceTool, options: ImageJobOptions) throws {
        try options.validate(for: tool)
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let quality = options.format.isLossy ? options.quality : nil
        switch tool {
        case .compress:
            recipe = options.jpegLimit.map(Recipe.limitedJPEG) ?? .compress(quality: options.quality)
        case .convert:
            recipe = .convert(format: options.format, quality: quality)
        case .resize:
            recipe = .resize(format: options.format, quality: quality, edges: options.resizeEdges)
        default: throw ResourceError.invalidOptions
        }
    }

    public var options: ImageJobOptions {
        var value = ImageJobOptions()
        switch recipe {
        case .compress(let quality): value.quality = quality
        case .limitedJPEG(let limit): value.jpegLimit = limit
        case .convert(let format, let quality):
            value.format = format
            if let quality { value.quality = quality }
        case .resize(let format, let quality, let edges):
            value.format = format
            if let quality { value.quality = quality }
            value.resizeEdges = edges
        }
        return value
    }
}

public struct ImageExportPresetStore: Sendable {
    private let tool: ResourceTool
    public let file: URL

    public init(tool: ResourceTool, directory: URL = FileMintStorage.directory) {
        self.tool = tool
        file = directory.appendingPathComponent("image-" + tool.rawValue + "-presets.json")
    }

    private var storage: PrivatePresetFile<ImageExportPreset> {
        PrivatePresetFile(file: file, maximumBytes: 64 * 1024) { presets in
            guard tool.isImageExport else { throw PresetStoreError.unavailable }
            guard presets.count <= 32 else { throw PresetStoreError.full }
            var names = Set<String>()
            for preset in presets {
                guard (1...128).contains(preset.name.utf8.count),
                      preset.name.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil else {
                    throw PresetStoreError.invalidName
                }
                guard names.insert(preset.id).inserted else { throw PresetStoreError.duplicateName }
                let options = preset.options
                guard options.quality >= 0.1,
                      try ImageExportPreset(name: preset.name, tool: tool, options: options) == preset else {
                    throw PresetStoreError.unavailable
                }
            }
        }
    }

    public func load() throws -> [ImageExportPreset] { try storage.load() }

    public func save(_ presets: [ImageExportPreset], replacing previous: [ImageExportPreset]) throws {
        try storage.save(presets, replacing: previous)
    }
}
