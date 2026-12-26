import Foundation
import Darwin
import ImageIO
import CoreGraphics
import FileMintCore

/// Capture the chosen object before starting an asynchronous job. A pathname
/// alone could redirect later variants (or later inputs) to a new directory.
public struct ImageOutputDirectory: Sendable {
    public let url: URL
    private let identity: BatchRenameIdentity
    private let canonicalParent: URL

    public init(_ url: URL) throws {
        guard url.isFileURL, url.path != "/", let identity = try BatchRenameIdentity.path(url), identity.isDirectory,
              try url.resourceValues(forKeys: [.isPackageKey]).isPackage != true else {
            throw ResourceError.accessDenied
        }
        self.url = url
        self.identity = identity
        canonicalParent = url.deletingLastPathComponent().resolvingSymlinksInPath()
    }

    func validate() throws {
        guard (try? BatchRenameIdentity.path(url)) == identity,
              url.deletingLastPathComponent().resolvingSymlinksInPath() == canonicalParent else {
            throw ResourceError.destinationChanged
        }
    }

    fileprivate func openParent() throws -> RenameDirectory {
        try validate()
        do { return try RenameDirectory(url, expected: identity, searchOnly: true) }
        catch is BatchRenameError { throw ResourceError.destinationChanged }
        catch { throw ResourceError.accessDenied }
    }
}

enum ImageOutput {
    /// Exclusive rename and link preserve the staged identity. A copy has a
    /// different identity supplied by the publisher's open file descriptor.
    struct Publication: Sendable {
        let url: URL
        let directory: ImageOutputDirectory
        let staged: BatchRenameIdentity
        let copy: CreatedFileIdentity?

        func validate() throws {
            try directory.validate()
            if let copy {
                try copy.validate(url)
            } else if try BatchRenameIdentity.path(url) != staged {
                throw ResourceError.destinationChanged
            }
        }
    }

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
        try encode(image, format: format, quality: quality, to: destination)
    }

    static func encode(_ image: CGImage, format: ImageOutputFormat, quality: Double, to destination: CGImageDestination) throws {
        let context = try context(width: image.width, height: image.height, white: format == .jpeg)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let normalized = context.makeImage() else { throw ResourceError.encodingFailed }
        var properties: [CFString: Any] = [kCGImagePropertyOrientation: 1]
        if format.isLossy { properties[kCGImageDestinationLossyCompressionQuality] = quality }
        CGImageDestinationAddImage(destination, normalized, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw ResourceError.encodingFailed }
    }

    /// Encoders see only a private staging path. Directory exports always
    /// require exclusive rename, even on volumes supporting file copies.
    static func publish(in directory: ImageOutputDirectory, stem: String, suffix: String, inputs: [ImageInput],
                        canContinue: @Sendable () -> Bool, writer: (URL) throws -> Void) throws -> Publication {
        try publishStaged(in: directory, stem: stem, suffix: suffix, inputs: inputs, canContinue: canContinue) { stage in
            try stage.writeFile(stage.output) { url, _ in try writer(url) }
        }
    }

    /// Only the encoder's recorded files may be removed. A folder populated
    /// by another writer is left in place, even after a failed icon export.
    final class Stage {
        let folder: RenameDirectory
        let output: URL
        private var icons: RenameDirectory?
        private var files: [(name: String, identity: BatchRenameIdentity)] = []

        init(in parent: RenameDirectory) throws {
            folder = try Self.makeFolder(".FileMint-image-" + UUID().uuidString, in: parent)
            output = folder.url.appendingPathComponent("output")
        }

        private static func makeFolder(_ name: String, in parent: RenameDirectory) throws -> RenameDirectory {
            guard mkdirat(parent.fd, name, 0o700) == 0 else { throw ResourceError.accessDenied }
            guard let id = try BatchRenameIdentity.at(name, in: parent.fd), id.isDirectory else {
                throw ResourceError.destinationChanged
            }
            do { return try RenameDirectory(parent: parent, component: name, expected: id) }
            catch {
                if (try? BatchRenameIdentity.at(name, in: parent.fd)) == id {
                    _ = unlinkat(parent.fd, name, AT_REMOVEDIR)
                }
                throw error
            }
        }

        func createIconDirectory() throws {
            try folder.validatePath()
            icons = try Self.makeFolder("output", in: folder)
        }

        func writeFile(_ url: URL, _ writer: (URL, FileHandle) throws -> Void) throws {
            try folder.validatePath()
            let container = icons ?? folder
            if let icons {
                guard url.deletingLastPathComponent().standardizedFileURL.path == output.standardizedFileURL.path else {
                    throw ResourceError.invalidOptions
                }
                try icons.validatePath()
            } else if url != output { throw ResourceError.invalidOptions }
            let name = url.lastPathComponent
            try RenameNamePolicy.validateRestorationComponent(name)
            let fd = openat(container.fd, name, O_CREAT | O_EXCL | O_WRONLY | O_NOFOLLOW | O_CLOEXEC, 0o666)
            guard fd >= 0 else { throw ResourceError.accessDenied }
            let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
            let reserved = try BatchRenameIdentity.descriptor(fd)
            // A failed writer may leave a partial file or an unrelated replacement.
            // Cleanup remains bound to our reservation until encoding succeeds.
            files.append((name, reserved))
            guard try BatchRenameIdentity.path(url) == reserved else { throw FileMoveError.sourceChanged }
            try writer(url, handle)
            try handle.close()
            // Image I/O can atomically replace the reservation on finalization.
            guard let encoded = try BatchRenameIdentity.at(name, in: container.fd), encoded.isRegular else {
                throw ResourceError.encodingFailed
            }
            files[files.count - 1].identity = encoded
        }

        func validate() throws -> BatchRenameIdentity {
            try folder.validatePath()
            let container = icons ?? folder
            if let icons {
                try icons.validatePath()
                let names = try FileManager.default.contentsOfDirectory(atPath: output.path)
                guard names.count == files.count else { throw ResourceError.encodingFailed }
            } else {
                guard files.count == 1, files[0].name == "output" else { throw ResourceError.encodingFailed }
            }
            for file in files {
                guard try BatchRenameIdentity.at(file.name, in: container.fd) == file.identity else {
                    throw FileMoveError.sourceChanged
                }
            }
            return icons?.identity ?? files[0].identity
        }

        // Resolve cleanup exclusively through the original descriptors, even
        // when the user moves the output directory while encoding is in flight.
        func cleanup(in parent: RenameDirectory) {
            let name = folder.url.lastPathComponent
            guard (try? BatchRenameIdentity.at(name, in: parent.fd)) == folder.identity else { return }
            if let icons, (try? BatchRenameIdentity.at("output", in: folder.fd)) != icons.identity {
                // The PNG directory was published or replaced. Its contents
                // no longer belong to staging.
                _ = unlinkat(parent.fd, name, AT_REMOVEDIR)
                return
            }
            let container = icons ?? folder
            for file in files where (try? BatchRenameIdentity.at(file.name, in: container.fd)) == file.identity {
                _ = unlinkat(container.fd, file.name, 0)
            }
            if icons != nil { _ = unlinkat(folder.fd, "output", AT_REMOVEDIR) }
            _ = unlinkat(parent.fd, name, AT_REMOVEDIR)
        }
    }

    static func publishStaged(in directory: ImageOutputDirectory, stem: String, suffix: String, inputs: [ImageInput],
                              canContinue: @Sendable () -> Bool, publisher: StagedFilePublisher = .init(),
                              writer: (Stage) throws -> Void) throws -> Publication {
        let parent = try directory.openParent()
        let stage = try Stage(in: parent)
        defer { stage.cleanup(in: parent) }
        try directory.validate()
        try writer(stage)
        try Task.checkCancellation()
        for input in inputs { try input.validate() }
        for number in 1...10_000 {
            try Task.checkCancellation()
            guard canContinue() else { throw ResourceError.disabled }
            try directory.validate()
            let expected = try stage.validate()
            let name = ResourceToolsPolicy.outputName(stem: stem, suffix: suffix, number: number)
            guard !name.contains("/"), !name.contains("\0") else { throw ResourceError.invalidOptions }
            do {
                let copy = try publisher.publish("output", in: stage.folder.fd, expected: expected, to: name, in: parent.fd)
                return Publication(url: directory.url.appendingPathComponent(name), directory: directory,
                                   staged: expected, copy: copy)
            } catch let error as NSError where error.domain == NSPOSIXErrorDomain && error.code == EEXIST {
                continue
            } catch PublicationFailure.incomplete { throw ResourceError.incompleteOutput }
            catch where StagedFilePublisher.unsupported(error) { throw ResourceError.unsupportedVolume }
            catch FileMintError.destinationChanged { throw ResourceError.destinationChanged }
            catch { throw ResourceError.accessDenied }
        }
        throw ResourceError.encodingFailed
    }
}
