import Foundation
import Testing
import FileMintCore

@Suite("Resource tool policies")
struct ResourceToolsTests {
    @Test("JPEG caps are explicit, bounded and only valid for compression")
    func jpegLimits() throws {
        var options = ImageJobOptions()
        #expect(options.jpegLimit == nil)
        for invalid in [JPEGSizeLimit(kilobytes: 0), .init(kilobytes: Int.max),
                        .init(minimumQuality: 9), .init(minimumQuality: 101),
                        .init(longestEdge: 0), .init(longestEdge: 16_385)] {
            options.jpegLimit = invalid
            #expect(throws: ResourceError.invalidOptions) { try options.validate(for: .compress) }
        }
        options.jpegLimit = .init(kilobytes: 65_536, minimumQuality: 100, longestEdge: 16_384)
        try options.validate(for: .compress)
        #expect(throws: ResourceError.invalidOptions) { try options.validate(for: .resize) }
    }

    @Test("Personal export recipes persist only active settings and reject stale, duplicate and damaged stores")
    func exportPresets() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ImageExportPresetStore(tool: .compress, directory: root)
        #expect(try store.load().isEmpty)
        var options = ImageJobOptions()
        options.jpegLimit = .init(kilobytes: 450, minimumQuality: 25, longestEdge: 1200)
        options.resizeEdges = [30, 60]
        let preset = try ImageExportPreset(name: "  Web ", tool: .compress, options: options)
        try store.save([preset], replacing: [])
        let saved = try #require(store.load().first)
        #expect(saved.name == "Web" && saved.options.jpegLimit == options.jpegLimit)
        #expect(saved.options.resizeEdges == [1920])
        let other = try ImageExportPreset(name: "web", tool: .compress, options: .init())
        #expect(throws: PresetStoreError.duplicateName) { try store.save([preset, other], replacing: [preset]) }
        #expect(throws: PresetStoreError.changed) { try store.save([], replacing: []) }
        try store.save([other], replacing: [preset])
        #expect(try store.load() == [other])
        try store.save([], replacing: [other])
        #expect(try store.load().isEmpty)
        options.jpegLimit = nil
        options.format = .jpeg
        options.quality = 0.45
        for tool in [ResourceTool.convert, .resize] {
            let library = ImageExportPresetStore(tool: tool, directory: root)
            let item = try ImageExportPreset(name: "Banner", tool: tool, options: options)
            try library.save([item], replacing: [])
            let fresh = try #require(library.load().first)
            #expect(fresh.options.format == .jpeg && fresh.options.quality == 0.45)
            #expect(fresh.options.resizeEdges == (tool == .resize ? [30, 60] : [1920]))
            #expect(throws: (any Error).self) { try library.save([preset], replacing: [item]) }
        }
        let damaged = Data("broken".utf8)
        try damaged.write(to: store.file)
        #expect(throws: PresetStoreError.unavailable) { try store.save([preset], replacing: []) }
        #expect(try Data(contentsOf: store.file) == damaged)
    }

    @Test("explicit app selections are independent of Finder switches and folder scope")
    func appSelection() {
        let images = [URL(fileURLWithPath: "/chosen/a.png"), URL(fileURLWithPath: "/chosen/b.jpg")]
        let preferences = FileMintPreferences.default
        #expect(ResourceToolsPolicy.availableTools(selection: images, isItemMenu: true, preferences: preferences).isEmpty)
        #expect(ResourceToolsPolicy.allowsAppSelection(images, tool: .stitch))
        #expect(!ResourceToolsPolicy.allowsAppSelection([images[0]], tool: .stitch))
        #expect(!ResourceToolsPolicy.allowsAppSelection([images[0], images[0]], tool: .convert))
        #expect(!ResourceToolsPolicy.allowsAppSelection([URL(string: "https://example.com/a.png")!], tool: .convert))
        #expect(!ResourceToolsPolicy.allowsAppSelection([URL(fileURLWithPath: "/chosen/a.webp")], tool: .convert))
    }

    @Test("old preferences leave resources off and preserve saved settings")
    func migration() throws {
        let old = try JSONDecoder().decode(FileMintPreferences.self, from: Data(#"{"language":"zh-Hans","showMenuBar":false}"#.utf8))
        #expect(!old.resourceTools.isEnabled)
        #expect(old.resourceTools.enabledTools.count == 7)
        #expect(old.language == .chinese && !old.showMenuBar)
        var preferences = old
        preferences.resourceTools.enabledTools = [.ocr]
        let roundTrip = try JSONDecoder().decode(FileMintPreferences.self, from: JSONEncoder().encode(preferences))
        #expect(roundTrip.resourceTools.enabledTools == [.ocr])
        #expect(!roundTrip.resourceTools.isEnabled)
        let savedSix = Data(#"{"isEnabled":true,"enabledTools":["convert","compress","resize","icons","stitch","ocr"]}"#.utf8)
        let migrated = try JSONDecoder().decode(ResourceToolsPreferences.self, from: savedSix)
        #expect(migrated.isEnabled && !migrated.enabledTools.contains(.removeMetadata))
    }

    @Test("menu scope includes all selected image names and no unrelated resources")
    func scope() {
        let root = URL(fileURLWithPath: "/fixture", isDirectory: true)
        var preferences = FileMintPreferences.default
        preferences.monitoredFolderURLs = [root]
        preferences.resourceTools.isEnabled = true
        let a = root.appendingPathComponent("A.PNG"), b = root.appendingPathComponent("B.heic")
        #expect(ResourceToolsPolicy.availableTools(selection: [a], isItemMenu: true, preferences: preferences).count == 6)
        #expect(ResourceToolsPolicy.availableTools(selection: [a], isItemMenu: true, preferences: preferences).contains(.removeMetadata))
        #expect(!ResourceToolsPolicy.allowsAppSelection([root.appendingPathComponent("a.gif")], tool: .removeMetadata))
        #expect(ResourceToolsPolicy.availableTools(selection: [a, b], isItemMenu: true, preferences: preferences).contains(.stitch))
        for selection in [[a, a], [a, root.appendingPathComponent("b.webp")], [a, root.appendingPathComponent("b.pdf")],
                          [a, URL(fileURLWithPath: "/outside/b.png")], [root.appendingPathComponent("folder.png", isDirectory: true)]] {
            #expect(ResourceToolsPolicy.availableTools(selection: selection, isItemMenu: true, preferences: preferences).isEmpty)
        }
        #expect(ResourceToolsPolicy.availableTools(selection: [a], isItemMenu: false, preferences: preferences).isEmpty)
        preferences.resourceTools.enabledTools = []
        #expect(ResourceToolsPolicy.availableTools(selection: [a], isItemMenu: true, preferences: preferences).isEmpty)
    }

    @Test("resource action snapshots and tickets preserve captured selection and expire")
    func tickets() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let urls = [root.appendingPathComponent("a.png"), root.appendingPathComponent("b.png")]
        for url in urls { try Data([1]).write(to: url) }
        let request = try FileOperationRequest.resource(tool: .stitch, selection: urls)
        let store = FileOperationTicketStore(directory: root)
        let now = Date(timeIntervalSince1970: 1000)
        let ticket = try store.enqueue(request, now: now)
        #expect(try store.consume(ticket, now: now) == request)
        #expect(try store.consume(ticket, now: now) == nil)
        let expired = try store.enqueue(request, now: now)
        #expect(try store.consume(expired, now: now.addingTimeInterval(61)) == nil)
        #expect(try store.consume(URL(string: "filemint://move?path=/fixture/a.png")!, now: now) == nil)
        var registry = FileMenuActionRegistry()
        let id = registry.register([FileMenuAction(directory: root, resourceTool: .stitch, selection: urls)])[0]
        #expect(registry.takeAction(for: id)?.selection == urls)
    }

    @Test("resize never enlarges and dimensions reject overflow before allocation")
    func dimensions() throws {
        #expect(try ImageDimensions(width: 4000, height: 3000).fitting(longestEdge: 1000) == ImageDimensions(width: 1000, height: 750))
        #expect(try ImageDimensions(width: 80, height: 40).fitting(longestEdge: 1000) == ImageDimensions(width: 80, height: 40))
        for size in [ImageDimensions(width: Int.max, height: 2), ImageDimensions(width: 0, height: 1),
                     ImageDimensions(width: 5000, height: 5000)] {
            #expect(throws: ResourceError.dimensionsTooLarge) { try size.validate() }
        }
        #expect(throws: ResourceError.invalidOptions) { try ImageDimensions(width: 40, height: 20).fitting(longestEdge: 0) }
    }

    @Test("OCR automatically fits edge and pixel budgets without changing explicit resize targets")
    func ocrDimensions() throws {
        let cases = [
            (4000, 4000, 4000, 4000), // Exactly the working-pixel limit.
            (4096, 4096, 4000, 4000),
            (5000, 5000, 4000, 4000),
            (8000, 8000, 4000, 4000), // Exactly the source-pixel limit.
            (8000, 1000, 4096, 512),
            (1000, 8000, 512, 4096),
            (64_000_000, 1, 4096, 1),
            (80, 40, 80, 40),
            (4096, 3906, 4096, 3906),
            (4096, 3907, 4095, 3906) // A rounded-up short edge must still fit.
        ]
        for (width, height, expectedWidth, expectedHeight) in cases {
            let result = try ImageDimensions(width: width, height: height).fittingForOCR()
            #expect(result == ImageDimensions(width: expectedWidth, height: expectedHeight))
        }
        #expect(throws: ResourceError.dimensionsTooLarge) {
            try ImageDimensions(width: 8000, height: 8001).fittingForOCR()
        }
        #expect(throws: ResourceError.dimensionsTooLarge) {
            try ImageDimensions(width: 5000, height: 5000).fitting(longestEdge: 4096)
        }
    }

    @Test("Resize lists preserve order, merge effective sizes and reject ambiguous or excessive work")
    func resizeSets() throws {
        #expect(ImageJobOptions.parseResizeEdges(" 480，960, 1920 ") == [480, 960, 1920])
        #expect(ImageJobOptions.parseResizeEdges("1,2,3,4,16384") == [1, 2, 3, 4, 16384])
        for input in ["", "0", "-1", "+40", "30.5", "40,", "40，，50", "40,040", "1,2,3,4,5,6",
                      "1, 16385", "4 80", "80px", "480\n960", String(repeating: "1", count: 129)] {
            #expect(ImageJobOptions.parseResizeEdges(input) == nil)
        }
        var options = ImageJobOptions()
        options.resizeEdges = [1920, 480, 960, 800]
        #expect(try options.resizeTargets(for: .init(width: 300, height: 800)) == [800, 480])
        #expect(try options.resizeTargets(for: .init(width: 100, height: 50)) == [100])
        options.resizeEdges = [480, 4100]
        #expect(throws: ResourceError.dimensionsTooLarge) {
            try options.resizeTargets(for: .init(width: 5000, height: 5000))
        }
        for bad in [[], [1, 1], [2, 0], [1, 2, 3, 4, 5, 6], [16385]] {
            options.resizeEdges = bad
            #expect(throws: ResourceError.invalidOptions) { try options.validate(for: .resize) }
        }
        let stem = ResourceToolsPolicy.resizeStem(String(repeating: "图", count: 80), edge: 1920)
        #expect(ResourceToolsPolicy.outputName(stem: stem, suffix: "jpg", number: 2).hasSuffix("-1920px 2.jpg"))
        #expect(try ImageDimensions(width: 100, height: 50).fitting(longestEdge: 29) == .init(width: 29, height: 14))
    }

    @Test("Resize checks a rounded short edge without rejecting a valid near-square target")
    func resizeRounding() throws {
        var options = ImageJobOptions()
        options.resizeEdges = [100, 4001]
        for source in [ImageDimensions(width: 6001, height: 5999), ImageDimensions(width: 5999, height: 6001)] {
            #expect(throws: ResourceError.dimensionsTooLarge) { try options.resizeTargets(for: source) }
        }
        let source = ImageDimensions(width: 5201, height: 5199)
        #expect(try options.resizeTargets(for: source) == [100, 4001])
        var checked: [Int] = []
        #expect(throws: ResourceError.dimensionsTooLarge) {
            try options.resizeTargets(for: source) { edge in
                checked.append(edge)
                throw ResourceError.dimensionsTooLarge
            }
        }
        #expect(checked == [4001])
    }

    @Test("stitch layout follows orientation and rejects oversized combined canvas")
    func layout() throws {
        let inputs = [ImageDimensions(width: 400, height: 200), ImageDimensions(width: 100, height: 200)]
        #expect(try ImageStitchLayout(inputs: inputs, edge: 100, horizontal: false).canvas == ImageDimensions(width: 100, height: 250))
        #expect(try ImageStitchLayout(inputs: inputs, edge: 100, horizontal: true).canvas == ImageDimensions(width: 250, height: 100))
        #expect(throws: ResourceError.dimensionsTooLarge) {
            try ImageStitchLayout(inputs: Array(repeating: ImageDimensions(width: 1000, height: 1000), count: 20), edge: 1000, horizontal: false)
        }
    }

    @Test("options reject invalid formats and non-finite quality")
    func options() {
        var options = ImageJobOptions()
        options.quality = .nan
        #expect(throws: ResourceError.invalidOptions) { try options.validate(for: .convert) }
        options = ImageJobOptions()
        options.format = .icns
        #expect(throws: ResourceError.invalidOptions) { try options.validate(for: .resize) }
        #expect(!ImageOutputFormat.allCases.contains { $0.rawValue == "webp" })
    }
}
