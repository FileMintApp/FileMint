import Foundation
import CoreGraphics
import CoreImage.CIFilterBuiltins
import CoreText
import CoreVideo
import ImageIO
import os
import Testing
import FileMintCore
@testable import FileMintImages

@Suite("Native offline image processing", .serialized)
struct ImageProcessorTests {
    @Test("metadata output uses the actual encoding and Finder identities survive queuing")
    func encodedTypeAndTicketIdentity() throws {
        try workspace { root in
            let selected = root.appendingPathComponent("camera.jpg")
            try fixture(selected)
            let before = try Data(contentsOf: selected)
            let request = try FileOperationRequest.resource(tool: .removeMetadata, selection: [selected])
            guard case .resource(_, let expected) = request else { Issue.record("Missing captured items"); return }
            let inputs = try ImageProcessor.capture([selected], expected: expected)
            let result = ImageProcessor.run(tool: .removeMetadata, inputs: inputs, options: ImageJobOptions(), destination: nil)
            let cleaned = try #require(result.outputs.first)
            #expect(cleaned.lastPathComponent == "camera-clean.png")
            let source = try #require(CGImageSourceCreateWithURL(cleaned as CFURL, nil))
            #expect(CGImageSourceGetType(source) as String? == "public.png")
            #expect(try Data(contentsOf: selected) == before)
            try before.write(to: selected, options: .atomic)
            #expect(throws: ResourceError.sourceChanged) { try ImageProcessor.capture([selected], expected: expected) }
        }
    }

    @Test("cleaning refuses real single-frame JPEGs with a depth or disparity auxiliary image")
    func depthInputs() throws {
        try workspace { root in
            let file = root.appendingPathComponent("camera.jpg")
            let image = try #require(ImageOutput.context(width: 80, height: 64, white: true).makeImage())
            for (kind, format) in [(kCGImageAuxiliaryDataTypeDepth, kCVPixelFormatType_DepthFloat16),
                                   (kCGImageAuxiliaryDataTypeDisparity, kCVPixelFormatType_DisparityFloat16)] {
                let destination = try #require(CGImageDestinationCreateWithURL(file as CFURL, "public.jpeg" as CFString, 1, nil))
                CGImageDestinationAddImage(destination, image, nil)
                let description: [CFString: Any] = [kCGImagePropertyWidth: 80, kCGImagePropertyHeight: 64,
                    kCGImagePropertyBytesPerRow: 160, kCGImagePropertyPixelFormat: format]
                let samples = (0..<(80 * 64)).map { Float16(0.25 + Double($0 % 16) * 0.1).bitPattern }
                let info: [CFString: Any] = [kCGImageAuxiliaryDataInfoData: samples.withUnsafeBytes { Data($0) },
                    kCGImageAuxiliaryDataInfoDataDescription: description, kCGImageAuxiliaryDataInfoMetadata: CGImageMetadataCreateMutable()]
                CGImageDestinationAddAuxiliaryDataInfo(destination, kind, info as CFDictionary)
                try #require(CGImageDestinationFinalize(destination))
                let source = try #require(CGImageSourceCreateWithURL(file as CFURL, nil))
                try #require(CGImageSourceGetCount(source) == 1 && CGImageSourceCopyAuxiliaryDataInfoAtIndex(source, 0, kind) != nil)
                let result = ImageProcessor.run(tool: .removeMetadata, inputs: try ImageProcessor.capture([file]), options: .init(), destination: nil)
                #expect(result.failure == .unsupportedImage && result.completed == 0)
            }
            #expect(try FileManager.default.contentsOfDirectory(atPath: root.path) == ["camera.jpg"])
        }
    }
    @Test("private metadata removal creates verified same-format copies and preserves originals")
    func privateMetadata() throws {
        try workspace { root in
            var formats = [("jpg", "public.jpeg"), ("png", "public.png"), ("tiff", "public.tiff")]
            if ImageProcessor.writableFormats.contains(.heic) { formats.append(("heic", "public.heic")) }
            for (suffix, type) in formats {
                let original = root.appendingPathComponent("camera-\(suffix).\(suffix)")
                let context = try ImageOutput.context(width: 80, height: 40)
                context.setFillColor(CGColor(red: 0.3, green: 0.6, blue: 0.8, alpha: 1))
                context.fill(CGRect(x: 0, y: 0, width: 80, height: 40))
                let image = try #require(context.makeImage())
                let destination = try #require(CGImageDestinationCreateWithURL(original as CFURL,
                    type as CFString, 1, nil))
                let privateValues: [CFString: Any] = [
                    kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 42.5],
                    kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: "2026:01:02 03:04:05"],
                    kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFMake: "Private Camera"],
                    kCGImagePropertyIPTCDictionary: [kCGImagePropertyIPTCByline: "Private Author"],
                    kCGImagePropertyOrientation: 6
                ]
                CGImageDestinationAddImage(destination, image, privateValues as CFDictionary)
                #expect(CGImageDestinationFinalize(destination))
                if suffix == "jpg" {
                    // An explicit APP1 XMP packet exercises private bytes even
                    // on Image I/O versions that decline to emit custom XMP tags.
                    let packet = Data("http://ns.adobe.com/xap/1.0/\0<x:xmpmeta xmlns:x='adobe:ns:meta/'><rdf:RDF xmlns:rdf='http://www.w3.org/1999/02/22-rdf-syntax-ns#'><rdf:Description xmlns:xmp='http://ns.adobe.com/xap/1.0/' xmp:CreatorTool='Private Tool'/></rdf:RDF></x:xmpmeta>".utf8)
                    let length = UInt16(packet.count + 2)
                    var bytes = try Data(contentsOf: original)
                    bytes.insert(contentsOf: Data([0xFF, 0xE1, UInt8(length >> 8), UInt8(length & 0xFF)]) + packet, at: 2)
                    try bytes.write(to: original)
                    #expect(bytes.range(of: Data("Private Tool".utf8)) != nil)
                }
                #expect(throws: ResourceError.privateMetadataRemains) {
                    try ImageMetadataCleaner.validate(original, type: type,
                        expected: ImageDimensions(width: 40, height: 80))
                }
                let before = try Data(contentsOf: original)
                let input = try ImageProcessor.capture([original])
                let result = ImageProcessor.run(tool: .removeMetadata, inputs: input,
                    options: ImageJobOptions(), destination: nil)
                #expect(result.failure == nil)
                let cleaned = try #require(result.outputs.first)
                #expect(cleaned.lastPathComponent == "camera-\(suffix)-clean.\(suffix)")
                #expect(try Data(contentsOf: original) == before)
                try ImageMetadataCleaner.validate(cleaned, type: type,
                    expected: ImageDimensions(width: 40, height: 80))
                let source = try #require(CGImageSourceCreateWithURL(cleaned as CFURL, nil))
                let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any])
                #expect(properties["{GPS}"] == nil)
                #expect(properties["{IPTC}"] == nil)
                #expect((properties["{TIFF}"] as? [String: Any])?["Make"] == nil)
                #expect((properties["{Exif}"] as? [String: Any])?["DateTimeOriginal"] == nil)
                if suffix == "jpg" {
                    #expect(try Data(contentsOf: cleaned).range(of: Data("Private Tool".utf8)) == nil)
                }
            }
        }
    }
    @Test("clipboard PNG preserves alpha and orientation with a bounded preview")
    func clipboardPNG() throws {
        try workspace { root in
            let file = root.appendingPathComponent("clipboard.png")
            try fixture(file, width: 1600, height: 800, color: CGColor(gray: 0, alpha: 0), orientation: 6)
            let captured = try Data(contentsOf: file)
            let result = try ClipboardImageEncoder.encode(captured)
            #expect(result.width == 800 && result.height == 1600)
            let source = try #require(CGImageSourceCreateWithData(result.png as CFData, nil))
            let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
            #expect(image.width == 800 && image.height == 1600)
            #expect(try pixels(image)[3] == 0)
            let tiff = NSMutableData()
            let destination = try #require(CGImageDestinationCreateWithData(tiff, "public.tiff" as CFString, 1, nil))
            CGImageDestinationAddImage(destination, image, nil)
            #expect(CGImageDestinationFinalize(destination))
            let fromTIFF = try ClipboardImageEncoder.encode(tiff as Data)
            #expect(fromTIFF.width == 800 && fromTIFF.height == 1600)
            let preview = try #require(CGImageSourceCreateWithData(result.preview as CFData, nil))
            let thumbnail = try #require(CGImageSourceCreateImageAtIndex(preview, 0, nil))
            #expect(thumbnail.width == 256 && thumbnail.height == 512)
            #expect(try Data(contentsOf: file) == captured)
            #expect(throws: ClipboardImageError.self) { try ClipboardImageEncoder.encode(Data("not an image".utf8)) }
            try fixture(file, frames: 2)
            #expect(throws: ClipboardImageError.self) { try ClipboardImageEncoder.encode(Data(contentsOf: file)) }
        }
    }

    @Test("clipboard JPEG uses the oriented capture on white and leaves the transparent PNG intact")
    func clipboardJPEG() throws {
        let context = try ImageOutput.context(width: 80, height: 40)
        // Device RGB varies by display. Keep the expected red in the same
        // explicit sRGB space as the independent output pixel samples.
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        context.setFillColor(try #require(CGColor(colorSpace: space, components: [1, 0, 0, 1])))
        context.fill(CGRect(x: 0, y: 0, width: 40, height: 40))
        let tiff = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(tiff, "public.tiff" as CFString, 1, nil))
        let image = try #require(context.makeImage())
        CGImageDestinationAddImage(destination, image, [kCGImagePropertyOrientation: 6] as CFDictionary)
        try #require(CGImageDestinationFinalize(destination))
        let draft = try ClipboardImageEncoder.encode(tiff as Data)
        #expect(ClipboardImage.outputFormats == [.png, .jpeg])
        #expect(ClipboardImage.format(forExtension: "JpG") == .jpeg)
        #expect(ClipboardImage.format(forExtension: "jpeg") == .jpeg)
        #expect(ClipboardImage.format(forExtension: "PNG") == .png)
        #expect(throws: ClipboardImageError.self) { try draft.data(forExtension: "pdf") }
        for suffix in ["jpg", "JPEG", "png"] {
            let bytes = try draft.data(forExtension: suffix)
            let png = suffix == "png"
            if png { #expect(bytes == draft.png) }
            let source = try #require(CGImageSourceCreateWithData(bytes as CFData, nil))
            #expect(CGImageSourceGetType(source) as String? == (png ? "public.png" : "public.jpeg"))
            let output = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
            try #require(output.width == 40 && output.height == 80)
            let rgba = try pixels(output)
            let samples = [20, 60].map { y in
                let start = (y * output.width + 20) * 4
                return Array(rgba[start..<(start + 4)])
            }
            #expect(samples.contains { $0[0] > 240 && $0[1] < 15 && $0[2] < 15 && $0[3] == 255 },
                    "Expected the solid red half in \(suffix), got \(samples)")
            if png {
                #expect(samples.contains { $0[3] == 0 })
            } else {
                #expect(samples.contains { $0.allSatisfy { $0 > 245 } })
            }
        }
    }

    @Test("preview is bounded and reports real oriented source dimensions")
    func boundedPreview() throws {
        try workspace { root in
            let file = root.appendingPathComponent("preview.png")
            try fixture(file, width: 1600, height: 800, orientation: 6)
            let input = try #require(ImageProcessor.capture([file]).first)
            let preview = try ImageProcessor.previewInfo(input)
            #expect(preview.dimensions == ImageDimensions(width: 800, height: 1600))
            let source = try #require(CGImageSourceCreateWithData(preview.data as CFData, nil))
            let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
            #expect(image.width == 256 && image.height == 512)
        }
    }

    private func workspace(_ body: (URL) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("FileMintImages-\(UUID())", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        try body(root)
    }

    private func fixture(_ url: URL, width: Int = 80, height: Int = 40, color: CGColor = CGColor(red: 1, green: 0, blue: 0, alpha: 1),
                         orientation: Int = 1, text: Bool = false, frames: Int = 1) throws {
        let context = try ImageOutput.context(width: width, height: height, white: text)
        if text {
            let font = CTFontCreateWithName("Helvetica-Bold" as CFString, 60, nil)
            let value = NSAttributedString(string: "FILEMINT 12345", attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0, alpha: 1)
            ])
            context.textPosition = CGPoint(x: 30, y: 90)
            CTLineDraw(CTLineCreateWithAttributedString(value), context)
        } else {
            context.setFillColor(color)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        let image = try #require(context.makeImage())
        let type = frames > 1 ? "com.compuserve.gif" : "public.png"
        let output = try #require(CGImageDestinationCreateWithURL(url as CFURL, type as CFString, frames, nil))
        for _ in 0..<frames {
            CGImageDestinationAddImage(output, image, [kCGImagePropertyOrientation: orientation] as CFDictionary)
        }
        #expect(CGImageDestinationFinalize(output))
    }

    private func decode(_ url: URL) throws -> CGImage {
        let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }

    private func pixels(_ image: CGImage) throws -> [UInt8] {
        let context = try ImageOutput.context(width: image.width, height: image.height)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let data = try #require(context.data)
        return Array(UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt8.self), count: image.width * image.height * 4))
    }

    @Test("convert/resize/compress create decodable copies without altering the input")
    func conversion() throws {
        try workspace { root in
            let original = root.appendingPathComponent("input.png")
            try fixture(original)
            let bytes = try Data(contentsOf: original)
            let input = try ImageProcessor.capture([original])
            var options = ImageJobOptions()
            for format in ImageOutputFormat.conversions where ImageProcessor.writableFormats.contains(format) {
                options.format = format
                let result = ImageProcessor.run(tool: .convert, inputs: input, options: options, destination: nil)
                #expect(result.failure == nil)
                let output = try #require(result.outputs.first)
                let image = try decode(output)
                #expect(image.width == 80 && image.height == 40)
            }
            options.format = .png
            options.longestEdge = 20
            let resized = ImageProcessor.run(tool: .resize, inputs: input, options: options, destination: nil)
            #expect(resized.outputs.first?.lastPathComponent == "input-resize.png")
            let image = try decode(#require(resized.outputs.first))
            #expect(image.width == 20 && image.height == 10)
            let compressed = ImageProcessor.run(tool: .compress, inputs: input, options: options, destination: nil)
            #expect(compressed.failure == nil && compressed.outputs.first?.pathExtension == "png")
            #expect(try Data(contentsOf: original) == bytes)
        }
    }

    @Test("Multiple sizes are independent, preserve orientation, avoid collisions and never enlarge")
    func multipleSizes() throws {
        try workspace { root in
            let a = root.appendingPathComponent("one.png"), b = root.appendingPathComponent("two.png")
            try fixture(a, width: 2400, height: 1200, orientation: 6)
            try fixture(b)
            let before = try [a, b].map { try Data(contentsOf: $0) }
            let output = root.appendingPathComponent("output")
            try FileManager.default.createDirectory(at: output, withIntermediateDirectories: false)
            let taken = output.appendingPathComponent("one-480px.jpg")
            try Data([42]).write(to: taken)
            var options = ImageJobOptions()
            options.resizeEdges = [480, 960, 1920]
            options.format = .jpeg
            let result = ImageProcessor.run(tool: .resize, inputs: try ImageProcessor.capture([a, b]),
                                            options: options, destination: output)
            #expect(result.completed == 2 && result.failure == nil && !result.cancelled && result.canRevealOutputs)
            #expect(result.outputs.map(\.lastPathComponent) == ["one-480px 2.jpg", "one-960px.jpg",
                                                                "one-1920px.jpg", "two-80px.jpg"])
            let sizes = try result.outputs.map { url in
                let image = try decode(url)
                return [image.width, image.height]
            }
            #expect(sizes == [[240, 480], [480, 960], [960, 1920], [80, 40]])
            #expect(try Data(contentsOf: taken) == Data([42]))
            #expect(try [a, b].map { try Data(contentsOf: $0) } == before)
        }
    }

    @Test("A replaced output directory cannot receive later sizes, inputs or a queued job")
    func replacedDestination() throws {
        try workspace { root in
            let fm = FileManager.default
            let a = root.appendingPathComponent("a.png"), b = root.appendingPathComponent("b.png")
            try fixture(a)
            try fixture(b)
            let inputs = try ImageProcessor.capture([a, b])
            let output = root.appendingPathComponent("output", isDirectory: true)
            let moved = root.appendingPathComponent("moved", isDirectory: true)
            try fm.createDirectory(at: output, withIntermediateDirectories: false)
            let selected = try ImageOutputDirectory(output)
            let first = output.appendingPathComponent("a-20px.png")
            var options = ImageJobOptions()
            options.resizeEdges = [20, 40, 80]
            let result = ImageProcessor.run(tool: .resize, inputs: inputs, options: options, destination: output,
                canContinue: {
                    let fm = FileManager.default
                    if fm.fileExists(atPath: first.path), !fm.fileExists(atPath: moved.path) {
                        do {
                            try fm.moveItem(at: output, to: moved)
                            try fm.createDirectory(at: output, withIntermediateDirectories: false)
                        } catch { Issue.record(error) }
                    }
                    return true
                })
            #expect(result.failure == .destinationChanged && result.completed == 0 && result.outputs == [first])
            #expect(!result.canRevealOutputs)
            #expect(try fm.contentsOfDirectory(atPath: moved.path) == ["a-20px.png"])
            #expect(try decode(moved.appendingPathComponent("a-20px.png")).width == 20)
            let queued = ImageProcessor.run(tool: .resize, inputs: inputs, options: options, destination: output,
                                             authorizedDirectories: [selected])
            #expect(queued.failure == .destinationChanged && queued.outputs.isEmpty)
            #expect(try fm.contentsOfDirectory(atPath: output.path).isEmpty)
            let alternate = root.appendingPathComponent("reselected", isDirectory: true)
            try fm.createDirectory(at: alternate, withIntermediateDirectories: false)
            let recovered = ImageProcessor.run(tool: .resize, inputs: inputs, options: options, destination: alternate,
                                               authorizedDirectories: [try ImageOutputDirectory(alternate)], retrying: queued)
            #expect(recovered.canRevealOutputs && recovered.completed == 2 && recovered.outputs.count == 6)

            let second = root.appendingPathComponent("second", isDirectory: true)
            let batch = ImageProcessor.run(tool: .convert, inputs: inputs, options: options, destination: output,
                progress: { count in
                    let fm = FileManager.default
                    if count == 1 {
                        do {
                            try fm.moveItem(at: output, to: second)
                            try fm.createDirectory(at: output, withIntermediateDirectories: false)
                        } catch { Issue.record(error) }
                    }
                })
            #expect(batch.failure == .destinationChanged && batch.completed == 1 && batch.outputs.count == 1)
            #expect(!batch.canRevealOutputs)
            #expect(try fm.contentsOfDirectory(atPath: second.path) == ["a-convert.png"])
            #expect(try fm.contentsOfDirectory(atPath: output.path).isEmpty)
        }
    }

    @Test("Retry keeps counts but cannot reveal a replaced directory or a substituted output")
    func retryOutputIdentity() throws {
        try workspace { root in
            let fm = FileManager.default
            let a = root.appendingPathComponent("a.png"), b = root.appendingPathComponent("b.png")
            try fixture(a)
            try fixture(b)
            let inputs = try ImageProcessor.capture([a, b], tool: .resize)
            let folder = root.appendingPathComponent("out", isDirectory: true)
            let moved = root.appendingPathComponent("moved", isDirectory: true)
            try fm.createDirectory(at: folder, withIntermediateDirectories: false)
            var options = ImageJobOptions()
            options.resizeEdges = [20, 40]
            let first = folder.appendingPathComponent("a-20px.png")
            let partial = ImageProcessor.run(tool: .resize, inputs: inputs, options: options, destination: folder,
                canContinue: { !FileManager.default.fileExists(atPath: first.path) })
            #expect(try partial.validatedOutputs() == [first])
            try fm.moveItem(at: folder, to: moved)
            try fm.createDirectory(at: folder, withIntermediateDirectories: false)
            // Even the original inode at the same path cannot authorize a new folder.
            try fm.linkItem(at: moved.appendingPathComponent(first.lastPathComponent), to: first)
            #expect(throws: ResourceError.destinationChanged) { try partial.validatedOutputs() }
            try Data([7]).write(to: first, options: .atomic)
            let retry = ImageProcessor.run(tool: .resize, inputs: inputs, options: options, destination: root,
                                            retrying: partial)
            #expect(retry.completed == 2 && retry.failure == nil && !retry.canRevealOutputs)
            #expect(retry.outputs.map(\.lastPathComponent) == ["a-20px.png", "a-40px.png", "b-20px.png", "b-40px.png"])
            #expect(try Data(contentsOf: first) == Data([7]))
            let fresh = ImageProcessor.run(tool: .convert, inputs: inputs, options: .init(), destination: root)
            #expect(try fresh.validatedOutputs() == fresh.outputs)
            let replaced = try #require(fresh.outputs.first)
            try Data([8]).write(to: replaced, options: .atomic)
            #expect(throws: ResourceError.destinationChanged) { try fresh.validatedOutputs() }
        }
    }

    @Test("Changing a directory just before publication removes only the original staging files")
    func replacedDuringPublication() throws {
        try workspace { root in
            let fm = FileManager.default
            let output = root.appendingPathComponent("output", isDirectory: true)
            let moved = root.appendingPathComponent("moved", isDirectory: true)
            try fm.createDirectory(at: output, withIntermediateDirectories: false)
            let selected = try ImageOutputDirectory(output)
            let sentinel = output.appendingPathComponent("test.png")
            #expect(throws: ResourceError.destinationChanged) {
                try ImageOutput.publish(in: selected, stem: "test", suffix: "png", inputs: [], canContinue: {
                    let fm = FileManager.default
                    do {
                        try fm.moveItem(at: output, to: moved)
                        try fm.createDirectory(at: output, withIntermediateDirectories: false)
                        try Data([99]).write(to: sentinel, options: .withoutOverwriting)
                    } catch { Issue.record(error) }
                    return true
                }) { try Data([1]).write(to: $0) }
            }
            #expect(try fm.contentsOfDirectory(atPath: moved.path).isEmpty)
            #expect(try fm.contentsOfDirectory(atPath: output.path) == ["test.png"])
            #expect(try Data(contentsOf: sentinel) == Data([99]))
        }
    }

    @Test("The two macOS temporary directory spellings work, but a selected symlink does not")
    func outputSpelling() throws {
        let fm = FileManager.default
        let name = "FileMintImages-\(UUID())"
        let root = URL(fileURLWithPath: "/private/tmp", isDirectory: true).appendingPathComponent(name, isDirectory: true)
        let alias = URL(fileURLWithPath: "/tmp", isDirectory: true).appendingPathComponent(name, isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        let source = root.appendingPathComponent("photo.png")
        try fixture(source)
        let inputs = try ImageProcessor.capture([source])
        var options = ImageJobOptions()
        options.resizeEdges = [20, 40]
        for url in [root, alias] {
            let job = ImageProcessor.run(tool: .resize, inputs: inputs, options: options, destination: url)
            #expect(job.completed == 1 && job.failure == nil)
            #expect(try job.outputs.map { try decode($0).width } == [20, 40])
        }
        let link = root.appendingPathComponent("link")
        try fm.createSymbolicLink(at: link, withDestinationURL: root)
        #expect(throws: ResourceError.accessDenied) { try ImageOutputDirectory(link) }
        #expect(try fm.contentsOfDirectory(atPath: root.path).count == 6)
    }

    @Test("Resize validates all Image I/O variants before publishing the first")
    func roundedVariants() throws {
        try workspace { root in
            for (width, type) in [(6001, "public.jpeg"), (6001, "public.png"), (5201, "public.jpeg")] {
                try autoreleasepool {
                    let file = root.appendingPathComponent("square-\(width).\(type == "public.png" ? "png" : "jpg")")
                    try largeFixture(file, width: width, height: width - 2, type: type)
                    let before = try Data(contentsOf: file)
                    let inputs = try ImageProcessor.capture([file])
                    var options = ImageJobOptions()
                    options.resizeEdges = [100, 4001]
                    options.format = .jpeg
                    let result = ImageProcessor.run(tool: .resize, inputs: inputs, options: options, destination: nil)
                    if width == 6001 {
                        #expect(result.failure == .dimensionsTooLarge && result.completed == 0 && result.outputs.isEmpty)
                        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).allSatisfy { !$0.contains("px.") && !$0.hasPrefix(".") })
                    } else {
                        #expect(result.failure == nil && result.completed == 1 && result.outputs.count == 2)
                        #expect(try decode(#require(result.outputs.first)).width == 100)
                        let large = try decode(#require(result.outputs.last))
                        #expect(large.width == 4001 && large.height == 3999)
                    }
                    #expect(try Data(contentsOf: file) == before)
                }
            }
        }
    }

    @Test("A ten-image web set publishes thirty distinct files and reports ten completed inputs")
    func webBatch() throws {
        try workspace { root in
            let files = (1...10).map { root.appendingPathComponent("Photo-\($0).png") }
            for file in files { try fixture(file, width: 1920, height: 960) }
            let originals = try files.map { try Data(contentsOf: $0) }
            var options = ImageJobOptions()
            options.format = .jpeg
            options.resizeEdges = [480, 960, 1920]
            let result = ImageProcessor.run(tool: .resize, inputs: try ImageProcessor.capture(files),
                                            options: options, destination: nil)
            #expect(result.completed == 10 && result.failure == nil && !result.cancelled)
            #expect(Set(result.outputs).count == 30)
            for (index, output) in result.outputs.enumerated() {
                let edge = [480, 960, 1920][index % 3]
                #expect(output.lastPathComponent == "Photo-\(index / 3 + 1)-\(edge)px.jpg")
                let image = try decode(output)
                #expect(image.width == edge && image.height == edge / 2)
            }
            #expect(try files.map { try Data(contentsOf: $0) } == originals)
        }
    }

    @Test("Revoking access between sizes preserves exactly the written variant and stops the batch")
    func partialResize() throws {
        try workspace { root in
            let file = root.appendingPathComponent("sample.png")
            try fixture(file)
            let before = try Data(contentsOf: file)
            let inputs = try ImageProcessor.capture([file])
            let first = root.appendingPathComponent("sample-20px.png")
            var options = ImageJobOptions()
            options.resizeEdges = [20, 20]
            let invalid = ImageProcessor.run(tool: .resize, inputs: inputs, options: options, destination: nil)
            #expect(invalid.failure == .invalidOptions && invalid.outputs.isEmpty)
            #expect(!FileManager.default.fileExists(atPath: first.path))
            options.resizeEdges = [20, 40, 80]
            let result = ImageProcessor.run(tool: .resize, inputs: inputs, options: options, destination: nil,
                canContinue: { !FileManager.default.fileExists(atPath: first.path) })
            #expect(result.completed == 0 && result.outputs == [first] && result.failure == .disabled)
            #expect(result.canRevealOutputs)
            #expect(try decode(first).width == 20)
            #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).sorted() == ["sample-20px.png", "sample.png"])
            #expect(result.hasPartialSizes)
            var changed = options
            changed.resizeEdges = [20, 50]
            let rejected = ImageProcessor.run(tool: .resize, inputs: inputs, options: changed, destination: nil,
                                              retrying: result)
            #expect(rejected.failure == .invalidOptions && rejected.outputs == [first])
            let retry = ImageProcessor.run(tool: .resize, inputs: inputs, options: options, destination: nil,
                                           retrying: result)
            #expect(retry.completed == 1 && retry.failure == nil && !retry.hasPartialSizes)
            #expect(retry.outputs.map(\.lastPathComponent) == ["sample-20px.png", "sample-40px.png", "sample-80px.png"])
            #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).count == 4)
            #expect(try Data(contentsOf: file) == before)
        }
    }

    @Test("transparent PNG survives; JPEG uses white and orientation is applied")
    func alphaAndOrientation() throws {
        try workspace { root in
            let file = root.appendingPathComponent("clear.png")
            try fixture(file, color: CGColor(gray: 0, alpha: 0))
            let inputs = try ImageProcessor.capture([file])
            var options = ImageJobOptions()
            let png = ImageProcessor.run(tool: .convert, inputs: inputs, options: options, destination: nil)
            #expect(try pixels(decode(#require(png.outputs.first)))[3] == 0)
            options.format = .jpeg
            let jpg = ImageProcessor.run(tool: .convert, inputs: inputs, options: options, destination: nil)
            let values = try pixels(decode(#require(jpg.outputs.first)))
            #expect(values[0] > 245 && values[1] > 245 && values[2] > 245)
            let rotated = root.appendingPathComponent("rotated.png")
            try fixture(rotated, orientation: 6)
            options.format = .png
            let rotation = ImageProcessor.run(tool: .convert, inputs: try ImageProcessor.capture([rotated]), options: options, destination: nil)
            let image = try decode(#require(rotation.outputs.first))
            #expect(image.width == 40 && image.height == 80)
        }
    }

    @Test("collisions include dangling links and disabled output leaves no staging")
    func collisions() throws {
        try workspace { root in
            let file = root.appendingPathComponent("a.png")
            try fixture(file)
            let input = try ImageProcessor.capture([file])
            let link = root.appendingPathComponent("a-convert.png")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: root.appendingPathComponent("missing"))
            let result = ImageProcessor.run(tool: .convert, inputs: input, options: ImageJobOptions(), destination: nil)
            #expect(result.outputs.first?.lastPathComponent == "a-convert 2.png")
            #expect(try FileManager.default.destinationOfSymbolicLink(atPath: link.path).hasSuffix("missing"))
            let denied = ImageProcessor.run(tool: .convert, inputs: input, options: ImageJobOptions(), destination: nil, canContinue: { false })
            #expect(denied.failure == .disabled && denied.outputs.isEmpty)
            #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).allSatisfy { !$0.hasPrefix(".FileMint-image-") })
        }
    }

    @Test("source identity, non-images, links and animation are rejected")
    func rejectedInputs() throws {
        try workspace { root in
            let file = root.appendingPathComponent("a.png")
            try fixture(file)
            let old = try ImageProcessor.capture([file])
            try Data("replaced".utf8).write(to: file, options: .atomic)
            let result = ImageProcessor.run(tool: .convert, inputs: old, options: ImageJobOptions(), destination: nil)
            #expect(result.failure == .sourceChanged && result.outputs.isEmpty)
            let link = root.appendingPathComponent("link.png")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: file)
            #expect(throws: ResourceError.invalidSelection) { try ImageProcessor.capture([link]) }
            let invalid = ImageProcessor.run(tool: .convert, inputs: try ImageProcessor.capture([file]), options: ImageJobOptions(), destination: nil)
            #expect(invalid.failure == .unsupportedImage)
            let gif = root.appendingPathComponent("animated.gif")
            try fixture(gif, frames: 2)
            let animated = ImageProcessor.run(tool: .convert, inputs: try ImageProcessor.capture([gif]), options: ImageJobOptions(), destination: nil)
            #expect(animated.failure == .multipleFrames && animated.outputs.isEmpty)
        }
    }

    @Test("stitch preserves selected order and validates output canvas")
    func stitch() throws {
        try workspace { root in
            let a = root.appendingPathComponent("a.png"), b = root.appendingPathComponent("b.png")
            try fixture(a, width: 100, height: 100)
            try fixture(b, width: 100, height: 100, color: CGColor(red: 0, green: 0, blue: 1, alpha: 1))
            var options = ImageJobOptions()
            options.stitchEdge = 100
            let inputs = try ImageProcessor.capture([a, b])
            let vertical = ImageProcessor.run(tool: .stitch, inputs: inputs, options: options, destination: nil)
            let image = try decode(#require(vertical.outputs.first))
            #expect(image.width == 100 && image.height == 200)
            let data = try pixels(image)
            // CGBitmapContext memory begins at the top scanline after drawing.
            #expect(data[0] > 240 && data[2] < 10)
            let bottom = (199 * 100) * 4
            #expect(data[bottom] < 10 && data[bottom + 2] > 240)
            options.horizontal = true
            let horizontal = ImageProcessor.run(tool: .stitch, inputs: inputs.reversed(), options: options, destination: nil)
            let row = try decode(#require(horizontal.outputs.first))
            #expect(row.width == 200 && row.height == 100)
            let rowData = try pixels(row)
            #expect(rowData[2] > 240 && rowData[199 * 4] > 240)
            options.stitchEdge = 4000
            let large = ImageProcessor.run(tool: .stitch, inputs: inputs, options: options, destination: nil)
            #expect(large.failure == .dimensionsTooLarge && large.outputs.isEmpty)
        }
    }

    @Test("icon formats contain expected image sizes or a complete PNG size set")
    func icons() throws {
        try workspace { root in
            let file = root.appendingPathComponent("wide.png")
            try fixture(file)
            let inputs = try ImageProcessor.capture([file])
            for format in ImageOutputFormat.icons where ImageProcessor.writableFormats.contains(format) {
                var options = ImageJobOptions()
                options.format = format
                let result = ImageProcessor.run(tool: .icons, inputs: inputs, options: options, destination: nil)
                #expect(result.failure == nil)
                let output = try #require(result.outputs.first)
                if format == .pngSet {
                    for size in format.iconSizes {
                        let image = try decode(output.appendingPathComponent("icon_\(size)x\(size).png"))
                        #expect(image.width == size && image.height == size)
                        #expect(try pixels(image)[3] == 0)
                    }
                } else {
                    let source = try #require(CGImageSourceCreateWithURL(output as CFURL, nil))
                    var sizes = Set<Int>()
                    for index in 0..<CGImageSourceGetCount(source) {
                        let image = try #require(CGImageSourceCreateImageAtIndex(source, index, nil))
                        #expect(image.width == image.height)
                        sizes.insert(image.width)
                    }
                    #expect(sizes == Set(format.iconSizes))
                }
            }
        }
    }

    @Test("QR scanning reads separate literal UTF-8 payloads from an oriented image without writing",
          arguments: ["public.png", "public.jpeg"])
    func qrCodes(_ type: String) throws {
        try workspace { root in
            let file = root.appendingPathComponent(type == "public.png" ? "codes.png" : "codes.jpg")
            let values = ["https://example.invalid/qr?a=1&b=2", "  文件薄荷\n第二行  "]
            let canvas = try ImageOutput.context(width: 900, height: 450, white: true)
            canvas.interpolationQuality = .none
            let renderer = CIContext(options: [.useSoftwareRenderer: true])
            for (index, value) in values.enumerated() {
                let generator = CIFilter.qrCodeGenerator()
                generator.message = Data(value.utf8)
                let code = try #require(generator.outputImage)
                let pixels = try #require(renderer.createCGImage(code, from: code.extent))
                let edge = pixels.width * 10
                canvas.draw(pixels, in: CGRect(x: index * 450 + (450 - edge) / 2, y: (450 - edge) / 2,
                                               width: edge, height: edge))
            }
            let destination = try #require(CGImageDestinationCreateWithURL(file as CFURL, type as CFString, 1, nil))
            // A left rotation puts the right-hand code above the left-hand one.
            CGImageDestinationAddImage(destination, try #require(canvas.makeImage()), [kCGImagePropertyOrientation: 8] as CFDictionary)
            try #require(CGImageDestinationFinalize(destination))
            let original = try Data(contentsOf: file)
            let captured = try FileInfoSelection.capture([file])
            let decoded = try QRCodeScanner.scan(captured, in: [root])
            #expect(decoded == [values[1], values[0]])
            #expect(try Data(contentsOf: file) == original)
            #expect(try FileManager.default.contentsOfDirectory(atPath: root.path) == [file.lastPathComponent])
        }
    }

    @Test("QR scanning reads dark modules on transparency and ignores other barcode formats")
    func qrCodeTransparencyAndType() throws {
        try workspace { root in
            let generator = CIFilter.qrCodeGenerator()
            generator.message = Data("transparent QR".utf8)
            let colors = CIFilter.falseColor()
            colors.inputImage = generator.outputImage
            colors.color0 = .black
            colors.color1 = CIColor(red: 0, green: 0, blue: 0, alpha: 0)
            let qr = try #require(colors.outputImage).transformed(by: CGAffineTransform(scaleX: 10, y: 10))
            let barcode = CIFilter.code128BarcodeGenerator()
            barcode.message = Data("1234567890".utf8)
            let bars = try #require(barcode.outputImage).transformed(by: CGAffineTransform(scaleX: 4, y: 4))
            let renderer = CIContext(options: [.useSoftwareRenderer: true])
            for (name, image, expected) in [("qr", qr, ["transparent QR"]), ("bars", bars, [])] {
                let url = root.appendingPathComponent("\(name).png")
                try renderer.writePNGRepresentation(of: image, to: url, format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
                if name == "qr" {
                    let rgba = try pixels(decode(url))
                    let alpha = stride(from: 3, to: rgba.count, by: 4).map { rgba[$0] }
                    try #require(alpha.contains(0) && alpha.contains(255), "Fixture needs both transparent and opaque pixels")
                }
                let file = try FileInfoSelection.capture([url])
                let actual = try QRCodeScanner.scan(file, in: [root])
                #expect(actual == expected.map(Optional.some), "QR-only scan of \(name)")
            }
        }
    }

    @Test("QR scans distinguish empty images, bad data, replacement, scope loss and cancellation")
    func qrCodeFailures() throws {
        try workspace { root in
            let file = root.appendingPathComponent("blank.png")
            try fixture(file, width: 600, height: 400, color: CGColor(gray: 1, alpha: 1))
            let captured = try FileInfoSelection.capture([file])
            #expect(try QRCodeScanner.scan(captured, in: [root]).isEmpty)
            #expect(throws: FileInfoError.disabled) { try QRCodeScanner.scan(captured, in: []) }
            let token = FileDigestCancellation()
            token.cancel()
            #expect(throws: FileInfoError.cancelled) { try QRCodeScanner.scan(captured, in: [root], cancellation: token) }
            try Data("not an image".utf8).write(to: file, options: .atomic)
            #expect(throws: FileInfoError.changed) { try QRCodeScanner.scan(captured, in: [root]) }
            let invalid = try FileInfoSelection.capture([file])
            #expect(throws: ResourceError.unsupportedImage) { try QRCodeScanner.scan(invalid, in: [root]) }
            let animated = root.appendingPathComponent("animated.gif")
            try fixture(animated, frames: 2)
            let frames = try FileInfoSelection.capture([animated])
            #expect(throws: ResourceError.multipleFrames) { try QRCodeScanner.scan(frames, in: [root]) }
        }
    }

    @Test("OCR recognizes a synthetic image and TXT export does not overwrite")
    func ocr() throws {
        try workspace { root in
            let file = root.appendingPathComponent("text.png")
            try fixture(file, width: 800, height: 220, text: true)
            let result = ImageProcessor.run(tool: .ocr, inputs: try ImageProcessor.capture([file]), options: ImageJobOptions(), destination: nil)
            #expect(result.failure == nil)
            #expect(result.texts.first?.contains("FILEMINT") == true)
            #expect(result.texts.first?.contains("12345") == true)
            #expect(result.outputs.isEmpty)
            let first = try ImageProcessor.saveText("文字\nFILEMINT", in: root)
            let second = try ImageProcessor.saveText("Second", in: root)
            #expect(first != second)
            #expect(try String(contentsOf: first, encoding: .utf8) == "文字\nFILEMINT")
        }
    }

    // Source images can exceed the 16 MP working budget. Generate them
    // independently of ImageOutput.context and release them before decoding.
    private func largeFixture(_ file: URL, width: Int, height: Int, type: String) throws {
        try autoreleasepool {
            let context = try #require(CGContext(data: nil, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            let destination = try #require(CGImageDestinationCreateWithURL(file as CFURL, type as CFString, 1, nil))
            CGImageDestinationAddImage(destination, try #require(context.makeImage()), nil)
            try #require(CGImageDestinationFinalize(destination))
        }
    }

    @Test("OCR processes large square inputs within its automatic working-pixel budget")
    func largeSquareOCR() throws {
        try workspace { root in
            for edge in [4096, 5000] {
                try autoreleasepool {
                    let file = root.appendingPathComponent("square-\(edge).png")
                    try largeFixture(file, width: edge, height: edge, type: "public.png")
                    let original = try Data(contentsOf: file)
                    let inputs = try ImageProcessor.capture([file])
                    let result = ImageProcessor.run(tool: .ocr, inputs: inputs,
                        options: ImageJobOptions(), destination: nil)
                    #expect(result.failure == nil && !result.cancelled && result.completed == 1)
                    #expect(result.texts == [""] && result.outputs.isEmpty)
                    #expect(try Data(contentsOf: file) == original)
                }
            }
        }
    }

    @Test("Stopping between variants retains one completed copy and leaves no staging")
    func cancelBetweenSizes() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("source.png")
        try fixture(file)
        let inputs = try ImageProcessor.capture([file])
        let first = root.appendingPathComponent("source-20px.png")
        let task = Task {
            var options = ImageJobOptions()
            options.resizeEdges = [20, 40]
            return ImageProcessor.run(tool: .resize, inputs: inputs, options: options, destination: nil,
                canContinue: {
                    if FileManager.default.fileExists(atPath: first.path) { withUnsafeCurrentTask { $0?.cancel() } }
                    return true
                })
        }
        let result = await task.value
        #expect(result.cancelled && result.failure == nil && result.completed == 0 && result.outputs == [first])
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).sorted() == ["source-20px.png", "source.png"])
    }

    @Test("cancellation before processing creates no output")
    func cancellation() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("image.png")
        try fixture(file)
        let inputs = try ImageProcessor.capture([file])
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return ImageProcessor.run(tool: .convert, inputs: inputs, options: ImageJobOptions(), destination: nil)
        }
        let result = await task.value
        #expect(result.cancelled && result.outputs.isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path) == ["image.png"])
    }

    @Test("Limited volumes increment regular outputs and reject nonexclusive icon directories")
    func limitedVolumeOutput() throws {
        try workspace { root in
            let original = root.appendingPathComponent("image.png")
            try Data([11]).write(to: original)
            var publisher = StagedFilePublisher()
            publisher.rename = { _, _, _, _ in throw POSIXError(.ENOTSUP) }
            publisher.link = { _, _, _, _ in throw POSIXError(.ENOTSUP) }
            let directory = try ImageOutputDirectory(root)
            let output = try ImageOutput.publishStaged(in: directory, stem: "image", suffix: "png",
                inputs: [], canContinue: { true }, publisher: publisher) { stage in
                try stage.writeFile(stage.output) { _, handle in try handle.write(contentsOf: Data([22])) }
            }
            #expect(output.url.lastPathComponent == "image 2.png")
            try output.validate()
            #expect(try Data(contentsOf: original) == Data([11]))
            #expect(try Data(contentsOf: output.url) == Data([22]))
            try Data([33]).write(to: output.url, options: .atomic)
            #expect(throws: CocoaError.self) { try output.validate() }
            #expect(throws: ResourceError.unsupportedVolume) {
                try ImageOutput.publishStaged(in: directory, stem: "icons", suffix: "icons",
                    inputs: [], canContinue: { true }, publisher: publisher) { stage in
                    try stage.createIconDirectory()
                }
            }
            #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).count == 2)
        }
    }

    @Test("writer failure and permission changes remove only owned staging")
    func stagingCleanup() throws {
        try workspace { root in
            let sentinel = root.appendingPathComponent("keep.png")
            try Data("keep".utf8).write(to: sentinel)
            #expect(throws: ResourceError.encodingFailed) {
                try ImageOutput.publish(in: ImageOutputDirectory(root), stem: "failed", suffix: "png", inputs: [], canContinue: { true }) {
                    try Data("partial".utf8).write(to: $0)
                    throw ResourceError.encodingFailed
                }
            }
            #expect(throws: ResourceError.disabled) {
                try ImageOutput.publish(in: ImageOutputDirectory(root), stem: "disabled", suffix: "png", inputs: [], canContinue: { false }) {
                    try Data("complete but unpublished".utf8).write(to: $0)
                }
            }
            #expect(try FileManager.default.contentsOfDirectory(atPath: root.path) == ["keep.png"])
            #expect(try Data(contentsOf: sentinel) == Data("keep".utf8))
        }
    }

    @Test("OCR save checks current policy before staging and again at publication")
    func ocrSavePolicy() throws {
        try workspace { root in
            for allowedCalls in [0, 1] {
                let count = OSAllocatedUnfairLock(initialState: 0)
                #expect(throws: ResourceError.disabled) {
                    try ImageProcessor.saveText("edited", in: root) {
                        count.withLock { $0 += 1; return $0 <= allowedCalls }
                    }
                }
                #expect(count.withLock { $0 } == allowedCalls + 1)
                let remaining = try FileManager.default.contentsOfDirectory(atPath: root.path)
                #expect(remaining.isEmpty)
            }
        }
    }

    @Test("failed exports never recursively erase unrelated files in staging")
    func foreignStagingEntries() throws {
        try workspace { root in
            var sentinel: URL?
            #expect(throws: ResourceError.encodingFailed) {
                try ImageOutput.publishStaged(in: ImageOutputDirectory(root), stem: "icons", suffix: "icons", inputs: [], canContinue: { true }) { stage in
                    try stage.createIconDirectory()
                    let first = stage.output.appendingPathComponent("icon_16x16.png")
                    try stage.writeFile(first) { _, handle in try handle.write(contentsOf: Data([1])) }
                    let other = stage.output.appendingPathComponent("other")
                    try Data([2]).write(to: other)
                    sentinel = other
                }
            }
            let other = try #require(sentinel)
            #expect(try Data(contentsOf: other) == Data([2]))
            #expect(try FileManager.default.contentsOfDirectory(atPath: other.deletingLastPathComponent().path) == ["other"])
        }
    }

    @Test("failed writers cannot claim a different file that appeared at the staged name")
    func replacedDuringFailure() throws {
        try workspace { root in
            var sentinel: URL?
            #expect(throws: ResourceError.encodingFailed) {
                try ImageOutput.publish(in: ImageOutputDirectory(root), stem: "failed", suffix: "png", inputs: [], canContinue: { true }) { output in
                    try Data([9]).write(to: output, options: .atomic)
                    sentinel = output
                    throw ResourceError.encodingFailed
                }
            }
            let kept = try #require(sentinel)
            #expect(try Data(contentsOf: kept) == Data([9]))
        }
    }

    @Test("a staged image replaced at the policy checkpoint is neither published nor removed")
    func replacedStagedImage() throws {
        try workspace { root in
            let saved = OSAllocatedUnfairLock<URL?>(initialState: nil)
            #expect(throws: FileMoveError.sourceChanged) {
                try ImageOutput.publish(in: ImageOutputDirectory(root), stem: "test", suffix: "png", inputs: [], canContinue: {
                    guard let file = saved.withLock({ $0 }) else { return false }
                    return (try? Data([2]).write(to: file, options: .atomic)) != nil
                }) { file in
                    try Data([1]).write(to: file)
                    saved.withLock { $0 = file }
                }
            }
            let file = try #require(saved.withLock { $0 })
            #expect(try Data(contentsOf: file) == Data([2]))
            #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent("test.png").path))
        }
    }

    @Test("partial batches report completed outputs; empty OCR is not failure")
    func partialAndEmpty() throws {
        try workspace { root in
            let a = root.appendingPathComponent("a.png"), b = root.appendingPathComponent("b.png")
            try fixture(a, color: CGColor(gray: 1, alpha: 1))
            try Data("not an image".utf8).write(to: b)
            let partial = ImageProcessor.run(tool: .convert, inputs: try ImageProcessor.capture([a, b]), options: ImageJobOptions(), destination: nil)
            #expect(partial.completed == 1 && partial.outputs.count == 1 && partial.failure == .unsupportedImage)
            let empty = ImageProcessor.run(tool: .ocr, inputs: try ImageProcessor.capture([a]), options: ImageJobOptions(), destination: nil)
            #expect(empty.failure == nil && empty.texts == [""] && empty.completed == 1)
        }
    }

    @Test("Batch exports isolate empty and oversized inputs before preview or decoding")
    func exportSizeFailures() throws {
        try workspace { root in
            let files = ["first", "empty", "large", "last"].map { root.appendingPathComponent($0 + ".png") }
            try fixture(files[0])
            try fixture(files[3])
            try Data().write(to: files[1])
            try Data().write(to: files[2])
            let handle = try FileHandle(forWritingTo: files[2])
            try handle.truncate(atOffset: UInt64(ResourceToolsPolicy.maximumInputBytes) + 1)
            try handle.close()
            for tool in [ResourceTool.compress, .convert, .resize] {
                let inputs = try ImageProcessor.capture(files, tool: tool)
                for input in inputs[1...2] {
                    #expect(throws: ResourceError.inputTooLarge) { try ImageProcessor.preview(input) }
                }
                let result = ImageProcessor.run(tool: tool, inputs: inputs, options: .init(), destination: nil)
                #expect(result.completed == 2 && result.outputs.count == 2)
                #expect(result.failures == [files[1]: .inputTooLarge, files[2]: .inputTooLarge])
                let retry = ImageProcessor.run(tool: tool, inputs: inputs, options: .init(), destination: nil, retrying: result)
                #expect(retry.outputs == result.outputs && retry.failures == result.failures)
                #expect(try retry.validatedOutputs() == result.outputs)
            }
            #expect(throws: ResourceError.inputTooLarge) { try ImageProcessor.capture(files, tool: .stitch) }
        }
    }

    @Test("A substituted middle source fails independently at Finder intake, run and retry")
    func substitutedBatchInput() throws {
        try workspace { root in
            let files = ["first", "middle", "last"].map { root.appendingPathComponent($0 + ".png") }
            for url in files { try fixture(url) }
            let inputs = try ImageProcessor.capture(files, tool: .convert)
            let expected = inputs.map(\.item)
            let replacement = try Data(contentsOf: files[0])
            try replacement.write(to: files[1], options: .atomic)
            let queued = try ImageProcessor.capture(files, expected: expected, tool: .convert)
            #expect(throws: ResourceError.sourceChanged) { try ImageProcessor.preview(queued[1]) }
            #expect(throws: ResourceError.sourceChanged) {
                try ImageProcessor.capture(files, expected: expected.reversed(), tool: .convert)
            }
            for batch in [inputs, queued] {
                let result = ImageProcessor.run(tool: .convert, inputs: batch, options: .init(), destination: nil)
                #expect(result.completed == 2 && result.outputs.count == 2)
                #expect(result.failures == [files[1]: .sourceChanged])
                #expect(result.unfinished.map(\.url) == [files[1]])
                let retry = ImageProcessor.run(tool: .convert, inputs: batch, options: .init(), destination: nil,
                                               retrying: result)
                #expect(retry.failures == result.failures && retry.outputs == result.outputs)
            }
            #expect(try Data(contentsOf: files[1]) == replacement)
            #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent("middle-convert.png").path))
        }
    }

    @Test("encoded byte limit rejects a sparse oversized input without reading its contents")
    func sizeLimit() throws {
        try workspace { root in
            let file = root.appendingPathComponent("large.png")
            try Data([0]).write(to: file)
            let handle = try FileHandle(forWritingTo: file)
            defer { try? handle.close() }
            try handle.truncate(atOffset: UInt64(ResourceToolsPolicy.maximumInputBytes) + 1)
            #expect(throws: ResourceError.inputTooLarge) { try ImageProcessor.capture([file]) }
            let captured = try FileInfoSelection.capture([file])
            #expect(throws: ResourceError.inputTooLarge) { try QRCodeScanner.scan(captured, in: [root]) }
        }
    }
}
