import Foundation
import Darwin
import ImageIO
import CoreGraphics
import FileMintCore

enum ImageOutput {
    static func context(width: Int, height: Int, white: Bool = false) throws -> CGContext {
        try ImageDimensions(width: width, height: height).validate()
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw ResourceError.encodingFailed }
        context.interpolationQuality = .high
        if white {
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        return context
    }

    static func encode(_ image: CGImage, format: ImageOutputFormat, quality: Double, to url: URL) throws {
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, format.identifier as CFString, 1, nil) else {
            throw ResourceError.unsupportedOutput
        }
        let context = try context(width: image.width, height: image.height, white: format == .jpeg)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let normalized = context.makeImage() else { throw ResourceError.encodingFailed }
        var properties: [CFString: Any] = [kCGImagePropertyOrientation: 1]
        if format.isLossy { properties[kCGImageDestinationLossyCompressionQuality] = quality }
        CGImageDestinationAddImage(destination, normalized, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw ResourceError.encodingFailed }
    }

    /// Encoders only see a private staging path. Publish atomically with exclusive
    /// rename, including folder-of-PNG exports and dangling-link collisions.
    static func publish(in directory: URL, stem: String, suffix: String, inputs: [ImageInput],
                        canContinue: @Sendable () -> Bool, writer: (URL) throws -> Void) throws -> URL {
        try publishStaged(in: directory, stem: stem, suffix: suffix, inputs: inputs, canContinue: canContinue) { stage in
            try stage.writeFile(stage.output) { url, _ in try writer(url) }
        }
    }

    /// Only the encoder's recorded files may be removed. A folder populated
    /// by another writer is left in place, even after a failed icon export.
    final class Stage {
        let folder: FileMoveItem
        let output: URL
        private var entries: [FileMoveItem] = []

        init(_ url: URL) throws {
            folder = try FileMoveItem.capture(url)
            output = url.appendingPathComponent("output")
        }

        func createIconDirectory() throws {
            try folder.validateIdentity()
            guard mkdir(output.path, 0o700) == 0 else { throw ResourceError.accessDenied }
            entries.append(try FileMoveItem.capture(output))
        }

        func writeFile(_ url: URL, _ writer: (URL, FileHandle) throws -> Void) throws {
            try folder.validateIdentity()
            if let container = entries.first {
                guard container.isDirectory, url.deletingLastPathComponent().path == output.path else {
                    throw ResourceError.invalidOptions
                }
                try container.validateIdentity()
            } else if url != output { throw ResourceError.invalidOptions }
            let descriptor = open(url.path, O_CREAT | O_EXCL | O_WRONLY | O_NOFOLLOW | O_CLOEXEC, 0o666)
            guard descriptor >= 0 else { throw ResourceError.accessDenied }
            let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
            let reserved = try FileMoveItem.capture(url)
            var info = stat()
            guard fstat(descriptor, &info) == 0, info.st_ino == reserved.inode,
                  UInt64(bitPattern: Int64(info.st_dev)) == reserved.device else { throw ResourceError.sourceChanged }
            // A failed writer may leave a partial file or an unrelated replacement.
            // Cleanup remains bound to our reservation until encoding succeeds.
            entries.append(reserved)
            try writer(url, handle)
            try handle.close()
            // Image I/O can atomically replace the reservation on finalization.
            guard lstat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG else {
                throw ResourceError.encodingFailed
            }
            entries[entries.count - 1] = try FileMoveItem.capture(url)
        }

        func validate() throws {
            try folder.validateIdentity()
            guard let first = entries.first, first.source.path == output.path else { throw ResourceError.encodingFailed }
            for entry in entries { try entry.validateIdentity() }
            if first.isDirectory {
                let names = try FileManager.default.contentsOfDirectory(atPath: output.path)
                guard names.count == entries.count - 1 else { throw ResourceError.encodingFailed }
            }
        }

        func cleanup() {
            guard (try? folder.validateIdentity()) != nil else { return }
            if let first = entries.first, (try? first.validateIdentity()) != nil {
                for entry in entries.reversed() where (try? entry.validateIdentity()) != nil {
                    if entry.isDirectory { _ = rmdir(entry.source.path) }
                    else { _ = unlink(entry.source.path) }
                }
            }
            _ = rmdir(folder.source.path)
        }
    }

    static func publishStaged(in directory: URL, stem: String, suffix: String, inputs: [ImageInput],
                              canContinue: @Sendable () -> Bool, writer: (Stage) throws -> Void) throws -> URL {
        let parent = try FileMoveItem.capture(directory)
        guard parent.isDirectory,
              (try directory.resourceValues(forKeys: [.isSymbolicLinkKey, .isPackageKey])).isSymbolicLink != true,
              (try directory.resourceValues(forKeys: [.isPackageKey])).isPackage != true else { throw ResourceError.accessDenied }
        var pattern = Array(directory.appendingPathComponent(".FileMint-image-XXXXXX").path.utf8CString)
        guard mkdtemp(&pattern) != nil else { throw ResourceError.accessDenied }
        let staging = URL(fileURLWithPath: String(decoding: pattern.dropLast().map { UInt8(bitPattern: $0) }, as: UTF8.self), isDirectory: true)
        let stage = try Stage(staging)
        defer { stage.cleanup() }
        try writer(stage)
        try Task.checkCancellation()
        for input in inputs { try input.validate() }
        for number in 1...10_000 {
            try Task.checkCancellation()
            guard canContinue() else { throw ResourceError.disabled }
            try parent.validateIdentity()
            try stage.validate()
            let name = ResourceToolsPolicy.outputName(stem: stem, suffix: suffix, number: number)
            guard !name.contains("/"), !name.contains("\0") else { throw ResourceError.invalidOptions }
            let output = directory.appendingPathComponent(name)
            let result = stage.output.withUnsafeFileSystemRepresentation { sourcePath in
                output.withUnsafeFileSystemRepresentation { targetPath in renamex_np(sourcePath!, targetPath!, UInt32(RENAME_EXCL)) }
            }
            if result == 0 { return output }
            guard errno == EEXIST else { throw ResourceError.accessDenied }
        }
        throw ResourceError.encodingFailed
    }
}
