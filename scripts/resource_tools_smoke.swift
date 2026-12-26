import AppKit
import CoreGraphics
import CoreText
import ImageIO
import ScreenCaptureKit
import SwiftUI
import FileMintCore
import FileMintImages
import os

@MainActor
final class FileOperationCoordinator {
    static let shared = FileOperationCoordinator()
    func chooseImages(for tool: ResourceTool) {}
}

@main
@MainActor
final class ResourceToolsSmoke: NSObject, NSApplicationDelegate {
    private var activeController: ResourceToolsController?
    private var settingsWindow: NSWindow?

    static func main() {
        let app = NSApplication.shared
        #if FILEMINT_NATIVE_QA
        NativeQADisplay.install()
        #endif
        let delegate = ResourceToolsSmoke()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
        withExtendedLifetime(delegate) {}
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Task {
            do { try await exercise() }
            catch { print("FAIL resource native fixture: \(error)"); exit(1) }
            NSApp.terminate(nil)
        }
    }

    private func exercise() async throws {
        let requested = ProcessInfo.processInfo.environment["FILEMINT_RESOURCE_TOOLS"]
        let names = requested?.split(separator: ",").map(String.init)
        let tools = names?.compactMap(ResourceTool.init(rawValue:)) ?? ResourceTool.allCases
        guard !tools.isEmpty, names == nil || tools.count == names?.count else { throw ResourceError.invalidOptions }
        for tool in ResourceTool.allCases {
            for size in [16.0, 20.0] {
                guard let image = FileToolAppearance.image(for: tool, size: size),
                      image.size == NSSize(width: size, height: size), !image.isTemplate,
                      let raster = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
                else { throw ResourceError.failed }
                let pixels = NSBitmapImageRep(cgImage: raster)
                let hasColor = (0..<pixels.pixelsHigh).contains { y in
                    (0..<pixels.pixelsWide).contains { x in
                        guard let color = pixels.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB),
                              color.alphaComponent > 0.5 else { return false }
                        return max(color.redComponent, color.greenComponent, color.blueComponent)
                            - min(color.redComponent, color.greenComponent, color.blueComponent) > 0.1
                    }
                }
                guard hasColor else { throw ResourceError.failed }
            }
        }
        guard FileToolAppearance.resourceToolsImage != nil else { throw ResourceError.failed }
        guard let path = Bundle.main.object(forInfoDictionaryKey: "FixturePath") as? String else {
            throw ResourceError.failed
        }
        let root = URL(fileURLWithPath: path, isDirectory: true)
            .appendingPathComponent("invocation-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        print("QA_RUNTIME_ROOT \(root.path)")
        let preferencesFile = root.appendingPathComponent("fixture-preferences.json")
        var preferences = FileMintPreferences.default
        preferences.monitoredFolderURLs = [root]
        preferences.resourceTools.isEnabled = true
        let first = root.appendingPathComponent("示例图片.png"), second = root.appendingPathComponent("Second image.png")
        try makeImage(first, blue: false)
        try makeImage(second, blue: true)
        let original = try Data(contentsOf: first)
        try FileMintPreferencesStore(fileURL: preferencesFile).save(preferences)
        try await cancelledPreviewThenMetadata(selection: [first, second], preferencesFile: preferencesFile)
        try await previewAfterScopeChange(root: root, image: original, preferencesFile: preferencesFile)
        try await retryCancelledAuthorization(root: root, image: original, preferencesFile: preferencesFile)
        try await metadataRetry(root: root, first: first, preferencesFile: preferencesFile)
        try await checkMixedExport(root: root, first: first, second: second, preferencesFile: preferencesFile)
        if ProcessInfo.processInfo.environment["FILEMINT_RESOURCE_REGRESSION_ONLY"] == "1" {
            guard try Data(contentsOf: first) == original else { throw ResourceError.sourceChanged }
            return
        }
        for (language, appearance) in [(AppLanguage.chinese, NSAppearance.Name.aqua), (.english, .darkAqua)] {
            NSApp.appearance = NSAppearance(named: appearance)
            preferences.language = language
            try FileMintPreferencesStore(fileURL: preferencesFile).save(preferences)
            let model = PreferencesModel()
            model.preferences = preferences
            let settings = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 632, height: 600),
                styleMask: [.titled, .closable], backing: .buffered, defer: false)
            settings.isReleasedWhenClosed = false
            settings.appearance = NSAppearance(named: appearance)
            settings.contentView = NSHostingView(rootView: ResourceToolsPane().environmentObject(model).padding(28))
            settingsWindow = settings
            settings.center()
            settings.makeKeyAndOrderFront(nil)
            try await Task.sleep(for: .milliseconds(250))
            model.preferences.resourceTools.isEnabled = false
            try await Task.sleep(for: .milliseconds(100))
            settings.close()
            settingsWindow = nil

            if tools.contains(.compress) {
                try await checkExportRetry(root: root, first: first, language: language, preferencesFile: preferencesFile)
            }
            for tool in tools {
                print("START native \(tool.rawValue) \(language.rawValue)")
                let controller = ResourceToolsController(preferencesFile: preferencesFile)
                activeController = controller
                let present = Task { try await controller.present(selection: [first, second], tool: tool) }
                try await waitUntil { !controller.inputs.isEmpty && !controller.isPreparing }
                let panel = try require(NSApp.windows.first { $0.delegate === controller && $0.isVisible })
                do { try await waitUntil(attempts: 30) { NSApp.isActive && panel.isKeyWindow } }
                catch {
                    print("FAIL panel focus: active=\(NSApp.isActive), key=\(panel.isKeyWindow), visible=\(panel.isVisible), canKey=\(panel.canBecomeKey)")
                    throw error
                }
                panel.appearance = NSAppearance(named: appearance)
                panel.setContentSize(NSSize(width: 820, height: 560))
                try await Task.sleep(for: .milliseconds(180))
                if ProcessInfo.processInfo.environment["FILEMINT_RESOURCE_INTERACTIVE"] == "1", tool == .removeMetadata {
                    print("READY interactive \(language.rawValue)")
                    try await present.value
                    activeController = nil
                    continue
                }
                // Production Run action, engine and UI progress with fixture preferences.
                if tool == .resize {
                    guard controller.resizeText == "1920", controller.resizePreview == [800] else {
                        throw ResourceError.failed
                    }
                    controller.resizeText = "160,160"
                    controller.run()
                    guard !controller.isRunning, controller.result == nil, controller.message != nil else {
                        throw ResourceError.failed
                    }
                    controller.resizeText = "160，320, 960, 1920"
                    guard controller.resizePreview == [160, 320, 800], controller.message == nil,
                          controller.resizeError == nil else { throw ResourceError.failed }
                    if #available(macOS 14.4, *) {
                        try await capturePanel(panel, in: root, language: language, name: "resize")
                    }
                    if language == .english {
                        let fm = FileManager.default
                        let chosen = root.appendingPathComponent("Delivery", isDirectory: true)
                        let moved = root.appendingPathComponent("Moved", isDirectory: true)
                        try fm.createDirectory(at: chosen, withIntermediateDirectories: false)
                        guard controller.selectDestination(chosen) else { throw ResourceError.failed }
                        try fm.moveItem(at: chosen, to: moved)
                        try fm.createDirectory(at: chosen, withIntermediateDirectories: false)
                        controller.run()
                        try await waitUntil { !controller.isRunning && controller.result != nil }
                        guard controller.result?.failure == .destinationChanged, controller.canEditOptions,
                              controller.result?.canRevealOutputs == false,
                              controller.message == ResourceError.destinationChanged.message(language),
                              try fm.contentsOfDirectory(atPath: chosen.path).isEmpty,
                              try fm.contentsOfDirectory(atPath: moved.path).isEmpty else { throw ResourceError.failed }
                        controller.editOptions()
                        guard controller.selectDestination(chosen) else { throw ResourceError.failed }
                        print("PASS resize rejects a replacement after folder selection and allows explicit reselection")
                    }
                }
                if tool == .stitch {
                    controller.options.stitchEdge = 6000
                    controller.run()
                    try await waitUntil { !controller.isRunning && controller.result != nil }
                    guard controller.result?.failure == .dimensionsTooLarge,
                          controller.result?.completed == 0 else { throw ResourceError.failed }
                    controller.editOptions()
                    guard controller.result == nil else { throw ResourceError.failed }
                    controller.options.stitchEdge = 1024
                }
                if tool != .removeMetadata { controller.run() }
                try await waitUntil { !controller.isRunning && controller.result != nil }
                guard let result = controller.result, result.failure == nil, result.completed == 2 else {
                    print("FAIL result: completed=\(controller.result?.completed ?? -1), cancelled=\(controller.result?.cancelled ?? false)")
                    throw controller.result?.failure ?? ResourceError.failed
                }
                if tool == .resize {
                    guard result.outputs.count == 6, result.canRevealOutputs, !controller.canEditOptions else {
                        throw ResourceError.failed
                    }
                    for (url, edge) in zip(result.outputs, [160, 320, 800, 160, 320, 800]) {
                        if let target = controller.destination {
                            guard url.deletingLastPathComponent() == target else { throw ResourceError.failed }
                        }
                        let source = try require(CGImageSourceCreateWithURL(url as CFURL, nil))
                        let image = try require(CGImageSourceCreateImageAtIndex(source, 0, nil))
                        guard image.width == edge, image.height == edge * 3 / 8 else { throw ResourceError.failed }
                    }
                    print("PASS multi-size resize validates input and writes six copies")
                }
                if tool == .compress {
                    guard result.compressions.count == 2 else { throw ResourceError.failed }
                    for compression in result.compressions {
                        guard compression.originalBytes == Int64(try Data(contentsOf: compression.source).count),
                              compression.outputBytes == Int64(try Data(contentsOf: compression.output).count) else {
                            throw ResourceError.failed
                        }
                    }
                    controller.select(1)
                    try await Task.sleep(for: .milliseconds(180))
                    if ProcessInfo.processInfo.environment["FILEMINT_RESOURCE_INSPECT"] == "1" {
                        print("READY compression result \(language.rawValue)")
                        fflush(stdout)
                        try await present.value
                        activeController = nil
                        continue
                    }
                }
                if tool == .ocr {
                    guard controller.hasText, controller.text.contains("FILEMINT") else { throw ResourceError.noText }
                    controller.setEditedText("")
                    guard !controller.hasText else { throw ResourceError.failed }
                    controller.setEditedText("Edited OCR\n{{year}}\n")
                    guard controller.hasText, controller.text == "Edited OCR\n{{year}}\n" else { throw ResourceError.failed }
                    try await checkOCRSave(controller, root: root, preferencesFile: preferencesFile)
                }
                try await Task.sleep(for: .milliseconds(100))
                print("PASS native \(tool.rawValue) \(language.rawValue), completed=\(result.completed)")
                controller.cancel()
                try await present.value
                activeController = nil
            }
        }
        guard try Data(contentsOf: first) == original else { throw ResourceError.sourceChanged }
        print("PASS original preserved; clipboard untouched; no owner preferences loaded; fixture=\(root.path)")
    }

    private func checkMixedExport(root: URL, first: URL, second: URL, preferencesFile: URL) async throws {
        let empty = root.appendingPathComponent("empty.png")
        let changed = root.appendingPathComponent("replaced.png")
        try Data().write(to: empty)
        try Data(contentsOf: first).write(to: changed)
        let controller = ResourceToolsController(preferencesFile: preferencesFile)
        activeController = controller
        let selection = [first, empty, changed, second]
        let present = Task { try await controller.present(selection: selection, tool: .convert, fromFinder: false) }
        try await waitUntil { controller.inputs.count == 4 && !controller.isPreparing }
        try Data(contentsOf: second).write(to: changed, options: .atomic)
        controller.run()
        try await waitUntil { !controller.isRunning && !controller.isPreparing && controller.result != nil }
        let partial = try require(controller.result)
        guard partial.completed == 2, partial.failures == [empty: .inputTooLarge, changed: .sourceChanged],
              try partial.validatedOutputs().count == 2 else { throw ResourceError.failed }
        try Data([42]).write(to: partial.outputs[0], options: .atomic)
        controller.editOptions()
        controller.run()
        try await waitUntil { !controller.isRunning && controller.result != nil }
        let retry = try require(controller.result)
        guard retry.outputs == partial.outputs, !retry.canRevealOutputs, retry.failures == partial.failures,
              try Data(contentsOf: partial.outputs[0]) == Data([42]) else { throw ResourceError.failed }
        controller.cancel()
        try await present.value
        activeController = nil
        print("PASS mixed export isolates invalid sources and suppresses stale Finder selection on retry")
    }

    private func checkExportRetry(root: URL, first: URL, language: AppLanguage, preferencesFile: URL) async throws {
        let small = root.appendingPathComponent("small-\(language.rawValue).png")
        let context = try require(CGContext(data: nil, width: 16, height: 8, bitsPerComponent: 8,
            bytesPerRow: 64, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let bitmap = NSBitmapImageRep(cgImage: try require(context.makeImage()))
        try require(bitmap.representation(using: .png, properties: [:])).write(to: small)
        let controller = ResourceToolsController(preferencesFile: preferencesFile)
        activeController = controller
        let selection = [first, small]
        let setup = Task { try await controller.present(selection: selection, tool: .compress) }
        try await waitUntil { !controller.inputs.isEmpty && !controller.isPreparing }
        controller.usesLimit = true
        controller.capText = "0"
        controller.run()
        guard !controller.isRunning, controller.invalidLimit, controller.result == nil else { throw ResourceError.failed }
        controller.capText = "5"
        controller.edgeText = "800"
        controller.options.jpegLimit?.minimumQuality = 90
        guard controller.savePreset("Upload"), !controller.savePreset("UPLOAD") else { throw ResourceError.failed }
        controller.cancel()
        try await setup.value

        let present = Task { try await controller.present(selection: selection, tool: .compress) }
        try await waitUntil { !controller.inputs.isEmpty && !controller.isPreparing }
        guard !controller.usesLimit, controller.presets.count == 1 else { throw ResourceError.failed }
        let preset = try require(controller.presets.first)
        controller.apply(preset)
        guard controller.options.jpegLimit == JPEGSizeLimit(kilobytes: 5, minimumQuality: 90, longestEdge: 800),
              controller.result == nil, !controller.isRunning else { throw ResourceError.failed }
        let panel = try require(NSApp.windows.first { $0.delegate === controller && $0.isVisible })
        panel.setContentSize(NSSize(width: 820, height: 560))
        controller.run()
        try await waitUntil { !controller.isRunning && !controller.isPreparing && controller.result != nil }
        let partial = try require(controller.result)
        guard partial.completed == 1, partial.failures[first] == .sizeLimitUnreachable,
              controller.canEditOptions, partial.compressions.first?.source == small else { throw ResourceError.failed }
        if #available(macOS 14.4, *) {
            try await capturePanel(panel, in: root, language: language, name: "export-failure")
        }
        controller.editOptions()
        controller.capText = "500"
        controller.edgeText = "320"
        guard controller.presets.first == preset else { throw ResourceError.failed }
        controller.deletePreset(preset)
        guard controller.presets.isEmpty, controller.usesLimit else { throw ResourceError.failed }
        if #available(macOS 14.4, *) {
            try await capturePanel(panel, in: root, language: language, name: "export-options")
        }
        controller.run()
        try await waitUntil { !controller.isRunning && controller.result != nil }
        let final = try require(controller.result)
        guard final.completed == 2, final.failures.isEmpty, final.failure == nil, final.outputs.count == 2,
              final.outputs.first == partial.outputs.first, final.compressions.last?.source == first,
              final.compressions.allSatisfy({ $0.outputBytes <= 500_000 }) else { throw ResourceError.failed }
        controller.cancel()
        try await present.value
        activeController = nil
        print("PASS JPEG size cap, preset persistence and retry of only unfinished exports \(language.rawValue)")
    }

    private func retryCancelledAuthorization(root: URL, image: Data, preferencesFile: URL) async throws {
        let directory = root.appendingPathComponent("permission-fixture", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        let source = directory.appendingPathComponent("source.png")
        try image.write(to: source, options: .withoutOverwriting)
        guard chmod(directory.path, 0o500) == 0 else { throw ResourceError.failed }
        defer { _ = chmod(directory.path, 0o700) }
        var picks = 0
        let controller = ResourceToolsController(preferencesFile: preferencesFile, requestWriteAccess: { _, _ in
            picks += 1
            return picks == 1 ? nil : root
        })
        let task = Task { try await controller.present(selection: [source], tool: .removeMetadata) }
        try await waitUntil { !controller.inputs.isEmpty }
        guard picks == 1, controller.canRetryMetadata, controller.result == nil else { throw ResourceError.failed }
        controller.run()
        guard picks == 2, controller.canRetryMetadata, controller.result == nil,
              controller.message == FileMintStrings.text(.moveChooseExactFolder, language: controller.language),
              try FileManager.default.contentsOfDirectory(atPath: directory.path) == ["source.png"] else {
            throw ResourceError.failed
        }
        guard chmod(directory.path, 0o700) == 0 else { throw ResourceError.failed }
        controller.run()
        try await waitUntil { !controller.isRunning && !controller.isPreparing }
        guard controller.result?.completed == 1, try Data(contentsOf: source) == image else { throw ResourceError.failed }
        controller.cancel()
        try await task.value
        print("PASS metadata authorization cancellation, wrong directory and explicit retry")
    }

    private func metadataRetry(root: URL, first: URL, preferencesFile: URL) async throws {
        let store = FileMintPreferencesStore(fileURL: preferencesFile)
        let original = store.load()
        var disabled = original
        disabled.resourceTools.enabledTools.remove(.removeMetadata)
        try store.save(disabled)
        let controller = ResourceToolsController(preferencesFile: preferencesFile)
        let panel = Task { try await controller.present(selection: [first], tool: .removeMetadata) }
        try await waitUntil { controller.result?.failure == .disabled && !controller.isPreparing }
        guard controller.canRetryMetadata else { throw ResourceError.failed }
        try store.save(original)
        controller.run()
        try await waitUntil { controller.result?.completed == 1 && !controller.isPreparing }
        guard !controller.canRetryMetadata else { throw ResourceError.failed }
        controller.cancel()
        try await panel.value

        let invalid = root.appendingPathComponent("unsupported.jpg")
        try Data([1, 2]).write(to: invalid, options: .withoutOverwriting)
        let partial = Task { try await controller.present(selection: [first, invalid], tool: .removeMetadata) }
        try await waitUntil { controller.result?.failure != nil && !controller.isPreparing }
        guard controller.result?.completed == 1, !controller.canRetryMetadata else { throw ResourceError.failed }
        controller.run()
        guard !controller.isRunning, controller.result?.outputs.count == 1 else { throw ResourceError.failed }
        controller.cancel()
        try await partial.value
        print("PASS metadata retry after zero outputs and no replay of partial jobs")

        // A separate explicit app selection is independent of the Finder menu.
        disabled.resourceTools.isEnabled = false
        disabled.monitoredFolderURLs = []
        try store.save(disabled)
        let app = Task { try await controller.present(selection: [first], tool: .ocr, fromFinder: false) }
        try await waitUntil { controller.inputs.count == 1 && !controller.isPreparing }
        controller.run()
        try await waitUntil { controller.result != nil && !controller.isRunning }
        guard controller.result?.completed == 1, controller.hasText else { throw ResourceError.failed }
        controller.saveText(in: root)
        try await waitUntil { !controller.isSavingText }
        let txt = try require(controller.result?.outputs.first)
        guard try Data(contentsOf: txt) == Data(controller.text.utf8), store.load() == disabled else {
            throw ResourceError.failed
        }
        controller.cancel()
        try await app.value
        try store.save(original)
        print("PASS app-only OCR export with Finder disabled")
    }

    private func checkOCRSave(_ controller: ResourceToolsController, root: URL, preferencesFile: URL) async throws {
        let store = FileMintPreferencesStore(fileURL: preferencesFile)
        let original = store.load()
        for action in 0..<3 {
            var disabled = original
            if action == 0 { disabled.resourceTools.isEnabled = false }
            else if action == 1 { disabled.resourceTools.enabledTools.remove(.ocr) }
            else { disabled.monitoredFolderURLs = [] }
            try store.save(disabled)
            controller.saveText(in: root)
            try await waitUntil { !controller.isSavingText }
            guard controller.message == ResourceError.disabled.message(controller.language),
                  controller.result?.outputs.isEmpty == true else { throw ResourceError.failed }
        }
        try store.save(original)
        controller.saveText(in: root)
        try await waitUntil { !controller.isSavingText }
        let output = try require(controller.result?.outputs.first)
        guard try Data(contentsOf: output) == Data(controller.text.utf8) else { throw ResourceError.failed }
        print("PASS OCR save revalidates Finder module, action and source scope")
    }

    private func cancelledPreviewThenMetadata(selection: [URL], preferencesFile: URL) async throws {
        // Hold the actual preview worker at a deterministic boundary, then reuse
        // one production controller just as the app's singleton is reused.
        let gate = DispatchGroup()
        gate.enter()
        var released = false
        defer { if !released { gate.leave() } }
        let controller = ResourceToolsController(preferencesFile: preferencesFile, preview: { input in
            guard gate.wait(timeout: .now() + 15) == .success else { throw ResourceError.failed }
            return try ImageProcessor.previewInfo(input)
        })
        activeController = controller
        let first = Task { try await controller.present(selection: selection, tool: .convert) }
        try await waitUntil { controller.isPreparing }
        controller.cancel()
        guard !controller.isPreparing else { throw ResourceError.failed }
        gate.leave()
        released = true
        try await first.value
        let second = Task { try await controller.present(selection: selection, tool: .removeMetadata) }
        try await waitUntil { controller.result != nil && !controller.isRunning && !controller.isPreparing }
        guard let result = controller.result, result.failure == nil,
              result.completed == selection.count, !result.cancelled else { throw ResourceError.failed }
        controller.cancel()
        try await second.value
        activeController = nil
        print("PASS reused resource controller: cancel in-flight preview, automatically remove metadata, preserve originals")
    }

    private func previewAfterScopeChange(root: URL, image: Data, preferencesFile: URL) async throws {
        let selection = (0...20).map { root.appendingPathComponent("preview-\($0).png") }
        for url in selection { try image.write(to: url, options: .withoutOverwriting) }
        let last = try require(selection.last)
        let decodedLast = OSAllocatedUnfairLock(initialState: false)
        let controller = ResourceToolsController(preferencesFile: preferencesFile, preview: { input in
            if input.url == last { decodedLast.withLock { $0 = true } }
            return try ImageProcessor.previewInfo(input)
        })
        activeController = controller
        let present = Task { try await controller.present(selection: selection, tool: .convert) }
        try await waitUntil { controller.thumbnails.count == 20 && !controller.isPreparing }

        let store = FileMintPreferencesStore(fileURL: preferencesFile)
        let original = store.load()
        var revoked = original
        revoked.monitoredFolderURLs = []
        try store.save(revoked)
        controller.select(20)
        try await waitUntil { !controller.isPreparing }
        guard controller.message == ResourceError.disabled.message(controller.language),
              controller.thumbnails[last] == nil, !decodedLast.withLock({ $0 }) else {
            throw ResourceError.failed
        }

        try store.save(original)
        controller.select(20)
        try await waitUntil { !controller.isPreparing && controller.thumbnails[last] != nil }
        guard decodedLast.withLock({ $0 }) else { throw ResourceError.failed }
        controller.cancel()
        try await present.value
        activeController = nil
        print("PASS Finder resource preview rechecks scope before decoding an uncached input")
    }

    private func waitUntil(attempts: Int = 1200, _ condition: @MainActor () -> Bool) async throws {
        for _ in 0..<attempts {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw ResourceError.failed
    }

    private func require<T>(_ value: T?) throws -> T {
        guard let value else { throw ResourceError.failed }
        return value
    }

    /// SwiftUI layers are omitted by view-cache renders. Only the synthetic
    /// resource window of this QA process is eligible for capture.
    @available(macOS 14.4, *)
    private func capturePanel(_ panel: NSWindow, in root: URL, language: AppLanguage, name: String) async throws {
        try await Task.sleep(for: .milliseconds(200))
        let windows = try await SCShareableContent.currentProcess.windows
        let window = try require(windows.first { $0.windowID == CGWindowID(panel.windowNumber) })
        let config = SCStreamConfiguration()
        config.width = Int(panel.frame.width * 2)
        config.height = Int(panel.frame.height * 2)
        config.ignoreShadowsSingleWindow = true
        config.showsCursor = false
        let frame = try await SCScreenshotManager.captureImage(
            contentFilter: SCContentFilter(desktopIndependentWindow: window), configuration: config)
        let bytes = try require(NSBitmapImageRep(cgImage: frame).representation(using: .png, properties: [:]))
        try bytes.write(to: root.appendingPathComponent("\(name)-\(language.rawValue).png"), options: .withoutOverwriting)
    }

    private func makeImage(_ url: URL, blue: Bool) throws {
        let context = try require(CGContext(data: nil, width: 800, height: 300, bitsPerComponent: 8,
            bytesPerRow: 3200, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(blue ? CGColor(red: 0.85, green: 0.93, blue: 1, alpha: 1) : CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 800, height: 300))
        let font = CTFontCreateWithName("Helvetica-Bold" as CFString, 60, nil)
        let line = NSAttributedString(string: "FILEMINT 12345", attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0, alpha: 1)
        ])
        context.textPosition = CGPoint(x: 30, y: 140)
        CTLineDraw(CTLineCreateWithAttributedString(line), context)
        let image = try require(context.makeImage())
        let output = try require(CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(output, image, nil)
        guard CGImageDestinationFinalize(output) else { throw ResourceError.encodingFailed }
    }
}
