import AppKit
import FileMintCore
import FileMintImages

@MainActor
final class CustomFileSavePanelController: NSObject {
    static let shared = CustomFileSavePanelController()
    private static let panelWidth: CGFloat = 580

    var hasActiveDraft: Bool { panel != nil || directoryPicker != nil || isCreating }
    var hasActiveWrite: Bool { isCreating }
    var hasDraftContent: Bool { !draft.content.isEmpty }

    private var createButton: NSButton?
    private var cancelButton: NSButton?
    private var isCreating = false
    private var appliedExtension = "txt"
    private var allOptions = FileFormatCatalog.builtInOptions

    private(set) var panel: NSPanel?
    private var contentStack: NSStackView?
    private var directoryPicker: NSOpenPanel?
    private var fileNameField: NSTextField?
    private var ruleRow: NSStackView?
    private var projectField: NSTextField?
    private var projectLabel: NSTextField?
    private var ruleHint: NSTextField?
    private var restoreRuleButton: NSButton?
    private var projectOverrides: [String: String] = [:]
    private var filenameError: FilenameRuleError?
    private var renderError: TemplateRenderError?
    private var destinationPopUpButton: NSPopUpButton?
    private var formatComboBox: NSComboBox?
    private var contentTextView: NSTextView?
    private var locationSelection: CustomFileLocationSelection?
    private var suggestions = FileFormatCatalog.builtInOptions
    private var templates = TemplateCatalog.builtInTemplates
    private var draft = CustomFileDraft()
    private var language: AppLanguage = .english
    private var revealAfterCreation = true
    private var isUpdatingFormatField = false
    private var isUpdatingContentField = false
    private var clipboardImage: ClipboardImage?
    private var imageFormatButton: NSPopUpButton?
    private var imagePreviewView: NSImageView?
    private var hasEditedFileName = false
    private var selectedTemplateLabel: NSTextField?
    private var formatGlyph: NSImageView?
    private var contentLabel: NSTextField?
    private var pasteButton: NSButton?
    private var contentHint: NSTextField?
    private var formatHintView: NSView?
    private var documentTemplates = DocumentTemplateStore()
    // Injected by the main app; SharedUI never imports the app's settings model.
    enum DestinationSource { case app, finder, external }
    private var destinationSource = DestinationSource.app
    var finderRoots: (([FinderExternalVolume]) -> [URL])?
    var startFolderAccess: ((URL, DestinationSource, [FinderExternalVolume]) -> [URL])?
    private var finderVolumes: [FinderExternalVolume] = []
    private var finderDirectoryIdentity: CreationDirectoryIdentity?
    var rememberAuthorizedFolder: ((URL) throws -> Void)?
    var checkCreationFolder: ((URL, Bool) async -> CreationRecovery)?
    var snapshotFollowUp: ((FileTemplate?, CreationActionSelection, CreationApplication?) -> CreationFollowUp?)?
    var completeCreation: ((FileCreationResult, CreationFollowUp?, AppLanguage) async -> Void)?
    var chooseApplication: (() async throws -> CreationApplication?)?
    // Keep AppKit images on the main actor, including with older SDK annotations.
    var loadApplicationIcon: (@MainActor (CreationApplication) async -> NSImage?)?
    var makeDocumentPreview: ((FileTemplate, DocumentTemplateStore, AppLanguage) -> (NSView, () -> Void))?
    private var openingEnabled = false
    private var previewEnabled = false
    private var editingContent = false
    private var actionRow: NSStackView?
    private var actionPopUp: NSPopUpButton?
    private var chooseAppButton: NSButton?
    private var editContentButton: NSButton?
    private var contentContainer: NSView?
    private var textScrollView: NSScrollView?
    private var previewView: NSView?
    private var closePreview: (() -> Void)?
    private var previewTemplateID: String?
    private var temporaryApplication: CreationApplication?
    private var creationApplications: [CreationApplication] = []
    private var presentedApplication: CreationApplication?
    private var applicationIconTask: Task<Void, Never>?
    private var pendingFollowUp: CreationFollowUp?
    private var usesRequestFallback = false
    private var externalPresentation: ExternalDraftPresentation?
    private var requestNotice: NSTextField?
    private var dismissRequestNotice: NSButton?
    private var rejectedRequestMessage: String?

    var externalWindow: NSWindow? { externalPresentation == nil ? nil : panel }
    func ownsExternalSession(_ id: UUID) -> Bool { externalPresentation?.sessionID == id && panel != nil }
    func externalPanelIsInteractive(_ id: UUID) -> Bool {
        guard ownsExternalSession(id), NSApp.isActive, let panel, panel.isVisible, panel.isKeyWindow else { return false }
        return panel.firstResponder is NSTextView || panel.firstResponder is NSTextField
    }
    func externalPanelState(_ id: UUID) -> [String: Bool] {
        ["ownsSession": ownsExternalSession(id), "appActive": NSApp.isActive,
         "visible": panel?.isVisible == true, "key": panel?.isKeyWindow == true,
         "canBecomeKey": panel?.canBecomeKey == true,
         "textResponder": panel?.firstResponder is NSTextView || panel?.firstResponder is NSTextField]
    }
    func closeExternalSession(_ id: UUID) {
        guard ownsExternalSession(id), !isCreating else { return }
        closePanel(with: .cancel)
    }
    func showExternalRequestNotice(_ message: String) {
        guard panel != nil else { return }
        rejectedRequestMessage = message
        refreshExternalNotice()
    }
    @objc private func dismissExternalRequestNotice() {
        rejectedRequestMessage = nil
        refreshExternalNotice()
    }
    private func refreshExternalNotice() {
        var parts: [String] = []
        if let external = externalPresentation {
            parts.append(external.source.title(language) + " · " + LauncherText.draftPending.text(language))
            if external.directory.isChecking { parts.append(LauncherText.checkingLocation.text(language)) }
            else if let error = external.directory.error { parts.append(error.message(language)) }
            updateCreateAvailability()
        }
        if let rejectedRequestMessage { parts.append(rejectedRequestMessage) }
        requestNotice?.stringValue = parts.joined(separator: "\n")
        requestNotice?.isHidden = parts.isEmpty
        dismissRequestNotice?.isHidden = rejectedRequestMessage == nil
        if let panel { fitContent(in: panel) }
    }
    func externalDirectoryDidChange(_ session: UUID) {
        guard let external = externalPresentation, external.sessionID == session, panel != nil else { return }
        if !external.directory.needsSelection { locationSelection?.selectDirectory(external.directory.url) }
        refreshDestinationMenu()
        refreshExternalNotice()
    }
    private func selectExternalDirectory(_ url: URL, nativeSelection: Bool = true) {
        guard let current = externalPresentation else { return }
        current.directory.releaseWhenIdle()
        let access = ExternalDraftDirectoryAccess(url: url, nativeGrantURL: nativeSelection ? url : nil)
        let sessionID = current.sessionID
        externalPresentation?.directory = access
        locationSelection?.selectDirectory(url)
        let scopes = nativeSelection ? [] : (startFolderAccess?(url, .external, []) ?? [])
        access.prepare(using: {
            defer { scopes.forEach { $0.stopAccessingSecurityScopedResource() } }
            return try ExternalDraftDirectoryAccess.resolveDirectory(url)
        }, didChange: { [weak self, weak access] in
            guard let self, let access, self.externalPresentation?.directory === access else { return }
            self.externalDirectoryDidChange(sessionID)
        })
        refreshDestinationMenu()
        refreshExternalNotice()
    }

    func updateFeatures(_ preferences: FileMintPreferences) {
        openingEnabled = preferences.creationOpeningEnabled
        previewEnabled = preferences.templatePreviewEnabled
        revealAfterCreation = preferences.revealAfterCreation
        creationApplications = preferences.creationApplications
        guard panel != nil else { return }
        applyAccentColor(preferences)
        if clipboardImage == nil { updateContentField() }
        updateActionControls()
        if let focused = panel?.firstResponder as? NSView, focused.isHiddenOrHasHiddenAncestor {
            panel?.makeFirstResponder(fileNameField)
        }
    }

    private func applyAccentColor(_ preferences: FileMintPreferences) {
        let palette = FileMintPalette.resolve(preferences.accentColor, customRGB: preferences.customAccentRGB)
        (panel?.contentView as? CreationCanvas)?.glow = palette.glowNS
        createButton?.bezelColor = palette.accentNS
        (createButton as? CreationFooterButton)?.colors = (palette.strongNS, palette.onStrongNS)
        contentTextView?.insertionPointColor = palette.accentNS
    }

    private func actionText(_ key: TemplateWorkflowText) -> String { key.text(language) }
    private var effectiveAction: TemplateCreationAction {
        draft.actionSelection.resolve(template: !usesRequestFallback ? selectedTemplate : nil,
            fallback: .basic(reveal: revealAfterCreation), enabled: openingEnabled)
    }
    private func updateActionControls() {
        actionRow?.isHidden = !openingEnabled
        let action = effectiveAction
        let selectionIndex: Int
        switch draft.actionSelection {
        case .followTemplate: selectionIndex = 0
        case .override(let override): selectionIndex = TemplateCreationAction.Kind.allCases.firstIndex(of: override.kind)! + 1
        }
        actionPopUp?.selectItem(at: selectionIndex)
        let summary = actionText(action.kind.textKey) + (action.application.map { " · " + $0.displayName } ?? "")
        actionPopUp?.item(at: 0)?.title = actionText(.followTemplate) + " · " + summary
        chooseAppButton?.isHidden = action.kind != .openWithApplication
        updateApplicationPresentation(action)
        createButton?.title = actionText(action.opensApplication ? .createAndOpen : .none)
        if !action.opensApplication { createButton?.title = FileMintStrings.text(.create, language: language) }
        if let panel { fitContent(in: panel) }
    }

    private func fitContent(in panel: NSPanel) {
        guard let content = panel.contentView, let contentStack else { return }
        content.layoutSubtreeIfNeeded()
        // Hidden image/document hints and action controls must not reserve empty
        // space below the footer. Measure the visible form at its fixed width.
        let size = NSSize(width: Self.panelWidth, height: ceil(contentStack.fittingSize.height) + 46)
        guard abs(content.bounds.height - size.height) > 0.5 else { return }
        var frame = panel.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        frame.origin = NSPoint(x: panel.frame.minX, y: panel.frame.maxY - frame.height)
        panel.setFrame(frame, display: true)
        content.layoutSubtreeIfNeeded()
    }

    private func updateApplicationPresentation(_ action: TemplateCreationAction) {
        let name = action.application?.displayName
        chooseAppButton?.title = name ?? actionText(.chooseApp)
        chooseAppButton?.setAccessibilityLabel(actionText(.chooseApp) + (name.map { " · " + $0 } ?? ""))
        chooseAppButton?.toolTip = name
        guard openingEnabled, action.kind == .openWithApplication, name != nil else {
            applicationIconTask?.cancel(); applicationIconTask = nil
            presentedApplication = nil; chooseAppButton?.image = nil
            return
        }
        let application = ([temporaryApplication].compactMap { $0 } + creationApplications).first {
            $0.id == action.localApplicationID && $0.hint == action.application
        }
        guard application != presentedApplication || chooseAppButton?.image == nil else { return }
        applicationIconTask?.cancel(); applicationIconTask = nil
        presentedApplication = application
        let fallback = NSImage(systemSymbolName: "app.dashed", accessibilityDescription: nil)
        fallback?.size = NSSize(width: 20, height: 20)
        chooseAppButton?.image = fallback
        guard let application, let loadApplicationIcon else { return }
        applicationIconTask = Task { [weak self] in
            let icon = await loadApplicationIcon(application)
            guard !Task.isCancelled, let self, self.presentedApplication == application else { return }
            self.chooseAppButton?.image = icon ?? fallback
        }
    }
    @objc private func changeCreationAction(_ sender: NSPopUpButton) {
        pendingFollowUp = nil
        if sender.indexOfSelectedItem == 0 { draft.actionSelection = .followTemplate }
        else {
            let kind = TemplateCreationAction.Kind.allCases[sender.indexOfSelectedItem - 1]
            draft.actionSelection = .override(.init(kind, application: temporaryApplication?.hint, localApplicationID: temporaryApplication?.id))
        }
        updateActionControls()
    }
    @objc private func chooseCreationApp(_ sender: Any?) {
        guard !isCreating, let chooseApplication else { return }
        let owner = panel
        Task {
            do {
                guard let application = try await chooseApplication(), panel === owner else { return }
                temporaryApplication = application
                draft.actionSelection = .override(.init(.openWithApplication, application: application.hint, localApplicationID: application.id))
                pendingFollowUp = nil
                updateActionControls()
            } catch { showError(error) }
        }
    }
    @objc private func editOrPreviewContent(_ sender: Any?) {
        editingContent.toggle()
        updateContentField()
        if editingContent { panel?.makeFirstResponder(contentTextView) }
    }
    private func clearDocumentPreview() {
        closePreview?(); closePreview = nil
        previewView?.removeFromSuperview(); previewView = nil; previewTemplateID = nil
    }

    private override init() {}

    func focusExistingPanel(fromExternal: Bool = false) -> Bool {
        guard panel != nil else { return false }
        bringPanelForward(selectFileName: false, requestActivation: fromExternal)
        return true
    }

    func present(
        in defaultDirectory: URL,
        preferences: FileMintPreferences,
        templateID: String? = nil,
        initialText: String? = nil,
        clipboardImage: ClipboardImage? = nil,
        initialFollowUp: CreationFollowUp? = nil,
        capturedAt: Date? = nil,
        templateSnapshot: FileTemplate? = nil,
        documentTemplates: DocumentTemplateStore = DocumentTemplateStore(),
        external: ExternalDraftPresentation? = nil,
        fromFinder: Bool = false,
        finderVolumes: [FinderExternalVolume] = [],
        recovery: CreationRecovery? = nil
    ) {
        if panel != nil {
            bringPanelForward(selectFileName: false)
            return
        }
        guard initialText == nil || (clipboardImage == nil && templateID == nil) else { return }
        guard external == nil || (initialText == nil && clipboardImage == nil) else { return }

        clearDocumentPreview()
        openingEnabled = preferences.creationOpeningEnabled
        previewEnabled = preferences.templatePreviewEnabled
        editingContent = false
        pendingFollowUp = initialFollowUp
        usesRequestFallback = initialText != nil || clipboardImage != nil
        externalPresentation = external
        destinationSource = external != nil ? .external : (fromFinder ? .finder : .app)
        self.finderVolumes = finderVolumes
        finderDirectoryIdentity = finderVolumes.isEmpty ? nil : try? CreationDirectoryIdentity.capture(defaultDirectory)
        rejectedRequestMessage = recovery?.message(preferences.language)
        temporaryApplication = nil
        creationApplications = preferences.creationApplications
        templates = preferences.templates
        if let templateSnapshot, let index = templates.firstIndex(where: { $0.id == templateSnapshot.id }) { templates[index] = templateSnapshot }
        self.clipboardImage = clipboardImage
        self.documentTemplates = documentTemplates
        language = preferences.language
        revealAfterCreation = preferences.revealAfterCreation
        hasEditedFileName = false
        draft = CustomFileDraft(templates: templates, defaultTemplateIDs: preferences.defaultTemplateIDs, capturedAt: capturedAt ?? Date())
        if let initialText { draft.updateContent(initialText) }
        allOptions = FileFormatCatalog.options(from: templates)
        suggestions = allOptions
        if let option = allOptions.first(where: { $0.templateID == templateID }) {
            draft.selectFormat(option, templates: templates)
        }
        if let external {
            draft = external.seed.draft
            hasEditedFileName = external.seed.hasExplicitName
        }
        appliedExtension = clipboardImage == nil ? draft.extensionInput : "png"
        locationSelection = CustomFileLocationSelection(directoryURL: defaultDirectory)

        let creationPanel = makePanel()
        panel = creationPanel
        applyAccentColor(preferences)
        refreshDestinationMenu()
        refreshExternalNotice()
        bringPanelForward(selectFileName: true)

    }

    private func makePanel() -> NSPanel {
        let creationPanel = CreationPanel(
            contentRect: NSRect(x: 0, y: 0, width: Self.panelWidth, height: openingEnabled ? 620 : 570),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        creationPanel.identifier = NSUserInterfaceItemIdentifier(
            "io.github.daigua.filemint.custom-file"
        )
        creationPanel.onCreate = { [weak self] in self?.createRequestedFile(nil) }
        creationPanel.title = FileMintStrings.text(externalPresentation != nil ? .customNewFile : clipboardImage != nil ? .pasteImageFile :
            (draft.hasEditedContent ? .newFileFromClipboard : .customNewFile), language: language)
        creationPanel.titlebarAppearsTransparent = true
        creationPanel.backgroundColor = FileMintStyle.surfaceNS
        creationPanel.isReleasedWhenClosed = false
        creationPanel.hidesOnDeactivate = false
        creationPanel.isFloatingPanel = true
        creationPanel.becomesKeyOnlyIfNeeded = false
        creationPanel.level = .modalPanel
        creationPanel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        creationPanel.animationBehavior = .utilityWindow
        creationPanel.delegate = self
        creationPanel.contentView = makeContentView(for: creationPanel)
        fitContent(in: creationPanel)
        creationPanel.initialFirstResponder = filenameError == .missingProject ? projectField : fileNameField
        creationPanel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        creationPanel.standardWindowButton(.zoomButton)?.isHidden = true
        creationPanel.center()
        return creationPanel
    }

    private func makeContentView(for creationPanel: CreationPanel) -> NSView {
        let container = CreationCanvas()

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.detachesHiddenViews = true
        stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack)
        contentStack = stack

        let heading = NSTextField(labelWithString: creationPanel.title)
        heading.font = .systemFont(ofSize: 23, weight: .bold)
        heading.textColor = FileMintStyle.inkNS
        let templateLabel = wrappingLabel(clipboardImage == nil ? templateLabelText
            : FileMintStrings.text(.clipboardImageHint, language: language), maximumNumberOfLines: 2)
        templateLabel.font = .systemFont(ofSize: 12)
        selectedTemplateLabel = templateLabel
        let identityText = NSStackView(views: [heading, templateLabel])
        identityText.orientation = .vertical
        identityText.alignment = .leading
        identityText.spacing = 4
        let glyph = NSImageView(image: FileMintStyle.documentGlyph(appliedExtension))
        glyph.imageScaling = .scaleProportionallyUpOrDown
        glyph.setAccessibilityElement(false)
        glyph.widthAnchor.constraint(equalToConstant: 42).isActive = true
        glyph.heightAnchor.constraint(equalToConstant: 46).isActive = true
        formatGlyph = glyph
        let identity = NSStackView(views: [glyph, identityText])
        identity.alignment = .centerY
        identity.spacing = 12
        templateLabel.widthAnchor.constraint(lessThanOrEqualTo: identityText.widthAnchor).isActive = true

        let nameField = NSTextField(string: selectedTemplate?.suggestedFileName ?? "Untitled.\(draft.extensionInput)")
        if let external = externalPresentation { nameField.stringValue = external.seed.fileName }
        if clipboardImage != nil { nameField.stringValue = FileMintStrings.text(.imageFileName, language: language) }
        nameField.placeholderString = "Untitled." + appliedExtension
        nameField.setAccessibilityIdentifier("creation.filename")
        nameField.controlSize = .regular
        nameField.setAccessibilityLabel(FileMintStrings.text(.fileName, language: language))
        nameField.font = .systemFont(ofSize: 15)
        nameField.bezelStyle = .roundedBezel
        MintFocusOutline.install(on: nameField)
        nameField.textColor = FileMintStyle.inkNS
        nameField.translatesAutoresizingMaskIntoConstraints = false
        nameField.delegate = self
        fileNameField = nameField

        let destinationButton = CreationPopUpButton(frame: .zero, pullsDown: false)
        destinationButton.controlSize = .small
        destinationButton.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        destinationButton.translatesAutoresizingMaskIntoConstraints = false
        destinationPopUpButton = destinationButton

        let formatControl = makeFormatControl()
        formatControl.controlSize = .small
        formatControl.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        formatControl.setAccessibilityLabel(FileMintStrings.text(.fileFormat, language: language))
        formatControl.translatesAutoresizingMaskIntoConstraints = false

        let nameColumn = fieldColumn(.fileName, control: nameField)
        let formatColumn = fieldColumn(.fileFormat, control: formatControl)
        formatColumn.widthAnchor.constraint(equalToConstant: 106).isActive = true
        let firstRow = NSStackView(views: [nameColumn, formatColumn])
        firstRow.orientation = .horizontal
        firstRow.alignment = .top
        firstRow.spacing = 12
        nameColumn.widthAnchor.constraint(equalTo: firstRow.widthAnchor, constant: -118).isActive = true
        nameField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let actionPicker = CreationPopUpButton(frame: .zero, pullsDown: false)
        actionPicker.addItem(withTitle: actionText(.followTemplate))
        for kind in TemplateCreationAction.Kind.allCases { actionPicker.addItem(withTitle: actionText(kind.textKey)) }
        actionPicker.target = self; actionPicker.action = #selector(changeCreationAction(_:))
        actionPicker.setAccessibilityLabel(actionText(.openingEnabled))
        actionPicker.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        actionPicker.cell?.lineBreakMode = .byTruncatingTail
        actionPopUp = actionPicker
        let chooseApp = CreationButton(title: actionText(.chooseApp), target: self, action: #selector(chooseCreationApp(_:)))
        chooseApp.bezelStyle = .rounded; chooseApp.controlSize = .small
        chooseApp.imagePosition = .imageLeading
        chooseApp.imageScaling = .scaleProportionallyDown
        chooseApp.setAccessibilityIdentifier("creation.chooseApplication")
        chooseApp.cell?.lineBreakMode = .byTruncatingMiddle
        chooseApp.widthAnchor.constraint(lessThanOrEqualToConstant: 200).isActive = true
        chooseAppButton = chooseApp
        let actions = NSStackView(views: [actionPicker, chooseApp])
        actions.orientation = .horizontal; actions.spacing = 8; actions.detachesHiddenViews = true
        actions.isHidden = !openingEnabled; actionRow = actions
        let project = NSTextField(string: "")
        project.bezelStyle = .roundedBezel
        MintFocusOutline.install(on: project)
        project.delegate = self
        project.font = .systemFont(ofSize: 13)
        project.setAccessibilityLabel(actionText(.projectName))
        project.setAccessibilityIdentifier("creation.project")
        project.widthAnchor.constraint(equalToConstant: 168).isActive = true
        projectField = project
        let projectTitle = NSTextField(labelWithString: actionText(.projectName))
        projectTitle.font = .systemFont(ofSize: 12, weight: .medium)
        projectTitle.textColor = FileMintStyle.inkNS
        projectLabel = projectTitle
        let hint = NSTextField(labelWithString: "")
        hint.font = .systemFont(ofSize: 12)
        hint.lineBreakMode = .byTruncatingMiddle
        hint.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        hint.setContentHuggingPriority(.defaultLow, for: .horizontal)
        ruleHint = hint
        let restore = CreationButton(title: actionText(.useFilenameRule), target: self, action: #selector(restoreFilenameRule))
        restore.controlSize = .small
        restore.bezelStyle = .rounded
        restore.setAccessibilityIdentifier("creation.restoreFilenameRule")
        restoreRuleButton = restore
        let rule = NSStackView(views: [projectTitle, project, hint, restore])
        rule.orientation = .horizontal
        rule.alignment = .centerY
        rule.detachesHiddenViews = true
        rule.spacing = 8
        rule.isHidden = true
        ruleRow = rule

        let formatHint = wrappingLabel(FileMintStrings.text(.formatHint, language: language), maximumNumberOfLines: 2)
        formatHintView = formatHint
        formatComboBox?.toolTip = formatHint.stringValue
        let form = NSStackView(views: [firstRow, formatHint, rule, fieldColumn(.saveLocation, control: destinationButton), actions])
        form.orientation = .vertical
        form.alignment = .leading
        form.spacing = 14
        form.setCustomSpacing(7, after: firstRow)
        form.detachesHiddenViews = true
        for row in form.arrangedSubviews { row.widthAnchor.constraint(equalTo: form.widthAnchor).isActive = true }
        form.translatesAutoresizingMaskIntoConstraints = false

        let contentHeader = NSView()
        contentHeader.translatesAutoresizingMaskIntoConstraints = false
        let contentLabel = NSTextField(
            labelWithString: FileMintStrings.text(.initialContent, language: language)
        )
        contentLabel.font = .systemFont(ofSize: 11, weight: .medium)
        contentLabel.textColor = FileMintStyle.inkNS
        contentLabel.translatesAutoresizingMaskIntoConstraints = false
        self.contentLabel = contentLabel
        let encodingLabel = CreationButton(title: FileMintStrings.text(.paste, language: language), target: self, action: #selector(pasteContent(_:)))
        encodingLabel.bezelStyle = .rounded
        encodingLabel.controlSize = .small
        encodingLabel.translatesAutoresizingMaskIntoConstraints = false
        pasteButton = encodingLabel
        contentHeader.addSubview(contentLabel)
        contentHeader.addSubview(encodingLabel)
        let editButton = CreationButton(title: actionText(.editContent), target: self, action: #selector(editOrPreviewContent(_:)))
        editButton.bezelStyle = .rounded; editButton.controlSize = .small
        editButton.translatesAutoresizingMaskIntoConstraints = false
        contentHeader.addSubview(editButton)
        editButton.isHidden = clipboardImage != nil || !previewEnabled
        editContentButton = editButton
        NSLayoutConstraint.activate([
            editButton.trailingAnchor.constraint(equalTo: encodingLabel.leadingAnchor, constant: -8),
            editButton.centerYAnchor.constraint(equalTo: contentHeader.centerYAnchor)
        ])
        if let clipboardImage {
            contentLabel.stringValue = FileMintStrings.text(.imagePreview, language: language)
                + " · \(clipboardImage.width) × \(clipboardImage.height) px"
            encodingLabel.isHidden = true
        }

        let scrollView = NSScrollView()
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = true
        scrollView.backgroundColor = FileMintStyle.backgroundNS
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        let textView = FileMintTextView(frame: NSRect(x: 0, y: 0, width: 500, height: 118))
        textView.setAccessibilityLabel(FileMintStrings.text(.initialContent, language: language))
        textView.isEditable = true
        textView.isSelectable = true
        textView.isRichText = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.allowsUndo = true
        textView.drawsBackground = true
        textView.backgroundColor = FileMintStyle.backgroundNS
        textView.textColor = FileMintStyle.inkNS
        textView.textContainerInset = NSSize(width: 10, height: 9)
        textView.font = .monospacedSystemFont(ofSize: 12.5, weight: .regular)
        textView.string = draft.content
        textView.delegate = self
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(
            width: CGFloat.greatestFiniteMagnitude,
            height: CGFloat.greatestFiniteMagnitude
        )
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        scrollView.documentView = textView
        MintFocusOutline.install(on: scrollView, radius: FileMintStyle.rowRadius)
        contentTextView = textView
        textScrollView = scrollView
        let contentBox = NSView()
        contentBox.wantsLayer = true
        contentBox.layer?.cornerRadius = FileMintStyle.rowRadius
        contentBox.layer?.masksToBounds = true
        contentBox.translatesAutoresizingMaskIntoConstraints = false
        contentBox.addSubview(scrollView)
        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: contentBox.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: contentBox.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: contentBox.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: contentBox.bottomAnchor)
        ])
        contentContainer = contentBox
        var contentArea: NSView = contentBox
        if let clipboardImage {
            let preview = NSImageView(frame: NSRect(x: 0, y: 0, width: 500, height: 155))
            preview.image = NSImage(data: clipboardImage.preview)
            preview.imageScaling = .scaleProportionallyUpOrDown
            preview.translatesAutoresizingMaskIntoConstraints = false
            preview.imageFrameStyle = .grayBezel
            preview.setAccessibilityLabel(contentLabel.stringValue)
            imagePreviewView = preview
            contentArea = preview
        }

        let placeholderHint = wrappingLabel(
            FileMintStrings.text(.contentHint, language: language),
            maximumNumberOfLines: 2
        )
        contentHint = placeholderHint
        if clipboardImage != nil { formatHint.isHidden = true; placeholderHint.isHidden = true }

        let separator = NSBox()
        separator.boxType = .separator
        separator.translatesAutoresizingMaskIntoConstraints = false

        let footer = NSView()
        footer.translatesAutoresizingMaskIntoConstraints = false
        let cancelButton = CreationFooterButton(
            title: FileMintStrings.text(.cancel, language: language),
            target: self,
            action: #selector(cancelPanel(_:))
        )
        self.cancelButton = cancelButton
        cancelButton.focusRingType = .none
        cancelButton.bezelStyle = .rounded
        cancelButton.keyEquivalent = "\u{1b}"
        let createButton = CreationFooterButton(
            title: FileMintStrings.text(.create, language: language),
            target: self,
            action: #selector(createRequestedFile(_:))
        )
        self.createButton = createButton
        createButton.focusRingType = .none
        createButton.bezelStyle = .rounded
        createButton.keyEquivalent = "\r"
        let buttonStack = NSStackView(views: [cancelButton, createButton])
        buttonStack.orientation = .horizontal
        buttonStack.alignment = .centerY
        buttonStack.spacing = 8
        buttonStack.translatesAutoresizingMaskIntoConstraints = false
        footer.addSubview(buttonStack)
        let shortcut = wrappingLabel(FileMintStrings.text(.newFileShortcut, language: language), maximumNumberOfLines: 1)
        shortcut.translatesAutoresizingMaskIntoConstraints = false
        footer.addSubview(shortcut)
        NSLayoutConstraint.activate([
            shortcut.leadingAnchor.constraint(equalTo: footer.leadingAnchor),
            shortcut.centerYAnchor.constraint(equalTo: footer.centerYAnchor)
        ])

        let notice = wrappingLabel("", maximumNumberOfLines: 5)
        notice.setAccessibilityIdentifier("creation.notice")
        notice.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        notice.textColor = .secondaryLabelColor
        notice.isHidden = true
        requestNotice = notice
        let dismissNotice = CreationButton(title: LauncherText.closeNotice.text(language), target: self,
                                          action: #selector(dismissExternalRequestNotice))
        dismissNotice.bezelStyle = .inline
        dismissNotice.controlSize = .small
        dismissNotice.isHidden = true
        dismissRequestNotice = dismissNotice
        for view in [identity, notice, dismissNotice, form, contentHeader, contentArea, placeholderHint, separator, footer] {
            stack.addArrangedSubview(view)
            view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        stack.setCustomSpacing(20, after: identity)
        stack.setCustomSpacing(5, after: contentHeader)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 27),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -27),
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 23),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: container.bottomAnchor, constant: -23),

            nameField.heightAnchor.constraint(equalToConstant: 30),
            destinationButton.heightAnchor.constraint(equalToConstant: 26),
            formatControl.heightAnchor.constraint(equalToConstant: 26),

            contentLabel.leadingAnchor.constraint(equalTo: contentHeader.leadingAnchor),
            contentLabel.centerYAnchor.constraint(equalTo: contentHeader.centerYAnchor),
            encodingLabel.trailingAnchor.constraint(equalTo: contentHeader.trailingAnchor),
            encodingLabel.centerYAnchor.constraint(equalTo: contentHeader.centerYAnchor),
            contentHeader.heightAnchor.constraint(equalToConstant: 20),

            contentArea.heightAnchor.constraint(equalToConstant: 155),
            separator.heightAnchor.constraint(equalToConstant: 1),
            footer.heightAnchor.constraint(equalToConstant: 32),
            buttonStack.trailingAnchor.constraint(equalTo: footer.trailingAnchor),
            buttonStack.centerYAnchor.constraint(equalTo: footer.centerYAnchor)
        ])

        creationPanel.defaultButtonCell = createButton.cell as? NSButtonCell
        creationPanel.focusOrder = [nameField, formatControl, project, restore, destinationButton, dismissNotice, actionPicker, chooseApp, textView, editButton, encodingLabel, cancelButton, createButton]
        updateActionControls()
        if clipboardImage == nil { updateContentField() }
        return container
    }

    private func makeFormatControl() -> NSControl {
        if clipboardImage != nil {
            let menu = CreationPopUpButton(frame: .zero, pullsDown: false)
            menu.addItems(withTitles: ClipboardImage.outputFormats.map { $0.rawValue.uppercased() })
            menu.setAccessibilityIdentifier("creation.imageFormat")
            menu.target = self
            menu.action = #selector(changeImageFormat(_:))
            imageFormatButton = menu
            return menu
        }
        let comboBox = CreationComboBox()
        comboBox.isEditable = true
        MintFocusOutline.install(on: comboBox)
        comboBox.completes = false
        comboBox.usesDataSource = true
        comboBox.dataSource = self
        comboBox.delegate = self
        comboBox.stringValue = draft.extensionInput
        comboBox.numberOfVisibleItems = min(8, allOptions.count)
        formatComboBox = comboBox
        return comboBox
    }

    @objc private func changeImageFormat(_ sender: NSPopUpButton) {
        guard !isCreating, let fileNameField, ClipboardImage.outputFormats.indices.contains(sender.indexOfSelectedItem) else { return }
        let format = ClipboardImage.outputFormats[sender.indexOfSelectedItem]
        guard let name = FilenamePolicy.fileName(fileNameField.stringValue, applyingFileExtension: format.suffix,
                                                replacingFileExtension: appliedExtension) else { return }
        pendingFollowUp = nil
        fileNameField.stringValue = name
        updateImageFormat(format, suffix: format.suffix)
    }

    private func updateImageFormat(_ format: ImageOutputFormat, suffix: String) {
        guard let clipboardImage else { return }
        appliedExtension = suffix
        fileNameField?.placeholderString = "Untitled." + suffix
        imageFormatButton?.selectItem(withTitle: format.rawValue.uppercased())
        formatGlyph?.image = FileMintStyle.documentGlyph(suffix)
        selectedTemplateLabel?.stringValue = FileMintStrings.text(format == .jpeg ? .clipboardJPEGHint : .clipboardImageHint,
                                                                 language: language)
        if let panel { fitContent(in: panel) }
        guard let thumbnail = NSImage(data: clipboardImage.preview) else { return }
        imagePreviewView?.image = format == .png ? thumbnail : NSImage(size: thumbnail.size, flipped: false) { rect in
            NSColor.white.setFill()
            rect.fill()
            thumbnail.draw(in: rect)
            return true
        }
    }

    private func formLabel(_ key: FileMintTextKey) -> NSTextField {
        let label = NSTextField(labelWithString: FileMintStrings.text(key, language: language))
        label.font = .systemFont(ofSize: 12, weight: .medium)
        label.textColor = FileMintStyle.inkNS
        label.alignment = .left
        return label
    }

    private func fieldColumn(_ key: FileMintTextKey, control: NSView) -> NSStackView {
        let stack = NSStackView(views: [formLabel(key), control])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 7
        stack.translatesAutoresizingMaskIntoConstraints = false
        control.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        return stack
    }

    private func wrappingLabel(
        _ text: String,
        maximumNumberOfLines: Int
    ) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: text)
        label.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        label.textColor = FileMintStyle.mutedNS
        label.maximumNumberOfLines = maximumNumberOfLines
        return label
    }

    private func bringPanelForward(selectFileName: Bool, requestActivation: Bool = false) {
        guard let panel else {
            return
        }

        if requestActivation || externalPresentation != nil {
            // An external host launch has no foreground activation to inherit.
            // Use the single explicit activation path verified by the launcher probe.
            NSApp.activate(ignoringOtherApps: true)
        } else if #available(macOS 14.0, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }

        let windowToFocus = panel.attachedSheet ?? panel
        windowToFocus.makeKeyAndOrderFront(nil)
        windowToFocus.orderFrontRegardless()

        if selectFileName, panel.attachedSheet == nil {
            if filenameError == .missingProject {
                panel.makeFirstResponder(projectField)
                return
            }
            panel.makeFirstResponder(fileNameField)
            fileNameField?.selectText(nil)
            if !appliedExtension.isEmpty, let field = fileNameField,
               let editor = field.currentEditor() as? NSTextView {
                let suffix = "." + appliedExtension
                if field.stringValue.lowercased().hasSuffix(suffix.lowercased()) {
                    let length = (field.stringValue as NSString).length - (suffix as NSString).length
                    if length > 0 { editor.setSelectedRange(NSRange(location: 0, length: length)) }
                }
            }
        }
    }

    private func refreshDestinationMenu() {
        guard let destinationPopUpButton,
              let directoryURL = locationSelection?.directoryURL else {
            return
        }

        let menu = NSMenu()
        let currentItem = NSMenuItem(
            title: externalPresentation?.directory.needsSelection == true ? LauncherText.chooseLocation.text(language)
                : (directoryURL.path as NSString).abbreviatingWithTildeInPath,
            action: nil,
            keyEquivalent: ""
        )
        currentItem.state = .on
        currentItem.image = NSImage(systemSymbolName: "folder", accessibilityDescription: nil)
        menu.addItem(currentItem)
        menu.addItem(.separator())

        let chooseItem = NSMenuItem(
            title: FileMintStrings.text(.chooseOtherFolder, language: language),
            action: #selector(chooseOtherFolder(_:)),
            keyEquivalent: ""
        )
        chooseItem.target = self
        menu.addItem(chooseItem)

        destinationPopUpButton.menu = menu
        destinationPopUpButton.selectItem(at: 0)
        destinationPopUpButton.toolTip = directoryURL.path
        destinationPopUpButton.setAccessibilityLabel(
            FileMintStrings.text(.saveLocation, language: language)
        )
    }

    @objc private func chooseOtherFolder(_ sender: Any?) {
        guard let panel,
              directoryPicker == nil,
              var selection = locationSelection,
              !selection.isBrowsing else {
            return
        }

        selection.beginBrowsing()
        locationSelection = selection
        refreshDestinationMenu()

        let picker = NSOpenPanel()
        picker.identifier = NSUserInterfaceItemIdentifier(
            "io.github.daigua.filemint.custom-file-location"
        )
        picker.title = FileMintStrings.text(.chooseOtherFolder, language: language)
        picker.directoryURL = selection.directoryURL
        picker.canChooseFiles = false
        picker.canChooseDirectories = true
        picker.allowsMultipleSelection = false
        picker.canCreateDirectories = true
        picker.resolvesAliases = true
        directoryPicker = picker

        picker.beginSheetModal(for: panel) { [weak self] response in
            Task { @MainActor in
                guard let self, self.panel === panel else {
                    return
                }

                let selectedDirectory = response == .OK ? self.directoryPicker?.url : nil
                self.locationSelection?.finishBrowsing(
                    selectedDirectoryURL: selectedDirectory
                )
                self.directoryPicker = nil
                if let selectedDirectory {
                    self.dismissExternalRequestNotice()
                    if self.externalPresentation != nil { self.selectExternalDirectory(selectedDirectory) }
                    else { self.destinationSource = .app }
                }
                self.refreshDestinationMenu()
                self.bringPanelForward(selectFileName: false)
            }
        }
    }

    @objc private func cancelPanel(_ sender: Any?) {
        guard !isCreating else { return }
        closePanel(with: .cancel)
    }

    @objc private func createRequestedFile(_ sender: Any?) {
        guard !isCreating, panel?.attachedSheet == nil, directoryPicker == nil else { return }
        guard (panel?.firstResponder as? NSTextView)?.hasMarkedText() != true else { return }
        guard renderError == nil else { return }
        guard filenameError == nil else {
            panel?.makeFirstResponder(!hasEditedFileName && selectedTemplate?.usesProject == true ? projectField : fileNameField)
            return
        }
        if let external = externalPresentation {
            guard !external.directory.isChecking else { return }
            guard external.validateTemplate(draft.selectedTemplateID) else {
                showError(ExternalInvocationError.templateUnavailable)
                return
            }
            if external.directory.needsSelection { chooseOtherFolder(nil); return }
            if external.directory.identity == nil {
                if external.directory.error == .authorizationRequired { authorizeForRetry(external.directory.url) }
                else { chooseOtherFolder(nil) }
                return
            }
        }
        guard let directoryURL = locationSelection?.directoryURL,
              let fileName = resolvedFileName() else {
            showError(invalidExtensionError())
            return
        }

        createFile(named: fileName, in: directoryURL)
    }

    private func resolvedFileName() -> String? {
        guard filenameError == nil else { return nil }
        if clipboardImage != nil, let value = fileNameField?.stringValue {
            return FilenamePolicy.fileName(value, applyingFileExtension: appliedExtension)
        }
        if let document = selectedTemplate?.document, let value = fileNameField?.stringValue {
            return FilenamePolicy.fileName(value, applyingFileExtension: document.kind.rawValue)
        }
        guard let fileExtension = draft.normalizedFileExtension,
              let fieldValue = fileNameField?.stringValue else {
            return nil
        }
        return FilenamePolicy.fileName(fieldValue, applyingFileExtension: fileExtension)
    }

    private func createFile(
        named fileName: String,
        in directoryURL: URL,
        replacement: FileReplacementTarget? = nil,
        allowsAuthorization: Bool = true
    ) {
        guard !isCreating else { return }
        isCreating = true
        setDraftInputsEnabled(false)
        createButton?.isEnabled = false
        cancelButton?.isEnabled = false
        panel?.standardWindowButton(.closeButton)?.isEnabled = false
        let image = clipboardImage
        let customTemplate = FileTemplate(id: "custom", displayName: "Custom", suggestedFileName: fileName,
                                          group: "Custom", content: draft.content, rank: 0,
                                          fileExtension: image == nil ? draft.normalizedFileExtension : appliedExtension)
        let template = selectedTemplate?.document != nil && image == nil ? selectedTemplate! : customTemplate
        let boundVolumes = destinationSource == .finder ? finderVolumes : []
        let request = FileCreationRequest(destinationDirectory: directoryURL, template: template,
                                          requestedFileName: fileName,
                                          collisionStrategy: image != nil || template.document != nil ? .increment : (replacement == nil ? .fail : .replace),
                                          contentMode: draft.hasEditedContent ? .verbatim : .template,
                                          capturedAt: draft.capturedAt,
                                          expectedDirectoryIdentity: externalPresentation?.directory.identity
                                            ?? (!boundVolumes.isEmpty ? finderDirectoryIdentity : nil),
                                          finderRoots: destinationSource == .finder ? finderRoots?(boundVolumes) ?? [] : nil,
                                          finderVolumes: boundVolumes, replacement: replacement)
        let externalAccess = externalPresentation?.directory
        externalAccess?.beginOperation()
        let assets = documentTemplates
        let followUp = pendingFollowUp ?? snapshotFollowUp?(!usesRequestFallback ? selectedTemplate : nil, draft.actionSelection, temporaryApplication)
        pendingFollowUp = followUp
        let completion = completeCreation
        let language = self.language
        let basicReveal = revealAfterCreation
        Task {
            defer { externalAccess?.endOperation() }
            let configuredAccess = startFolderAccess?(directoryURL, destinationSource, boundVolumes) ?? []
            defer { configuredAccess.forEach { $0.stopAccessingSecurityScopedResource() } }
            let accessed = directoryURL.startAccessingSecurityScopedResource()
            defer { if accessed { directoryURL.stopAccessingSecurityScopedResource() } }
            let outcome = await Task.detached(priority: .userInitiated) {
                Result {
                    var submission = request
                    submission.fileData = try image?.data(forExtension: request.template.fileExtension)
                    return try FileCreationService(documentTemplates: assets).createFile(submission)
                }
            }.value
            var permissionIssue: CreationRecovery?
            if case .failure(let error) = outcome, FolderAccess.isPermissionError(error) {
                // Keep inputs locked and access alive while checking this exact
                // destination. A restored bookmark is not proof of write access.
                permissionIssue = await checkCreationFolder?(directoryURL, !configuredAccess.isEmpty) ?? .authorize
            }
            isCreating = false
            setDraftInputsEnabled(true)
            updateCreateAvailability()
            cancelButton?.isEnabled = true
            panel?.standardWindowButton(.closeButton)?.isEnabled = true
            switch outcome {
            case .success(let result):
                closePanel(with: .OK)
                if let completion { await completion(result, followUp, language) }
                else if basicReveal { NSWorkspace.shared.activateFileViewerSelecting([result.createdURL]) }
            case .failure(FileMintError.fileAlreadyExists(_, let replacement?)):
                confirmReplacement(of: replacement)
            case .failure(let error):
                if allowsAuthorization, let issue = permissionIssue, issue == .authorize || issue == .renew {
                    authorizeForRetry(directoryURL, reason: issue)
                } else if let issue = permissionIssue ?? CreationRecovery.issue(for: error) {
                    showRecovery(issue)
                } else { showError(error) }
            }
        }
    }

    private func showRecovery(_ issue: CreationRecovery) {
        guard let panel else { return }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = FileMintStrings.text(.createFileErrorTitle, language: language)
        alert.informativeText = issue.message(language) + "\n" + (language.resolved() == .chinese
            ? "草稿已保留，请核对后再创建。" : "Your draft is still here. Review it before creating again.")
        alert.addButton(withTitle: language.resolved() == .chinese ? "返回草稿" : "Back to Draft")
        if issue.offersLocationChange {
            alert.addButton(withTitle: FileMintStrings.text(.chooseOtherFolder, language: language))
        }
        alert.beginSheetModal(for: panel) { [weak self] response in
            guard let self, self.panel === panel else { return }
            if response == .alertSecondButtonReturn { self.chooseOtherFolder(nil) }
            else { self.bringPanelForward(selectFileName: false) }
        }
    }

    private func authorizeForRetry(_ directory: URL, reason: CreationRecovery = .authorize) {
        guard let panel else { return }
        let picker = FolderAccess.authorizationPanel(for: directory, selection: .folder, language: language,
            detail: reason.message(language) + "\n" + FileMintStrings.text(.directoryWriteAuthorizationHint, language: language))
        picker.beginSheetModal(for: panel) { [weak self] response in
            guard response == .OK, let url = picker.url else {
                guard let self, self.panel === panel else { return }
                self.showExternalRequestNotice(self.language.resolved() == .chinese
                    ? "已取消授权，草稿仍保留。可更改保存位置，或再点「创建」重试。"
                    : "Authorization cancelled. Your draft is intact. Change the save location or choose Create to retry.")
                return
            }
            defer { url.stopAccessingSecurityScopedResource() }
            guard let self, self.panel === panel, let remember = self.rememberAuthorizedFolder else { return }
            let selectedPath = url.resolvingSymlinksInPath().standardizedFileURL.path
            let selected = URL(fileURLWithPath: selectedPath, isDirectory: true)
            let isOriginal = selected.path == directory.resolvingSymlinksInPath().standardizedFileURL.path
            if self.destinationSource == .finder, isOriginal,
               FolderScope.directoryAccess(directory, in: self.finderRoots?(self.finderVolumes) ?? []) != .allowed {
                self.showRecovery(.outsideScope)
                return
            }
            if self.destinationSource == .finder, isOriginal, !self.finderVolumes.isEmpty {
                guard let identity = try? CreationDirectoryIdentity.capture(directory),
                      self.finderDirectoryIdentity == nil || self.finderDirectoryIdentity == identity else {
                    self.showRecovery(.changed)
                    return
                }
                self.finderDirectoryIdentity = identity
            }
            do { try remember(url) }
            catch { self.showRecovery(.grantStore); return }
            self.dismissExternalRequestNotice()
            if self.externalPresentation != nil {
                self.selectExternalDirectory(selected, nativeSelection: false)
                return
            }
            if !isOriginal { self.destinationSource = .app }
            self.locationSelection?.selectDirectory(self.destinationSource == .finder ? directory : selected)
            self.refreshDestinationMenu()
            if isOriginal,
               let name = self.resolvedFileName() {
                self.createFile(named: name, in: self.destinationSource == .finder ? directory : selected, allowsAuthorization: false)
            }
        }
    }

    private func setDraftInputsEnabled(_ enabled: Bool) {
        fileNameField?.isEnabled = enabled
        projectField?.isEnabled = enabled
        restoreRuleButton?.isEnabled = enabled
        formatComboBox?.isEnabled = enabled
        imageFormatButton?.isEnabled = enabled
        destinationPopUpButton?.isEnabled = enabled
        contentTextView?.isEditable = enabled && clipboardImage == nil && selectedTemplate?.document == nil && (!previewEnabled || editingContent)
        actionPopUp?.isEnabled = enabled
        chooseAppButton?.isEnabled = enabled
        editContentButton?.isEnabled = enabled
        pasteButton?.isEnabled = enabled
    }

    @objc private func pasteContent(_ sender: Any?) {
        guard let textView = contentTextView else { return }
        guard let text = NSPasteboard.general.string(forType: .string) else {
            showError(NSError(domain: "FileMint", code: 2, userInfo: [NSLocalizedDescriptionKey:
                FileMintStrings.text(.noClipboardText, language: language)]))
            return
        }
        panel?.makeFirstResponder(textView)
        textView.breakUndoCoalescing()
        textView.insertText(text, replacementRange: textView.selectedRange())
        textView.breakUndoCoalescing()
    }

    private func confirmReplacement(of replacement: FileReplacementTarget) {
        guard let panel else {
            return
        }

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = FileMintStrings.text(.replaceExistingFileTitle, language: language)
        alert.informativeText = FileMintStrings.replaceExistingFileMessage(
            fileName: replacement.url.lastPathComponent,
            language: language
        )
        alert.addButton(withTitle: FileMintStrings.text(.cancel, language: language))
        alert.addButton(withTitle: FileMintStrings.text(.replace, language: language))
        // NSAlert recognizes Cancel and otherwise gives Return to the next
        // button. Pin the non-destructive default explicitly after loading it.
        alert.window.defaultButtonCell = alert.buttons[0].cell as? NSButtonCell
        alert.buttons[0].keyEquivalent = "\r"
        alert.buttons[0].keyEquivalentModifierMask = []
        alert.buttons[1].keyEquivalent = ""
        alert.beginSheetModal(for: panel) { [weak self] response in
            guard response == .alertSecondButtonReturn else {
                return
            }
            Task { @MainActor in
                guard let self, self.panel === panel else { return }
                self.createFile(
                    named: replacement.url.lastPathComponent,
                    in: replacement.url.deletingLastPathComponent(),
                    replacement: replacement
                )
            }
        }
    }

    private func closePanel(with response: NSApplication.ModalResponse) {
        guard let panel else {
            return
        }

        if NSApp.modalWindow === panel {
            NSApp.stopModal(withCode: response)
        }
        panel.close()
    }

    private func updateSuggestions(for query: String) {
        suggestions = FileFormatCatalog.matching(query, in: allOptions)
        formatComboBox?.numberOfVisibleItems = max(1, min(7, suggestions.count))
        formatComboBox?.reloadData()
    }

    private func updateCreateAvailability() {
        createButton?.isEnabled = !isCreating && filenameError == nil && renderError == nil && externalPresentation?.directory.isChecking != true
    }

    @objc private func restoreFilenameRule() {
        guard !isCreating, selectedTemplate?.filenameRule != nil else { return }
        hasEditedFileName = false
        updateContentField()
        panel?.makeFirstResponder(filenameError == .missingProject ? projectField : fileNameField)
    }

    private func updateFilenameRule() {
        filenameError = nil
        defer { updateCreateAvailability() }
        guard let template = selectedTemplate, let rule = template.filenameRule else {
            ruleRow?.isHidden = true
            fileNameField?.placeholderString = "Untitled." + draft.extensionInput
            return
        }
        ruleRow?.isHidden = false
        let manual = hasEditedFileName
        let showProject = template.usesProject && !manual
        projectField?.isHidden = !showProject
        projectLabel?.isHidden = !showProject
        restoreRuleButton?.isHidden = !manual
        fileNameField?.placeholderString = actionText(.generatedFilename)
        let project = projectOverrides[template.id] ?? rule.defaultProject ?? ""
        if projectField?.stringValue != project { projectField?.stringValue = project }
        if manual {
            let name = fileNameField?.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if name.isEmpty || name == "." || name == ".." { filenameError = .missingName }
        } else {
            do {
                let name = try template.resolvedFileName(capturedAt: draft.capturedAt, project: project)
                if fileNameField?.stringValue != name { fileNameField?.stringValue = name }
            } catch {
                filenameError = (error as? FilenameRuleError) ?? .invalidToken
                fileNameField?.stringValue = ""
            }
        }
        let pattern = template.suggestedFileName
        let usesDate = pattern.contains("{{date}}") || pattern.contains("{{year}}")
        let summary = manual ? actionText(.manualFilename) : (usesDate ? "UTC · " : "") + pattern
        ruleHint?.stringValue = filenameError?.message(language) ?? summary
        ruleHint?.toolTip = ruleHint?.stringValue
        ruleHint?.textColor = filenameError == nil || filenameError == .missingProject ? FileMintStyle.mutedNS : .systemRed
    }

    private func updateContentField() {
        updateFilenameRule()
        selectedTemplateLabel?.stringValue = templateLabelText
        formatGlyph?.image = FileMintStyle.documentGlyph(draft.extensionInput)
        let document = selectedTemplate?.document != nil
        contentLabel?.stringValue = FileMintStrings.text(document ? .documentTemplate : .initialContent, language: language)
        pasteButton?.isHidden = document
        contentHint?.stringValue = FileMintStrings.text(document ? .documentTemplateHint : .contentHint, language: language)
        contentHint?.isHidden = document
        formatHintView?.isHidden = document || selectedTemplate?.filenameRule != nil
        formatComboBox?.isEditable = !document
        contentTextView?.isEditable = !document
        contentTextView?.font = document ? .systemFont(ofSize: 13) : .monospacedSystemFont(ofSize: 12.5, weight: .regular)
        contentTextView?.textContainerInset = document ? NSSize(width: 12, height: 12) : NSSize(width: 10, height: 9)
        contentTextView?.setAccessibilityLabel(FileMintStrings.text(document ? .documentTemplate : .initialContent, language: language))
        editContentButton?.isHidden = !previewEnabled || document
        editContentButton?.title = actionText(editingContent ? .resultPreview : .editContent)
        contentTextView?.isEditable = !isCreating && !document && (!previewEnabled || editingContent)
        pasteButton?.isHidden = document || (previewEnabled && !editingContent)
        contentLabel?.stringValue = FileMintStrings.text(document ? .documentTemplate : .initialContent, language: language)
        if previewEnabled && !editingContent && !document { contentLabel?.stringValue = actionText(.resultPreview) }
        if document && previewEnabled, let template = selectedTemplate, let contentContainer, let makeDocumentPreview {
            if previewTemplateID != template.id {
                clearDocumentPreview()
                let (view, close) = makeDocumentPreview(template, documentTemplates, language)
                view.translatesAutoresizingMaskIntoConstraints = false
                contentContainer.addSubview(view)
                NSLayoutConstraint.activate([
                    view.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
                    view.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor),
                    view.topAnchor.constraint(equalTo: contentContainer.topAnchor),
                    view.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor)
                ])
                previewView = view; closePreview = close; previewTemplateID = template.id
            }
            textScrollView?.isHidden = true
        } else { clearDocumentPreview(); textScrollView?.isHidden = false }
        var displayTemplate = selectedTemplate ?? FileTemplate(id: "draft", displayName: "", suggestedFileName: "", group: "", content: "", rank: 0)
        displayTemplate.content = draft.content
        renderError = nil
        let value: String
        if document { value = FileMintStrings.text(.documentTemplateHint, language: language) }
        else if filenameError != nil { value = draft.content }
        else {
            do {
                value = try CreationContentResolver.text(template: displayTemplate, fileName: resolvedFileName() ?? displayTemplate.suggestedFileName,
                    mode: draft.hasEditedContent ? .verbatim : .template, capturedAt: draft.capturedAt)
            } catch {
                renderError = error
                contentHint?.stringValue = error.message(language)
                value = draft.content
            }
        }
        updateCreateAvailability()
        updateActionControls()
        guard let contentTextView, contentTextView.string != value else {
            return
        }

        isUpdatingContentField = true
        contentTextView.string = value
        isUpdatingContentField = false
    }

    private func updateFileNameExtension() {
        if !hasEditedFileName, let template = selectedTemplate {
            if template.filenameRule == nil { fileNameField?.stringValue = template.suggestedFileName }
            appliedExtension = template.fileExtension
            return
        }
        guard let fileNameField,
              let fileExtension = draft.normalizedFileExtension,
              let updatedName = FilenamePolicy.fileName(
                  fileNameField.stringValue,
                  applyingFileExtension: fileExtension,
                  replacingFileExtension: appliedExtension
              ) else {
            return
        }
        fileNameField.stringValue = updatedName
        appliedExtension = fileExtension
    }

    private func localizedTitle(for option: FileFormatOption) -> String {
        guard let template = TemplateCatalog.template(withID: option.templateID, in: templates) else {
            return ".\(option.fileExtension)"
        }
        let name = FileMintStrings.templateDisplayName(for: template, language: language)
        return "\(name) (.\(option.fileExtension))"
    }

    private var selectedTemplate: FileTemplate? {
        templates.first { $0.id == draft.selectedTemplateID }
    }

    private var templateLabelText: String {
        let name = selectedTemplate.map { FileMintStrings.templateDisplayName(for: $0, language: language) }
            ?? FileMintStrings.text(.noTemplate, language: language)
        return String(format: FileMintStrings.text(.selectedTemplate, language: language), name)
    }

    private func invalidExtensionError() -> NSError {
        NSError(
            domain: "io.github.daigua.filemint.custom-file",
            code: 1,
            userInfo: [
                NSLocalizedDescriptionKey: FileMintStrings.text(
                    .invalidFileExtension,
                    language: language
                )
            ]
        )
    }

    private func showError(_ error: Error) {
        guard let panel else {
            return
        }

        let alert = NSAlert()
        alert.messageText = FileMintStrings.text(.createFileErrorTitle, language: language)
        alert.informativeText = (error as? DocumentTemplateError).map { FileMintStrings.text($0.textKey, language: language) }
            ?? (error as? ClipboardImageError).map { _ in FileMintStrings.text(.clipboardJPEGFailed, language: language) }
            ?? (error as? TemplateRenderError)?.message(language)
            ?? (error as? ExternalInvocationError)?.message(language)
            ?? (error as? FileInfoError)?.text.text(language)
            ?? error.localizedDescription
        if externalPresentation != nil, case FileMintError.destinationChanged = error {
            alert.informativeText = ExternalInvocationError.destinationUnavailable.message(language)
        }
        if case FileMintError.outsideFinderScope = error {
            alert.informativeText = TemplateWorkflowText.outsideFinderScope.text(language)
        }
        if language.resolved() == .chinese {
            switch error as? FileMintError {
            case .replacementChanged:
                alert.informativeText = "待替换的文件已变化。请点击「创建」重新检查文件名。"
            case .replacementRecoveryRequired(let url):
                alert.informativeText = "请检查保存位置。已有项目保留在 \(url.path)。"
            default: break
            }
        }
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        alert.beginSheetModal(for: panel)
    }
}

extension CustomFileSavePanelController: NSComboBoxDataSource, NSComboBoxDelegate {
    func numberOfItems(in comboBox: NSComboBox) -> Int {
        suggestions.count
    }

    func comboBox(_ comboBox: NSComboBox, objectValueForItemAt index: Int) -> Any? {
        guard suggestions.indices.contains(index) else {
            return nil
        }
        return localizedTitle(for: suggestions[index])
    }

    func comboBox(_ comboBox: NSComboBox, completedString string: String) -> String? {
        nil
    }

    func comboBoxWillPopUp(_ notification: Notification) {
        guard let comboBox = notification.object as? NSComboBox else { return }
        let query = comboBox.stringValue
        if FileFormatCatalog.option(forFileExtension: query, in: allOptions) != nil
            || FileFormatCatalog.matching(query, in: allOptions).isEmpty {
            updateSuggestions(for: "")
        }
    }

    func comboBoxSelectionDidChange(_ notification: Notification) {
        guard let comboBox = notification.object as? NSComboBox,
              suggestions.indices.contains(comboBox.indexOfSelectedItem) else {
            return
        }

        let option = suggestions[comboBox.indexOfSelectedItem]
        if templates.first(where: { $0.id == option.templateID })?.document != nil,
           draft.hasEditedContent, !draft.content.isEmpty {
            comboBox.stringValue = draft.extensionInput
            showError(NSError(domain: "FileMint", code: 1, userInfo: [NSLocalizedDescriptionKey:
                FileMintStrings.text(.documentDraftEdited, language: language)]))
            return
        }
        draft.selectFormat(option, templates: templates)
        usesRequestFallback = false
        isUpdatingFormatField = true
        comboBox.stringValue = option.fileExtension
        isUpdatingFormatField = false
        updateSuggestions(for: "")
        pendingFollowUp = nil
        updateFileNameExtension()
        updateContentField()
    }

    func controlTextDidBeginEditing(_ notification: Notification) {
        if notification.object is NSComboBox { updateSuggestions(for: "") }
    }

    func controlTextDidChange(_ notification: Notification) {
        if clipboardImage != nil {
            guard !isCreating, let field = notification.object as? NSTextField, field === fileNameField else { return }
            pendingFollowUp = nil
            if let suffix = FilenamePolicy.inferredFileExtension(from: field.stringValue),
               suffix != appliedExtension, let format = ClipboardImage.format(forExtension: suffix) {
                updateImageFormat(format, suffix: suffix)
            }
            return
        }
        if let field = notification.object as? NSTextField, field === projectField,
           let template = selectedTemplate, template.usesProject, !hasEditedFileName {
            projectOverrides[template.id] = field.stringValue
            updateContentField()
            return
        }
        if let field = notification.object as? NSTextField, field === fileNameField {
            pendingFollowUp = nil
            hasEditedFileName = true
            if selectedTemplate?.document != nil { updateContentField(); return }
            if let suffix = FilenamePolicy.inferredFileExtension(from: field.stringValue,
                knownExtensions: allOptions.map(\.fileExtension) + [appliedExtension]) {
                guard draft.updateExtensionInput(suffix, templates: templates) else {
                    updateFileNameExtension()
                    showDocumentDraftMessage()
                    return
                }
                appliedExtension = suffix
                isUpdatingFormatField = true
                formatComboBox?.stringValue = suffix
                isUpdatingFormatField = false
                updateSuggestions(for: "")
            }
            updateContentField()
            return
        }
        guard !isUpdatingFormatField,
              let comboBox = notification.object as? NSComboBox else {
            return
        }

        guard draft.updateExtensionInput(comboBox.stringValue, templates: templates) else {
            comboBox.stringValue = draft.extensionInput
            showDocumentDraftMessage()
            return
        }
        updateSuggestions(for: comboBox.stringValue)
        pendingFollowUp = nil
        updateFileNameExtension()
        updateContentField()
    }

    private func showDocumentDraftMessage() {
        showError(NSError(domain: "FileMint", code: 1, userInfo: [NSLocalizedDescriptionKey:
            FileMintStrings.text(.documentDraftEdited, language: language)]))
    }
}

extension CustomFileSavePanelController: NSTextViewDelegate {
    func textDidChange(_ notification: Notification) {
        guard !isUpdatingContentField,
              let textView = notification.object as? NSTextView else {
            return
        }
        pendingFollowUp = nil
        draft.updateContent(textView.string)
        if renderError != nil { updateContentField() }
    }
}

extension CustomFileSavePanelController: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        guard let closingWindow = notification.object as? NSWindow,
              closingWindow === panel else {
            return
        }

        if NSApp.modalWindow === closingWindow {
            NSApp.stopModal(withCode: .cancel)
        }

        clearDocumentPreview()
        applicationIconTask?.cancel(); applicationIconTask = nil
        presentedApplication = nil; creationApplications = []
        actionRow = nil; actionPopUp = nil; chooseAppButton = nil; editContentButton = nil
        contentContainer = nil; textScrollView = nil; temporaryApplication = nil; pendingFollowUp = nil
        directoryPicker?.cancel(nil)
        directoryPicker = nil
        panel = nil
        contentStack = nil
        fileNameField = nil
        draft = CustomFileDraft(templates: [])
        appliedExtension = "txt"
        destinationSource = .app
        finderVolumes = []
        finderDirectoryIdentity = nil
        usesRequestFallback = false
        hasEditedFileName = false
        projectOverrides.removeAll()
        filenameError = nil
        renderError = nil
        ruleRow = nil
        projectField = nil
        projectLabel = nil
        ruleHint = nil
        restoreRuleButton = nil
        destinationPopUpButton = nil
        formatComboBox = nil
        contentTextView = nil
        locationSelection = nil
        createButton = nil
        cancelButton = nil
        clipboardImage = nil
        imageFormatButton = nil
        imagePreviewView = nil
        selectedTemplateLabel = nil
        formatGlyph = nil
        contentLabel = nil
        pasteButton = nil
        contentHint = nil
        formatHintView = nil
        let external = externalPresentation
        externalPresentation = nil
        requestNotice = nil
        dismissRequestNotice = nil
        rejectedRequestMessage = nil
        external?.directory.releaseWhenIdle()
        external?.didClose()
    }
}

/// Finder extension processes do not have the host app's Edit menu. Route native
/// editing shortcuts through the active text responder there as well.
@MainActor
private final class CreationPanel: NSPanel {
    var onCreate: (() -> Void)?
    var focusOrder: [NSView] = []

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 48, attachedSheet == nil,
           event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
           moveFocus(backward: event.modifierFlags.contains(.shift)) { return }
        super.sendEvent(event)
    }

    private func moveFocus(backward: Bool) -> Bool {
        let candidates = focusOrder.filter { view in
            guard view.window === self, !view.isHiddenOrHasHiddenAncestor else { return false }
            if let control = view as? NSControl, !control.isEnabled { return false }
            if let editor = view as? NSTextView, !editor.isEditable { return false }
            return true
        }
        guard !candidates.isEmpty else { return false }
        let current = candidates.firstIndex { view in
            view === firstResponder || (view as? NSControl)?.currentEditor() === firstResponder
        } ?? (backward ? 0 : candidates.count - 1)
        let direction = backward ? -1 : 1
        for step in 1...candidates.count {
            let index = (current + direction * step + candidates.count) % candidates.count
            if makeFirstResponder(candidates[index]) { return true }
        }
        return false
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if modifiers == .command, event.keyCode == 36 {
            if (firstResponder as? NSTextView)?.hasMarkedText() == true { return false }
            onCreate?()
            return true
        }
        if modifiers.contains(.command), let editor = firstResponder as? NSTextView {
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "v": editor.pasteAsPlainText(nil)
            case "c": editor.copy(nil)
            case "x": editor.cut(nil)
            case "a": editor.selectAll(nil)
            case "z":
                if modifiers.contains(.shift) { editor.undoManager?.redo() }
                else { editor.undoManager?.undo() }
            default: return super.performKeyEquivalent(with: event)
            }
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
private class CreationButton: NSButton {
    override var acceptsFirstResponder: Bool { true }
}

/// Draw behind the native stack so changing an accent never replaces an editor.
@MainActor
private final class CreationCanvas: NSView {
    var glow = FileMintTheme.shared.palette.glowNS {
        didSet { needsDisplay = true }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard !NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast else { return }
        let top = NSPoint(x: bounds.minX + bounds.width * 0.25, y: bounds.maxY)
        NSGradient(starting: glow.withAlphaComponent(0.84), ending: glow.withAlphaComponent(0))?
            .draw(fromCenter: top, radius: 0, toCenter: top, radius: 300, options: [])
    }
}

@MainActor
private final class CreationFooterButton: CreationButton {
    var colors: (fill: NSColor, text: NSColor)? { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        let radius = bounds.height / 2
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: radius, yRadius: radius)
        let fill = colors?.fill ?? FileMintStyle.surfaceNS
        fill.withAlphaComponent(isEnabled ? (isHighlighted ? 0.76 : 1) : 0.45).setFill()
        shape.fill()
        let focused = isEnabled && window?.isKeyWindow == true && window?.firstResponder === self
        if focused || colors == nil {
            let accent = colors?.text ?? FileMintTheme.shared.palette.accentNS
            FileMintStyle.drawFieldOutline(in: bounds, radius: radius, accent: focused ? accent : nil)
        }
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: (colors?.text ?? FileMintStyle.inkNS).withAlphaComponent(isEnabled ? 1 : 0.5)
        ]
        let label = title as NSString
        let size = label.size(withAttributes: attributes)
        label.draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2),
                   withAttributes: attributes)
    }
}

@MainActor
private final class CreationPopUpButton: NSPopUpButton {
    override var acceptsFirstResponder: Bool { true }
}

@MainActor
private final class CreationComboBox: NSComboBox {
    override var acceptsFirstResponder: Bool { true }
}

@MainActor
final class FileMintTextView: NSTextView {
    override func paste(_ sender: Any?) { pasteAsPlainText(sender) }
    override func pasteAsPlainText(_ sender: Any?) {
        guard let text = NSPasteboard.general.string(forType: .string) else { NSSound.beep(); return }
        breakUndoCoalescing()
        insertText(text, replacementRange: selectedRange())
        breakUndoCoalescing()
    }
}
