import Foundation

public enum ResourceTool: String, Codable, CaseIterable, Identifiable, Sendable {
    case convert, compress, resize, icons, stitch, ocr, removeMetadata
    public var id: String { rawValue }
    public var symbol: String {
        switch self {
        case .convert: "arrow.triangle.2.circlepath"
        case .compress: "arrow.down.right.and.arrow.up.left"
        case .resize: "arrow.up.left.and.arrow.down.right"
        case .icons: "app.dashed"
        case .stitch: "rectangle.split.2x1"
        case .ocr: "text.viewfinder"
        case .removeMetadata: "checkmark.shield"
        }
    }
    public func title(_ language: AppLanguage) -> String {
        let pair: (String, String) = switch self {
        case .convert: ("Convert Image…", "转换图片格式…")
        case .compress: ("Compress Image…", "压缩图片…")
        case .resize: ("Resize Image…", "调整图片尺寸…")
        case .icons: ("Generate Icons…", "生成图标…")
        case .stitch: ("Stitch Images…", "拼接图片…")
        case .ocr: ("Extract Text…", "提取图片文字…")
        case .removeMetadata: ("Remove Private Metadata…", "移除隐私元数据…")
        }
        return language.resolved() == .chinese ? pair.1 : pair.0
    }

    public func summary(_ language: AppLanguage) -> String {
        let pair: (String, String) = switch self {
        case .convert: ("JPEG, PNG, HEIC and TIFF", "JPEG、PNG、HEIC、TIFF")
        case .compress: ("Ready for sending and sharing", "让图片更适合发送与分享")
        case .resize: ("Export one or more sizes per image", "每张图可一次导出多个尺寸")
        case .icons: ("ICNS, ICO and PNG size sets", "ICNS、ICO 与多尺寸 PNG")
        case .stitch: ("Turn several images into one", "把一组图片，拼成一张")
        case .ocr: ("Read editable text from images", "从图片中读出可编辑文字")
        case .removeMetadata: ("Create clean copies; keep originals", "生成已清理副本，保留原图")
        }
        return language.resolved() == .chinese ? pair.1 : pair.0
    }
}

public struct ResourceToolsPreferences: Codable, Equatable, Sendable {
    public var isEnabled = false
    public var enabledTools = Set(ResourceTool.allCases)
    public init() {}
    private enum CodingKeys: CodingKey { case isEnabled, enabledTools }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = (try? values.decode(Bool.self, forKey: .isEnabled)) ?? false
        if let saved = try? values.decode([String].self, forKey: .enabledTools) {
            enabledTools = Set(saved.compactMap(ResourceTool.init(rawValue:)))
        }
    }
}

public enum ResourceToolsPolicy {
    public static let maximumItems = 100
    public static let maximumInputBytes = 64 * 1024 * 1024
    public static let maximumSourcePixels = 64_000_000
    public static let maximumWorkingPixels = 16_000_000
    public static let maximumDimension = 16_384
    public static let inputExtensions: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "bmp", "gif"]
    public static let metadataExtensions: Set<String> = ["jpg", "jpeg", "png", "heic", "tif", "tiff"]

    public static func extensions(for tool: ResourceTool) -> Set<String> {
        tool == .removeMetadata ? metadataExtensions : inputExtensions
    }

    /// Name-only eligibility is intentionally cheap; the worker validates bytes.
    public static func allowsAppSelection(_ selection: [URL], tool: ResourceTool) -> Bool {
        (1...maximumItems).contains(selection.count) && (tool != .stitch || selection.count > 1) &&
            Set(selection.map { $0.standardizedFileURL }).count == selection.count &&
            selection.allSatisfy { $0.isFileURL && !$0.hasDirectoryPath && extensions(for: tool).contains($0.pathExtension.lowercased()) }
    }

    public static func availableTools(selection: [URL], isItemMenu: Bool,
                                      preferences: FileMintPreferences) -> [ResourceTool] {
        guard isItemMenu, preferences.resourceTools.isEnabled,
              (1...maximumItems).contains(selection.count),
              Set(selection.map { $0.standardizedFileURL }).count == selection.count,
              selection.allSatisfy({ $0.isFileURL && !$0.hasDirectoryPath &&
                  inputExtensions.contains($0.pathExtension.lowercased()) &&
                  FolderScope.contains($0, in: preferences.finderFolderURLs) }) else { return [] }
        return ResourceTool.allCases.filter { tool in
            preferences.resourceTools.enabledTools.contains(tool) &&
                (tool != .stitch || selection.count > 1) &&
                selection.allSatisfy { url in extensions(for: tool).contains(url.pathExtension.lowercased()) }
        }
    }

    public static func resizeStem(_ original: String, edge: Int) -> String {
        let tag = "-\(edge)px"
        var stem = original
        while stem.utf8.count + tag.utf8.count > 180 { stem.removeLast() }
        return (stem.isEmpty ? "Image" : stem) + tag
    }

    public static func outputName(stem: String, suffix: String, number: Int = 1) -> String {
        // Leave room for the generated suffix and filesystem UTF-8 name limit.
        var stem = stem
        while stem.utf8.count > 180 { stem.removeLast() }
        let tail = number == 1 ? "" : " \(number)"
        return "\(stem.isEmpty ? "Image" : stem)\(tail).\(suffix)"
    }
}

public enum ResourceError: String, Error, Sendable {
    case sizeLimitUnreachable
    case invalidSelection, unsupportedImage, multipleFrames, sourceChanged, destinationChanged, inputTooLarge
    case dimensionsTooLarge, invalidOptions, unsupportedOutput, encodingFailed, accessDenied
    case noText, textTooLarge, disabled, failed, privateMetadataRemains
    case metadataTooLarge, metadataFormatUnavailable, unsupportedVolume, incompleteOutput
}

public enum ImageOutputFormat: String, Codable, CaseIterable, Identifiable, Sendable {
    case jpeg, png, heic, tiff, icns, ico, pngSet
    public var id: String { rawValue }
    public var identifier: String {
        switch self {
        case .jpeg: "public.jpeg"
        case .png, .pngSet: "public.png"
        case .heic: "public.heic"
        case .tiff: "public.tiff"
        case .icns: "com.apple.icns"
        case .ico: "com.microsoft.ico"
        }
    }
    public var suffix: String { self == .jpeg ? "jpg" : rawValue }
    public var isLossy: Bool { self == .jpeg || self == .heic }
    public static let conversions: [Self] = [.jpeg, .png, .heic, .tiff]
    public static let icons: [Self] = [.icns, .ico, .pngSet]
    public var iconSizes: [Int] {
        self == .ico ? [16, 32, 48, 64, 128, 256] : [16, 32, 64, 128, 256, 512, 1024]
    }
}

public struct JPEGSizeLimit: Equatable, Codable, Sendable {
    public var kilobytes: Int
    public var minimumQuality: Int
    public var longestEdge: Int?

    public init(kilobytes: Int = 500, minimumQuality: Int = 40, longestEdge: Int? = nil) {
        self.kilobytes = kilobytes
        self.minimumQuality = minimumQuality
        self.longestEdge = longestEdge
    }

    public func validate() throws {
        guard (1...65_536).contains(kilobytes), (10...100).contains(minimumQuality),
              longestEdge.map({ (1...ResourceToolsPolicy.maximumDimension).contains($0) }) ?? true else {
            throw ResourceError.invalidOptions
        }
    }
}

extension ResourceTool {
    public var isImageExport: Bool { self == .compress || self == .convert || self == .resize }
}

public struct ImageJobOptions: Equatable, Sendable {
    public var format: ImageOutputFormat = .png
    public var quality: Double = 0.8
    public var jpegLimit: JPEGSizeLimit?
    public var resizeEdges = [1920]
    public var longestEdge: Int {
        get { resizeEdges.first ?? 0 }
        set { resizeEdges = [newValue] }
    }
    public var stitchEdge = 1024
    public var horizontal = false
    public init() {}

    public static func parseResizeEdges(_ text: String) -> [Int]? {
        guard text.utf8.count <= 128 else { return nil }
        let parts = text.split(omittingEmptySubsequences: false) { $0 == "," || $0 == "，" }
        var edges: [Int] = []
        for part in parts {
            let number = part.trimmingCharacters(in: .whitespaces)
            guard number.utf8.allSatisfy({ (48...57).contains($0) }), let value = Int(number) else { return nil }
            edges.append(value)
        }
        return validEdges(edges) ? edges : nil
    }

    private static func validEdges(_ edges: [Int]) -> Bool {
        (1...5).contains(edges.count) && edges.allSatisfy { (1...ResourceToolsPolicy.maximumDimension).contains($0) }
            && Set(edges).count == edges.count
    }

    /// Check the whole set before any output for this source. Small originals
    /// can collapse several requested edges into the same native size.
    public func resizeTargets(for source: ImageDimensions) throws -> [Int] {
        try resizeTargets(for: source, verifyRounding: { _ in })
    }

    /// The preview has metadata only. At run time Image I/O can also confirm
    /// the geometry when rounding up by one pixel would exceed the budget.
    package func resizeTargets(for source: ImageDimensions, verifyRounding: (Int) throws -> Void) throws -> [Int] {
        guard Self.validEdges(resizeEdges) else { throw ResourceError.invalidOptions }
        let longest = max(source.width, source.height), shortest = min(source.width, source.height)
        var targets: [Int] = []
        for edge in resizeEdges {
            let size = try source.fitting(longestEdge: edge)
            let effective = max(size.width, size.height)
            guard !targets.contains(effective) else { continue }
            let scaled = shortest * effective
            let limit = ResourceToolsPolicy.maximumWorkingPixels / effective
            // fitting() floors the short side. Image I/O normally rounds to
            // the nearest pixel. Never shrink an explicitly requested edge.
            guard (scaled + longest / 2) / longest <= limit else { throw ResourceError.dimensionsTooLarge }
            if (scaled + longest - 1) / longest > limit { try verifyRounding(effective) }
            targets.append(effective)
        }
        return targets
    }

    public func validate(for tool: ResourceTool) throws {
        guard quality.isFinite, (0...1).contains(quality),
              Self.validEdges(resizeEdges),
              (1...ResourceToolsPolicy.maximumDimension).contains(stitchEdge) else {
            throw ResourceError.invalidOptions
        }
        if let jpegLimit {
            guard tool == .compress else { throw ResourceError.invalidOptions }
            try jpegLimit.validate()
        }
        if tool == .icons {
            guard ImageOutputFormat.icons.contains(format) else { throw ResourceError.invalidOptions }
        } else if tool == .convert || tool == .resize {
            guard ImageOutputFormat.conversions.contains(format) else { throw ResourceError.invalidOptions }
        }
    }
}

public struct ImageDimensions: Equatable, Sendable {
    public let width: Int
    public let height: Int
    public init(width: Int, height: Int) { self.width = width; self.height = height }
    public func validate(source: Bool = false) throws {
        let limit = source ? ResourceToolsPolicy.maximumSourcePixels : ResourceToolsPolicy.maximumWorkingPixels
        guard width > 0, height > 0, width <= limit / height,
              source || max(width, height) <= ResourceToolsPolicy.maximumDimension else {
            throw ResourceError.dimensionsTooLarge
        }
    }
    public func fitting(longestEdge: Int) throws -> Self {
        try validate(source: true)
        guard (1...ResourceToolsPolicy.maximumDimension).contains(longestEdge) else { throw ResourceError.invalidOptions }
        // Source and edge limits above bound these products on 64-bit macOS.
        // Integer division avoids rounding an exact longest edge down by one.
        let original = max(width, height), edge = min(longestEdge, original)
        let size = Self(width: max(1, width * edge / original), height: max(1, height * edge / original))
        try size.validate()
        return size
    }

    /// OCR chooses its own resolution; explicit Resize targets must not silently
    /// shrink to this budget. Reserve a rounded-up short edge for Image I/O.
    public func fittingForOCR() throws -> Self {
        try validate(source: true)
        let longest = max(width, height), shortest = min(width, height)
        var edge = min(4096, longest)
        while edge * ((shortest * edge + longest - 1) / longest) > ResourceToolsPolicy.maximumWorkingPixels {
            edge -= 1
        }
        return try fitting(longestEdge: edge)
    }
}

public struct ImageStitchLayout: Sendable {
    public let sizes: [ImageDimensions]
    public let canvas: ImageDimensions
    public init(inputs: [ImageDimensions], edge: Int, horizontal: Bool) throws {
        guard (2...ResourceToolsPolicy.maximumItems).contains(inputs.count),
              (1...ResourceToolsPolicy.maximumDimension).contains(edge) else { throw ResourceError.invalidOptions }
        sizes = try inputs.map { input in
            try input.validate(source: true)
            let scale = Double(edge) / Double(horizontal ? input.height : input.width)
            let w = Double(input.width) * scale, h = Double(input.height) * scale
            guard w <= Double(ResourceToolsPolicy.maximumDimension), h <= Double(ResourceToolsPolicy.maximumDimension) else {
                throw ResourceError.dimensionsTooLarge
            }
            let size = ImageDimensions(width: max(1, Int(w.rounded())), height: max(1, Int(h.rounded())))
            try size.validate()
            return size
        }
        canvas = ImageDimensions(width: horizontal ? sizes.reduce(0) { $0 + $1.width } : edge,
                                 height: horizontal ? edge : sizes.reduce(0) { $0 + $1.height })
        try canvas.validate()
    }
}
