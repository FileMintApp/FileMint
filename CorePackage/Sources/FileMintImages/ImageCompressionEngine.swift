import CoreGraphics
import Foundation
import ImageIO
import FileMintCore
import FileMintCompression

public struct ImageCompressionResult: Sendable {
    public let source: URL
    let publication: ImageOutput.Publication
    public var output: URL { publication.url }
    public let originalBytes: Int64
    public let outputBytes: Int64
    /// Positive means larger, negative means smaller. Never controls publication.
    public var changeFraction: Double { Double(outputBytes - originalBytes) / Double(originalBytes) }
}

/// Only the compress action reaches this engine. System decoding enforces the
/// same frame/depth/pixel rules as the other tools before handing over pixels.
enum ImageCompressionEngine {
    static func compress(_ input: ImageInput, options: ImageJobOptions, in directory: ImageOutputDirectory,
                         canContinue: @Sendable () -> Bool) throws -> ImageCompressionResult {
        let source = try input.source()
        let format: ImageOutputFormat
        if options.jpegLimit != nil {
            format = .jpeg
        } else if let type = CGImageSourceGetType(source) as String?,
                  let original = ImageOutputFormat.conversions.first(where: { $0.identifier == type }) {
            format = original
        } else {
            throw ResourceError.unsupportedOutput
        }
        let image = try ImageInput.decode(source, longestEdge: options.jpegLimit?.longestEdge)
        let dimensions = ImageDimensions(width: image.width, height: image.height)
        var outputBytes: Int64 = 0
        let output = try ImageOutput.publishStaged(in: directory,
            stem: input.url.deletingPathExtension().lastPathComponent + "-compress",
            suffix: format.suffix, inputs: [input], canContinue: canContinue) { stage in
            try stage.writeFile(stage.output) { staged, handle in
                if let limit = options.jpegLimit {
                    let data = try limitedJPEG(image, limit: limit, canContinue: canContinue)
                    try handle.write(contentsOf: data)
                } else {
                    try encode(image, format: format, quality: options.quality, to: staged)
                }
                try Task.checkCancellation()
                // Check real encoder output, not the requested filename alone.
                guard let encoded = CGImageSourceCreateWithURL(staged as CFURL,
                    [kCGImageSourceShouldCache: false] as CFDictionary),
                      CGImageSourceGetType(encoded) as String? == format.identifier,
                      CGImageSourceGetCount(encoded) == 1,
                      try ImageInput.dimensions(encoded) == dimensions else {
                    throw ResourceError.encodingFailed
                }
                let attributes = try staged.resourceValues(forKeys: [.fileSizeKey])
                guard let size = attributes.fileSize, size > 0 else { throw ResourceError.encodingFailed }
                if let limit = options.jpegLimit, size > limit.kilobytes * 1000 {
                    throw ResourceError.sizeLimitUnreachable
                }
                outputBytes = Int64(size)
            }
        }
        return ImageCompressionResult(source: input.url, publication: output,
            originalBytes: input.encodedByteCount, outputBytes: outputBytes)
    }

    /// Probe the floor first so even non-monotonic encoder sizes cannot
    /// discard a known fit. Keep the actual best passing bytes, never a guess.
    private static func limitedJPEG(_ image: CGImage, limit: JPEGSizeLimit,
                                    canContinue: @Sendable () -> Bool) throws -> Data {
        try limit.validate()
        let context = try ImageOutput.context(width: image.width, height: image.height, white: true)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let pixels = context.makeImage() else { throw ResourceError.encodingFailed }
        func probe(_ quality: Int) throws -> Data? {
            try Task.checkCancellation()
            guard canContinue() else { throw ResourceError.disabled }
            return try autoreleasepool {
                let bytes = NSMutableData()
                guard let destination = CGImageDestinationCreateWithData(bytes, "public.jpeg" as CFString, 1, nil) else {
                    throw ResourceError.unsupportedOutput
                }
                CGImageDestinationAddImage(destination, pixels, [
                    kCGImageDestinationLossyCompressionQuality: Double(quality) / 100
                ] as CFDictionary)
                guard CGImageDestinationFinalize(destination) else { throw ResourceError.encodingFailed }
                try Task.checkCancellation()
                return bytes.length <= limit.kilobytes * 1000 ? bytes as Data : nil
            }
        }
        var low = limit.minimumQuality, high = 100
        guard var best = try probe(low) else { throw ResourceError.sizeLimitUnreachable }
        while low < high {
            let mid = (low + high + 1) / 2
            if let data = try probe(mid) {
                best = data
                low = mid
            } else {
                high = mid - 1
            }
        }
        return best
    }

    static func encode(_ image: CGImage, format: ImageOutputFormat, quality: Double, to url: URL) throws {
        guard quality.isFinite, (0...1).contains(quality) else { throw ResourceError.invalidOptions }
        if format == .heic {
            try ImageOutput.encode(image, format: .heic, quality: quality, to: url)
            return
        }
        let encoder: Int32
        switch format {
        case .jpeg: encoder = Int32(FMCompressionJPEG.rawValue)
        case .png: encoder = Int32(FMCompressionPNG.rawValue)
        case .tiff: encoder = Int32(FMCompressionTIFF.rawValue)
        default: throw ResourceError.unsupportedOutput
        }
        try Task.checkCancellation()
        // Match the native output pipeline, including its sRGB conversion and
        // white JPEG background. The C call borrows this storage synchronously.
        let context = try ImageOutput.context(width: image.width, height: image.height, white: format == .jpeg)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let bytes = context.data else { throw ResourceError.encodingFailed }
        let encodedQuality = Int32(max(1, (quality * 100).rounded()))
        let status = url.withUnsafeFileSystemRepresentation { path in
            fm_compression_encode(bytes.assumingMemoryBound(to: UInt8.self),
                context.bytesPerRow * context.height, Int32(context.width), Int32(context.height),
                encoder, encodedQuality, path)
        }
        guard status == 0 else { throw ResourceError.encodingFailed }
        try Task.checkCancellation()
    }
}
