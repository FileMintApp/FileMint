import AppKit
import Darwin
import SwiftUI
import FileMintCore
import FileMintImages

@MainActor
final class ResourceToolsController: NSObject, ObservableObject, NSWindowDelegate {
    static let shared = ResourceToolsController()
    @Published var options = ImageJobOptions()
    @Published var resizeText = "" {
        didSet {
            options.resizeEdges = ImageJobOptions.parseResizeEdges(resizeText) ?? []
            if tool == .resize && result == nil { message = nil }
        }
    }

    @Published var capText = "500" { didSet { updateLimit() } }
    @Published var edgeText = "" { didSet { updateLimit() } }
    @Published private(set) var presets: [ImageExportPreset] = []
    @Published private(set) var presetError: ResourceText?
    @Published private(set) var previous: ImageJobResult?

    var usesLimit: Bool {
        get { options.jpegLimit != nil }
        set {
            options.jpegLimit = newValue ? JPEGSizeLimit() : nil
            updateLimit()
        }
    }

    private func updateLimit() {
        guard usesLimit else { return }
        if message == ResourceText.invalidCap.text(language) { message = nil }
        func number(_ text: String) -> Int {
            guard text.utf8.count <= 5, text.utf8.allSatisfy({ (48...57).contains($0) }) else { return 0 }
            return Int(text) ?? 0
        }
        options.jpegLimit?.kilobytes = number(capText)
        options.jpegLimit?.longestEdge = edgeText.isEmpty ? nil : number(edgeText)
    }

    var invalidLimit: Bool {
        guard let limit = options.jpegLimit else { return false }
        return (try? limit.validate()) == nil
    }

    private var presetStore: ImageExportPresetStore {
        ImageExportPresetStore(tool: tool, directory: preferencesFile?.deletingLastPathComponent() ?? FileMintStorage.directory)
    }

    func apply(_ preset: ImageExportPreset) {
        guard !isRunning, result == nil, previous?.hasPartialSizes != true, presets.contains(preset) else { return }
        let value = preset.options
        if tool != .compress && !formats.contains(value.format) {
            message = ResourceError.unsupportedOutput.message(language)
            return
        }
        options = value
        resizeText = value.resizeEdges.map(String.init).joined(separator: ", ")
        capText = String(value.jpegLimit?.kilobytes ?? 500)
        edgeText = value.jpegLimit?.longestEdge.map(String.init) ?? ""
        message = nil
    }

    @discardableResult
    func savePreset(_ name: String, replacing: Bool = false) -> Bool {
        guard !isRunning, result == nil, previous?.hasPartialSizes != true,
              let preset = try? ImageExportPreset(name: name, tool: tool, options: options) else { return false }
        var next = presets
        if let index = next.firstIndex(where: { $0.id == preset.id }) {
            guard replacing else { return false }
            next[index] = preset
        } else {
            next.append(preset)
        }
        return persist(next)
    }

    func deletePreset(_ preset: ImageExportPreset) {
        guard !isRunning, result == nil, presets.contains(preset) else { return }
        _ = persist(presets.filter { $0.id != preset.id })
    }

    private func persist(_ next: [ImageExportPreset]) -> Bool {
        do {
            try presetStore.save(next, replacing: presets)
            presets = next
            presetError = nil
            return true
        } catch PresetStoreError.full { presetError = .presetFull }
        catch PresetStoreError.invalidName { presetError = .nameHint }
        catch { presetError = .presetUnavailable }
        return false
    }

    var resizePreview: [Int]? {
        guard let selectedInput, let source = dimensions[selectedInput.url] else { return nil }
        return try? options.resizeTargets(for: source)
    }

    var resizeError: ResourceError? {
        guard tool == .resize else { return nil }
        guard !options.resizeEdges.isEmpty else { return .invalidOptions }
        // Only check dimensions already available from on-demand thumbnails.
        // The worker validates every source, including unpreviewed selections.
        guard inputs.count == 1, let size = dimensions.values.first else { return nil }
        return (try? options.resizeTargets(for: size)) == nil ? .dimensionsTooLarge : nil
    }

    var canEditOptions: Bool {
        guard let result, !isRunning, tool != .removeMetadata else { return false }
        if tool.isImageExport { return !result.unfinished.isEmpty }
        return result.failure != nil && result.completed == 0 && result.outputs.isEmpty
    }
    @Published private(set) var inputs: [ImageInput] = []
    @Published private(set) var thumbnails: [URL: NSImage] = [:]
    @Published private(set) var dimensions: [URL: ImageDimensions] = [:]
    @Published var selectedIndex = 0
    @Published var editedText: String?
    @Published private var selectedDirectory: ImageOutputDirectory?
    var destination: URL? { selectedDirectory?.url }
    @Published private(set) var isRunning = false
    @Published private(set) var isPreparing = false
    @Published private(set) var isCancelling = false
    @Published private(set) var isSavingText = false
    @Published private(set) var completed = 0
    @Published private(set) var result: ImageJobResult?
    @Published private(set) var message: String?
    private(set) var tool: ResourceTool = .convert
    private(set) var language: AppLanguage = .system
    private var panel: NSPanel?
    private var continuation: CheckedContinuation<Void, Never>?
    private var worker: Task<ImageJobResult, Never>?
    private var previewWorker: Task<Void, Never>?
    private var grantedFolders: [URL] = []
    private var generation = UUID()
    private let preferencesFile: URL?
    private let requestWriteAccess: @MainActor (URL, AppLanguage) -> URL?
    private let preview: @Sendable (ImageInput) throws -> ImagePreview
    private var fromFinder = true
    private var finderVolumes: [FinderExternalVolume] = []
    private var previewOrder: [URL] = []

    init(preferencesFile: URL? = nil,
         requestWriteAccess: @escaping @MainActor (URL, AppLanguage) -> URL? = { directory, language in
             let picker = FolderAccess.directoryWritePanel(for: directory, language: language)
             return picker.runModal() == .OK ? picker.url : nil
         },
         preview: @escaping @Sendable (ImageInput) throws -> ImagePreview = ImageProcessor.previewInfo) {
        self.preferencesFile = preferencesFile
        self.requestWriteAccess = requestWriteAccess
        self.preview = preview
        super.init()
    }

    var text: String {
        if let editedText { return editedText }
        guard let result else { return "" }
        return result.texts.enumerated().map { index, text in
            let content = text.isEmpty ? ResourceText.noText.text(language) : text
            return inputs.count > 1 ? "\(inputs[index].url.lastPathComponent)\n\(content)" : content
        }.joined(separator: "\n\n")
    }
    var hasText: Bool { editedText.map { !$0.isEmpty } ?? (result?.texts.contains(where: { !$0.isEmpty }) == true) }
    var canRetryMetadata: Bool {
        guard tool == .removeMetadata, !inputs.isEmpty, !isRunning, !isPreparing else { return false }
        guard let result else { return true } // The initial output authorization did not finish.
        return result.completed == 0 && result.outputs.isEmpty && (result.failure != nil || result.cancelled)
    }
    var formats: [ImageOutputFormat] {
        let candidates = tool == .icons ? ImageOutputFormat.icons : ImageOutputFormat.conversions
        return candidates.filter { ImageProcessor.writableFormats.contains($0) }
    }

    private func activatePanel(_ panel: NSPanel) {
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
    }

    func focusExistingPanel() -> Bool {
        guard let panel else { return false }
        activatePanel(panel)
        return true
    }

    func present(selection: [URL], tool: ResourceTool, fromFinder: Bool = true, expected: [FileMoveItem]? = nil,
                 finderVolumes: [FinderExternalVolume] = []) async throws {
        guard panel == nil else {
            if let panel { activatePanel(panel) }
            return
        }
        let captured = try await Task.detached(priority: .userInitiated) {
            try ImageProcessor.capture(selection, expected: expected, tool: tool)
        }.value
        self.tool = tool
        presets = []
        presetError = nil
        if tool.isImageExport {
            do { presets = try presetStore.load() }
            catch { presetError = .presetUnavailable }
        }
        previous = nil
        self.fromFinder = fromFinder
        self.finderVolumes = finderVolumes
        language = FileMintPreferencesStore(fileURL: preferencesFile).load().language
        inputs = captured
        options = ImageJobOptions()
        capText = "500"
        edgeText = ""
        resizeText = String(options.longestEdge)
        if tool == .icons { options.format = .icns }
        if !formats.contains(options.format), let first = formats.first { options.format = first }
        selectedDirectory = nil
        result = nil
        message = nil
        completed = 0
        thumbnails = [:]
        dimensions = [:]
        selectedIndex = 0
        editedText = nil
        previewOrder = []
        isPreparing = false
        isRunning = false
        isCancelling = false
        generation = UUID()
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 920, height: 640),
            styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        panel.title = tool.title(language)
        panel.contentMinSize = NSSize(width: 820, height: 560)
        panel.backgroundColor = FileMintStyle.backgroundNS
        panel.titlebarAppearsTransparent = true
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.contentView = NSHostingView(rootView: ResourceToolsView(model: self).fileMintTheme())
        self.panel = panel
        panel.center()
        activatePanel(panel)
        // A Finder XPC callback can finish while LaunchServices is still
        // activating the app. Re-assert the panel focus on the next turn.
        Task { @MainActor [weak self, weak panel] in
            await Task.yield()
            guard let self, let panel, self.panel === panel else { return }
            self.activatePanel(panel)
        }
        if tool == .removeMetadata { run() }
        else { loadPreviews() }
        await withCheckedContinuation { continuation = $0 }
    }

    private func loadPreviews(_ requested: [ImageInput]? = nil) {
        // Previews finish before Run, so preview and full-size decoders never overlap.
        isPreparing = true
        let batch = requested ?? Array(inputs.prefix(20))
        let id = generation
        let preview = self.preview
        let canRead = inputPolicy(for: inputs.map(\.url))
        previewWorker = Task {
            for input in batch {
                if Task.isCancelled || generation != id { break }
                let decoder = Task.detached(priority: .utility) {
                    try Task.checkCancellation()
                    guard canRead([input.url]) else { throw ResourceError.disabled }
                    let image = try preview(input)
                    guard canRead([input.url]) else { throw ResourceError.disabled }
                    return image
                }
                let decoded = await withTaskCancellationHandler(operation: { await decoder.result }, onCancel: { decoder.cancel() })
                guard !Task.isCancelled, generation == id else { break }
                if case .failure(let error) = decoded, (error as? ResourceError) == .disabled {
                    message = ResourceError.disabled.message(language)
                    isPreparing = false
                    return
                }
                if case .success(let thumbnail) = decoded {
                    if thumbnails[input.url] == nil, previewOrder.count >= 20 {
                        let removed = previewOrder.removeFirst()
                        thumbnails[removed] = nil
                    }
                    if thumbnails[input.url] == nil { previewOrder.append(input.url) }
                    thumbnails[input.url] = NSImage(data: thumbnail.data)
                    dimensions[input.url] = thumbnail.dimensions
                    if result == nil, message == ResourceError.disabled.message(language) { message = nil }
                }
            }
            if generation == id {
                isPreparing = false
                if let input = selectedInput, thumbnails[input.url] == nil,
                   !batch.contains(where: { $0.url == input.url }) { loadPreviews([input]) }
            }
        }
    }

    private func inputPolicy(for selection: [URL]) -> @Sendable ([URL]) -> Bool {
        let tool = tool, fromFinder = fromFinder, preferencesFile = preferencesFile, finderVolumes = finderVolumes
        return { targets in
            guard fromFinder else { return ResourceToolsPolicy.allowsAppSelection(selection, tool: tool) }
            let preferences = FileMintPreferencesStore(fileURL: preferencesFile).load(finderVolumes: finderVolumes)
            return ResourceToolsPolicy.availableTools(selection: selection, isItemMenu: true,
                preferences: preferences).contains(tool) &&
                targets.allSatisfy { FolderScope.containsResolvedItem($0, in: preferences.finderFolderURLs) }
        }
    }

    var selectedInput: ImageInput? { inputs.indices.contains(selectedIndex) ? inputs[selectedIndex] : nil }

    func select(_ index: Int) {
        guard inputs.indices.contains(index) else { return }
        selectedIndex = index
        if !isRunning, !isPreparing, thumbnails[inputs[index].url] == nil { loadPreviews([inputs[index]]) }
    }

    func move(_ index: Int, by amount: Int) {
        guard !isRunning, result == nil, inputs.indices.contains(index), inputs.indices.contains(index + amount) else { return }
        inputs.swapAt(index, index + amount)
        selectedIndex = index + amount
    }

    @discardableResult
    func chooseDestination() -> Bool {
        guard !isRunning else { return false }
        let picker = NSOpenPanel()
        picker.canChooseFiles = false
        picker.canChooseDirectories = true
        picker.canCreateDirectories = true
        picker.allowsMultipleSelection = false
        picker.directoryURL = destination ?? inputs.first?.url.deletingLastPathComponent()
        picker.title = ResourceText.output.text(language)
        guard picker.runModal() == .OK, let url = picker.url else { return false }
        return selectDestination(url)
    }

    func selectDestination(_ url: URL) -> Bool {
        guard !isRunning else { return false }
        let started = url.startAccessingSecurityScopedResource()
        do {
            selectedDirectory = try ImageOutputDirectory(url)
        } catch {
            if started { url.stopAccessingSecurityScopedResource() }
            message = ResourceError.accessDenied.message(language)
            return false
        }
        if started { grantedFolders.append(url) }
        return true
    }

    private func authorizeOutputs(for inputs: [ImageInput]) throws -> (scopes: [URL], directories: [ImageOutputDirectory])? {
        if tool == .ocr { return ([], []) }
        let directories = tool == .stitch ? [destination ?? inputs[0].url.deletingLastPathComponent()]
            : inputs.map { destination ?? $0.url.deletingLastPathComponent() }
        let settings = FileMintPreferencesStore(fileURL: preferencesFile)
        let preferences = settings.load(finderVolumes: finderVolumes)
        let remembered = RememberedFileAccess(preferencesFile: preferencesFile)
        var scopes: [URL] = []
        var captured: [ImageOutputDirectory] = []
        var authorized = false
        defer { if !authorized { scopes.forEach { $0.stopAccessingSecurityScopedResource() } } }
        var seen = Set<URL>()
        for directory in directories where seen.insert(directory.standardizedFileURL).inserted {
            let requiresFinderScope = fromFinder && destination == nil
            let roots = requiresFinderScope ? preferences.finderFolderURLs : nil
            scopes += FolderAccess.startSavedAccess(to: directory, in: preferences, requiresFinderScope: requiresFinderScope)
            scopes += remembered.start(for: directory, folder: true, mode: .write, roots: roots)
            do { try FolderAccess.checkDirectory(directory, mode: W_OK) }
            catch where FolderAccess.isPermissionError(error) {
                guard let chosen = requestWriteAccess(directory, language) else { return nil }
                defer { chosen.stopAccessingSecurityScopedResource() }
                guard chosen.resolvingSymlinksInPath().standardizedFileURL == directory.resolvingSymlinksInPath().standardizedFileURL else {
                    message = FileMintStrings.text(.moveChooseExactFolder, language: language)
                    return nil
                }
                if chosen.startAccessingSecurityScopedResource() { scopes.append(chosen) }
                try FolderAccess.checkDirectory(directory, mode: W_OK)
                let canonical = directory.resolvingSymlinksInPath().standardizedFileURL
                let currentRoots = requiresFinderScope
                    ? settings.load(finderVolumes: finderVolumes).finderFolderURLs : nil
                scopes.append(try remembered.remember(chosen, target: canonical, folder: true, mode: .write, roots: currentRoots))
            }
            captured.append(try selectedDirectory ?? ImageOutputDirectory(directory))
        }
        authorized = true
        return (scopes, captured)
    }

    func run() {
        if canRetryMetadata { result = nil }
        guard !isRunning, !isPreparing, result == nil, !inputs.isEmpty else { return }
        if !finderVolumes.isEmpty,
           FileMintPreferencesStore(fileURL: preferencesFile).load(finderVolumes: finderVolumes).finderFolderURLs.isEmpty {
            message = ResourceError.disabled.message(language)
            return
        }
        if invalidLimit { message = ResourceText.invalidCap.text(language); return }
        if let resizeError {
            message = resizeError == .invalidOptions ? ResourceText.invalidSizes.text(language) : resizeError.message(language)
            return
        }
        do { try options.validate(for: tool) }
        catch { message = ResourceError.invalidOptions.message(language); return }
        let previous = previous
        let pending = previous?.unfinished ?? inputs
        let access: (scopes: [URL], directories: [ImageOutputDirectory])
        do {
            guard let authorized = try authorizeOutputs(for: pending) else { return }
            access = authorized
        } catch {
            if (error as? FileInfoError) == .accessSaveFailed { message = FileInfoText.accessSaveFailed.text(language) }
            else if let issue = error as? ResourceError { message = issue.message(language) }
            else { message = FolderAccess.isPermissionError(error) ? ResourceError.accessDenied.message(language) : error.localizedDescription }
            return
        }
        let inputs = inputs, options = options, tool = tool, destination = destination
        let selection = pending.map(\.url)
        let canRead = inputPolicy(for: selection)
        generation = UUID()
        let id = generation
        let progress: @Sendable (Int) -> Void = { [weak self] count in
            Task { @MainActor in
                guard let self, self.generation == id, self.isRunning else { return }
                self.completed = count
            }
        }
        completed = previous?.completed ?? 0
        isRunning = true
        message = nil
        let worker = Task.detached(priority: .utility) {
            ImageProcessor.run(tool: tool, inputs: inputs, options: options, destination: destination,
                authorizedDirectories: access.directories, retrying: previous, canContinue: { canRead(selection) }, progress: progress)
        }
        self.worker = worker
        Task {
            let result = await worker.value
            // Keep output access for identity checks across retries and Finder
            // reveal. windowWillClose balances these starts with the picker grants.
            if tool.isImageExport, result.outputs.count > (previous?.outputs.count ?? 0) {
                grantedFolders += access.scopes
            } else {
                access.scopes.forEach { $0.stopAccessingSecurityScopedResource() }
            }
            self.result = result
            self.previous = nil
            completed = result.completed
            isRunning = false
            isCancelling = false
            self.worker = nil
            if let error = result.failure {
                if let first = inputs.firstIndex(where: { result.failures[$0.url] == error }) {
                    selectedIndex = first
                } else {
                    message = error.message(language)
                }
            }
            if tool == .removeMetadata { loadPreviews() }
            else if let input = selectedInput, thumbnails[input.url] == nil { loadPreviews([input]) }
        }
    }

    func cancel() {
        guard !isSavingText else { return }
        if isRunning { isCancelling = true; worker?.cancel() }
        else { panel?.close() }
    }

    func copyText() {
        guard hasText else { return }
        NSPasteboard.general.clearContents()
        message = NSPasteboard.general.setString(text, forType: .string)
            ? ResourceText.copied.text(language) : FileMintStrings.text(.clipboardWriteFailed, language: language)
    }

    func setEditedText(_ value: String) {
        guard value.utf8.count <= 4_194_304 else { message = ResourceError.textTooLarge.message(language); return }
        editedText = value
    }

    func saveText() {
        guard tool == .ocr, hasText, !isRunning else { return }
        guard chooseDestination(), let destination else { return }
        saveText(in: destination)
    }

    func saveText(in destination: URL) {
        guard tool == .ocr, hasText, !isRunning else { return }
        let directory: ImageOutputDirectory
        do {
            if let selectedDirectory, selectedDirectory.url == destination { directory = selectedDirectory }
            else { directory = try ImageOutputDirectory(destination) }
        } catch { message = ResourceError.accessDenied.message(language); return }
        let selection = inputs.map(\.url)
        let permitted = inputPolicy(for: selection)
        let text = text
        isRunning = true
        isSavingText = true
        Task {
            defer { isRunning = false; isSavingText = false }
            do {
                let url = try await Task.detached(priority: .utility) {
                    try ImageProcessor.saveText(text, in: directory) { permitted(selection) }
                }.value
                result?.outputs.append(url)
                message = ResourceText.saved.text(language)
            } catch { message = ((error as? ResourceError) ?? .accessDenied).message(language) }
        }
    }

    func showOutputs() {
        guard let result, result.canRevealOutputs else { return }
        let id = generation
        Task {
            let urls = await Task.detached(priority: .userInitiated) {
                try? result.validatedOutputs()
            }.value
            guard generation == id, self.result != nil else { return }
            guard let urls else {
                message = ResourceText.outputsChanged.text(language)
                return
            }
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        }
    }

    func editOptions() {
        guard canEditOptions else { return }
        if tool.isImageExport { previous = result }
        result = nil
        message = nil
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard !isRunning else { cancel(); return false }
        return true
    }

    func windowWillClose(_ notification: Notification) {
        previewWorker?.cancel()
        generation = UUID()
        isPreparing = false
        let grants = grantedFolders
        grantedFolders = []
        selectedDirectory = nil
        panel = nil
        inputs = []
        previous = nil
        presets = []
        finderVolumes = []
        result = nil
        thumbnails = [:]
        dimensions = [:]
        editedText = nil
        previewOrder = []
        let continuation = continuation
        self.continuation = nil
        let previews = previewWorker
        previewWorker = nil
        Task {
            // Keep the serialized coordinator busy until a cancelled decoder exits.
            await previews?.value
            for folder in grants { folder.stopAccessingSecurityScopedResource() }
            continuation?.resume()
        }
    }
}
