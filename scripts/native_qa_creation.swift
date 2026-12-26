import AppKit
import FileMintCore
import FileMintImages
import ImageIO

private struct BackgroundCreationFailure: Error {
    let reason: String
}

/// Exercise capture and publication without constructing a creation panel.
@MainActor
func checkBackgroundCreation(settings: PreferencesModel, root: URL) async throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    let mountainURL = root.appendingPathComponent("Mountain.png")
    let mountain = try Data(contentsOf: mountainURL)
    let lake = try Data(contentsOf: root.appendingPathComponent("Lake.png"))

    // A copied file may also carry a bitmap. The file reference must win.
    let item = NSPasteboardItem()
    guard item.setString(mountainURL.absoluteString, forType: .fileURL),
          item.setData(mountain, forType: .png), board.writeObjects([item]) else {
        throw BackgroundCreationFailure(reason: "Could not prepare the file-reference fixture")
    }
    do {
        _ = try await settings.captureClipboardImage(from: board)
        throw BackgroundCreationFailure(reason: "File reference was accepted as a clipboard image")
    } catch ClipboardImageError.unsupported {}

    board.clearContents()
    guard board.setData(mountain, forType: .png) else { throw BackgroundCreationFailure(reason: "Image seed failed") }
    let originalCount = board.changeCount
    let capture = try await settings.captureClipboardImage(from: board)
    guard board.changeCount == originalCount, capture.width == 1600, capture.height == 1000 else {
        throw BackgroundCreationFailure(reason: "Capture changed the pasteboard or image dimensions")
    }
    board.clearContents()
    guard board.setData(lake, forType: .png) else { throw BackgroundCreationFailure(reason: "Image replacement failed") }
    let replacementCount = board.changeCount

    // The two 1600 × 1000 fixtures differ in the blue channel inside the first
    // mountain. Compare against the input pixels, allowing for JPEG rounding.
    func blueSample(_ bytes: Data, type: String) throws -> CGFloat {
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
              CGImageSourceGetType(source) as String? == type, CGImageSourceGetCount(source) == 1,
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              image.width == 1600, image.height == 1000,
              let color = NSBitmapImageRep(cgImage: image).colorAt(x: 500, y: 500)?.usingColorSpace(.sRGB) else {
            throw BackgroundCreationFailure(reason: "Unexpected image encoding, size or pixel data")
        }
        return color.blueComponent
    }
    let original = try blueSample(mountain, type: "public.png")
    guard abs(try blueSample(lake, type: "public.png") - original) > 0.08 else {
        throw BackgroundCreationFailure(reason: "Clipboard fixtures must contain distinguishable pixels")
    }

    let directory = root.appendingPathComponent("clipboard-\(UUID())", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    let occupied = directory.appendingPathComponent("Photo.v2.JPEG")
    try lake.write(to: occupied, options: .withoutOverwriting)
    let assets = settings.documentTemplates
    for (suffix, expectedName, type) in [("JPEG", "Photo.v2 2.JPEG", "public.jpeg"), ("png", "Photo.v2.png", "public.png")] {
        let bytes = try await Task.detached {
            let payload = try capture.data(forExtension: suffix)
            let template = FileTemplate(id: "custom", displayName: "Custom", suggestedFileName: "Photo.v2." + suffix,
                                        group: "Custom", content: "", rank: 0, fileExtension: suffix)
            let request = FileCreationRequest(destinationDirectory: directory, template: template,
                                              collisionStrategy: .increment, fileData: payload)
            let result = try FileCreationService(documentTemplates: assets).createFile(request)
            let expected = directory.appendingPathComponent(expectedName)
            guard result.createdURL == expected, result.contentKind == .binary,
                  result.usedCollisionFallback == (suffix == "JPEG"), let identity = result.identity else {
                throw BackgroundCreationFailure(reason: "Unexpected image publication receipt")
            }
            try identity.validate(expected)
            let saved = try Data(contentsOf: expected)
            guard saved == payload, suffix != "png" || saved == capture.png else {
                throw BackgroundCreationFailure(reason: "Publication changed the encoded bytes")
            }
            return saved
        }.value
        guard abs(try blueSample(bytes, type: type) - original) < 0.04 else {
            throw BackgroundCreationFailure(reason: "Output did not use the frozen image")
        }
    }
    guard board.changeCount == replacementCount, board.data(forType: .png) == lake,
          try Data(contentsOf: occupied) == lake, try Data(contentsOf: mountainURL) == mountain,
          try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
            == ["Photo.v2 2.JPEG", "Photo.v2.JPEG", "Photo.v2.png"] else {
        throw BackgroundCreationFailure(reason: "Clipboard, source, occupied name or output set changed")
    }
    print("PASS background creation: private clipboard capture, PNG and JPEG copies, dimensions and numbered collision")
}
