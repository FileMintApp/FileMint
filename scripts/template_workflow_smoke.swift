import AppKit
import FileMintCore
import SwiftUI

@main @MainActor
final class TemplateWorkflowSmoke: NSObject, NSApplicationDelegate {
    #if !TEMPLATE_RECEIVER
    private var window: NSWindow?
    private var model: PreferencesModel?
    private var fixture: URL?
    #endif
    static func main() {
        let app=NSApplication.shared, delegate=TemplateWorkflowSmoke()
        #if FILEMINT_NATIVE_QA
        NativeQADisplay.install()
        #endif
        app.delegate=delegate; app.setActivationPolicy(.accessory); app.run()
        withExtendedLifetime(delegate) {}
    }
    func application(_ app:NSApplication,open urls:[URL]) {
        #if TEMPLATE_RECEIVER
        guard let url=urls.first else { exit(2) }
        do { try JSONEncoder().encode(urls).write(to:url.deletingLastPathComponent().appendingPathComponent("receipt.json"),options:.atomic); exit(0) }
        catch { exit(2) }
        #endif
    }
    func applicationWillTerminate(_ notification: Notification) {
        #if !TEMPLATE_RECEIVER
        cleanup()
        #endif
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        #if !TEMPLATE_RECEIVER
        Task {
            do {
                try await run()
                if ProcessInfo.processInfo.environment["FILEMINT_TEMPLATE_QA_MODE"] == "finder-hidden-files" {
                    fflush(nil); cleanup(); exit(0)
                }
                if ProcessInfo.processInfo.environment["FILEMINT_TEMPLATE_QA_MODE"] == "quick-search" {
                    print("PASS quick search: production settings, registration, stale results, modal priority and draft preservation")
                    fflush(nil); cleanup(); exit(0)
                }
                if ProcessInfo.processInfo.environment["FILEMINT_TEMPLATE_QA_MODE"] == "quick-search-drawer" {
                    fflush(nil); cleanup(); exit(0)
                }
                if ProcessInfo.processInfo.environment["FILEMINT_TEMPLATE_QA_MODE"] == "quick-search-ui" {
                    print("READY quick search UI: isolated production settings and search")
                    fflush(nil); return
                }
                if ProcessInfo.processInfo.environment["FILEMINT_TEMPLATE_QA_MODE"] == "review-fixes" {
                    print("PASS pre-release fixes: copied compound suffix and native automatic-update deferral")
                    fflush(nil); cleanup(); exit(0)
                }
                if ProcessInfo.processInfo.environment["FILEMINT_TEMPLATE_QA_MODE"] == "opening" {
                    print("PASS creation opening: configured/default applications, quick/panel routes, errors and receipt guards")
                    fflush(nil); cleanup(); exit(0)
                }
                if ProcessInfo.processInfo.environment["FILEMINT_TEMPLATE_QA_MODE"] == "opening-apps" {
                    print("PASS installed app callbacks; inspect the temporary documents in each app for rendering evidence")
                    fflush(nil); exit(0)
                }
                print("PASS template workflow: production model, gates, copy/assets, dispatch, receipt identity and native preview cleanup")
                fflush(nil)
                if ProcessInfo.processInfo.environment["FILEMINT_TEMPLATE_QA_MODE"] == "screenshots" {
                    try await renderSnapshots(); exit(0)
                }
                if ProcessInfo.processInfo.environment["FILEMINT_TEMPLATE_QA_MODE"] == "ui" { showUI() }
                else { cleanup(); exit(0) }
            } catch { print("FAIL template workflow: \(error)"); fflush(nil); cleanup(); exit(1) }
        }
        #endif
    }
    #if !TEMPLATE_RECEIVER
    struct CheckFailure:Error { let message:String }
    private func check(_ condition:Bool,_ message:String) throws { if !condition { throw CheckFailure(message:message) } }
    private func wait(line: Int = #line, _ condition:() -> Bool) async throws {
        for _ in 0..<100 {
            if condition() { return }
            try await Task.sleep(for:.milliseconds(100))
        }
        throw CheckFailure(message:"Timed out waiting for a fixture callback at line \(line)")
    }
    private func run() async throws {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("FileMint-template-qa-"+UUID().uuidString,isDirectory:true)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:false)
        fixture=root
        if ProcessInfo.processInfo.environment["FILEMINT_TEMPLATE_QA_MODE"] == "finder-hidden-files" {
            try await FinderHiddenFilesChecks.run(root: root)
            return
        }
        if let mode = ProcessInfo.processInfo.environment["FILEMINT_TEMPLATE_QA_MODE"],
           ["quick-search", "quick-search-ui", "quick-search-drawer"].contains(mode) {
            try await QuickSearchChecks.run(root: root, interactive: mode == "quick-search-ui", drawerOnly: mode == "quick-search-drawer")
            return
        }
        if ProcessInfo.processInfo.environment["FILEMINT_TEMPLATE_QA_MODE"] == "opening-apps" {
            try await CreationOpeningChecks.runInstalledApplications(root: root)
            return
        }
        if ProcessInfo.processInfo.environment["FILEMINT_TEMPLATE_QA_MODE"] == "opening" {
            try await CreationOpeningChecks.run(root: root)
            return
        }
        let assets=DocumentTemplateStore(directory:root.appendingPathComponent("assets"),bundledDirectory:Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/OfficeTemplates"))
        let store=FileMintPreferencesStore(fileURL:root.appendingPathComponent("preferences.json"))
        var preferences=FileMintPreferences.default
        preferences.monitoredFolderURLs=[root]; preferences.launchAtLogin=false; preferences.showMenuBar=false
        try store.save(preferences)
        let tickets = QuickCreationTicketStore(directory: root.appendingPathComponent("tickets"))
        let model = PreferencesModel(store: store, documentTemplates: assets, quickCreationTickets: tickets)
        self.model = model
        try await wait { !model.isMutatingTemplates && model.templateRecoveryError == nil }
        try await testCopiedCompoundSuffix(model: model, store: store, root: root)
        if ProcessInfo.processInfo.environment["FILEMINT_TEMPLATE_QA_MODE"] == "review-fixes" {
            try await testAutomaticUpdateDeferral(model: model, store: store)
            return
        }
        try await testReviewRegressions(model: model, store: store, assets: assets)
        try await testCreationWorkflows(model: model, store: store, root: root)
        try await testFilenameRules(model: model, store: store, root: root, tickets: tickets)
        try testOversizedDraft(model: model, root: root)
        try await testFinderDraftScope(model: model, root: root)
        try await testUnavailableDraftLocation(model: model, root: root)
        try check(!model.preferences.creationOpeningEnabled && !model.preferences.templatePreviewEnabled,"Feature gates were not off")
        for (opening,preview) in [(false,false),(true,false),(false,true),(true,true)] {
            model.setCreationFeature(opening:opening,preview:preview)
            try check(store.load().creationOpeningEnabled==opening && store.load().templatePreviewEnabled==preview,"Gate persistence")
        }
        let oldGate=model.openingGate.permission, prior=try Data(contentsOf:store.location!)
        try Data("corrupt fixture".utf8).write(to:store.location!)
        model.setCreationFeature(opening:false)
        try check(model.openingGate.permission==oldGate && model.preferences.creationOpeningEnabled,"Failed save changed a committed gate")
        try prior.write(to:store.location!,options:.atomic)
        model.setCreationFeature(opening:true,preview:false)
        let bundled=TemplateCatalog.builtInTemplates.first { $0.document != nil }!
        let source=root.appendingPathComponent("source.docx"); try assets.data(for:bundled.document!).write(to:source)
        await model.importDocumentTemplate(from: source)
        guard let document = model.preferences.templates.last, let reference = document.document,
              reference.builtInResource == nil, !document.id.contains(reference.id.uuidString) else {
            throw CheckFailure(message: "Single-document import must create independent template and asset IDs")
        }
        let packageBytes = try TemplatePackageCodec.encode(templates: [document], defaults: ["docx": document.id], assets: assets)
        try check(packageBytes.range(of: Data(reference.id.uuidString.utf8)) == nil, "Export disclosed a managed asset ID")
        let copy=TemplateCatalog.copyDraft(document,copySuffix:"Copy")
        let action=TemplateCreationAction(.openWithDefaultApp)
        try await model.saveType(name:copy.displayName,suffix:copy.fileExtension,content:"",id:nil,suggestedFileName:copy.suggestedFileName,
            customMenuIcon:copy.customMenuIcon,copy:copy,sourceID:document.id,action:action)
        let sourceIndex=model.preferences.templates.firstIndex { $0.id==document.id }!
        try check(model.preferences.templates[sourceIndex+1].id==copy.id && model.preferences.templates[sourceIndex+1].document==reference,"Document copy lost identity or reference")
        model.setCreationFeature(opening:false)
        try await model.saveType(name:copy.displayName+" edited",suffix:"docx",content:"",id:copy.id,customMenuIcon:copy.customMenuIcon)
        try check(model.preferences.templates.first { $0.id==copy.id }?.afterCreation==action,"Hidden action was cleared")
        model.removeType(document.id); try await wait { !model.isMutatingTemplates }
        try check(try assets.data(for:reference)==Data(contentsOf:source),"Shared document asset was deleted")
        model.removeType(copy.id); try await wait { !model.isMutatingTemplates }
        do { _=try assets.data(for:reference); throw CheckFailure(message:"Unreferenced document remained") } catch is DocumentTemplateError {}
        try check(model.preferences.openWith.applications.isEmpty,"Creation app was exposed to Finder")
        print("PASS production model: gate combinations, failed save, copy and reference cleanup"); fflush(nil)
        try await CreationOpeningChecks.run(root: root)
        print("PASS production executor: native receiver, stale gate, duplicate completion and replacement rejection"); fflush(nil)
        for builtin in TemplateCatalog.builtInTemplates where builtin.document != nil {
            let reference = builtin.document!
            let surface=TemplatePreviewSurface(), previewWindow=NSWindow(contentRect:NSRect(x:0,y:0,width:560,height:360),styleMask:[.titled],backing:.buffered,defer:false)
            previewWindow.isReleasedWhenClosed=false
            previewWindow.contentView=surface; previewWindow.makeKeyAndOrderFront(nil)
            let original=try assets.data(for:reference)
            surface.show(builtin,assets:assets,language:.english,capturedAt:CreationContentResolver.exampleDate)
            try await wait { surface.state=="available" || surface.state=="unavailable" || surface.state=="invalid" }
            try check(surface.state != "invalid","Valid bundled preview was invalid")
            print("Native preview \(reference.kind.rawValue): \(surface.state)"); fflush(nil)
            let snapshot=surface.ownedSnapshotURL
            surface.close(); previewWindow.close()
            if let snapshot { try check(!FileManager.default.fileExists(atPath:snapshot.path),"Preview snapshot leaked") }
            try check(try assets.data(for:reference)==original,"Preview modified the original")
            surface.show(builtin,assets:assets,language:.english,capturedAt:.now)
            surface.close(); try await Task.sleep(for:.milliseconds(250))
            try check(surface.state=="idle" && surface.ownedSnapshotURL==nil,"Stale preview returned after close")
        }
        let missing=TemplatePreviewSurface()
        var damaged=bundled; damaged.document = .init(id:UUID(),kind:.docx,byteCount:1,sha256:String(repeating:"0",count:64))
        missing.show(damaged,assets:assets,language:.chinese,capturedAt:.now)
        try await wait { missing.state=="invalid" }
        missing.close()
        try await testApplicationIcons(model: model, root: root, assets: assets)
        model.setCreationFeature(opening:false,preview:false)
    }
    private func testCreationWorkflows(model: PreferencesModel, store: FileMintPreferencesStore, root: URL) async throws {
        let original = model.committedPreferences
        model.preferences.language = .english
        model.preferences.revealAfterCreation = false
        model.preferences.firstFileGuideCollapsed = true
        try check(model.save() && store.load().firstFileGuideCollapsed, "Guide did not stay collapsed")
        model.preferenceBinding(\.firstFileGuideCollapsed).wrappedValue = false
        try check(!store.load().firstFileGuideCollapsed, "Guide did not resume")
        let folder = root.appendingPathComponent("Projects", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        try model.rememberedFileAccess.rememberWriteDirectory(folder)
        let status = try await model.checkGuideFolder()
        try check(status?.status.hasWritableGrant == true && status?.inScope == true,
                  "Saved folder did not pass an actual access check")
        let another = root.appendingPathComponent("Another", isDirectory: true)
        try FileManager.default.createDirectory(at: another, withIntermediateDirectories: false)
        try model.rememberedFileAccess.rememberWriteDirectory(another)
        let ambiguous = try await model.checkGuideFolder()
        try check(ambiguous == nil, "The guide picked an arbitrary folder from multiple grants")
        try check(model.forgetDirectoryWriteAccess(path: another.resolvingSymlinksInPath().path, legacy: false),
                  "Extra guide grant cleanup")
        let path = folder.resolvingSymlinksInPath().path
        try check(model.forgetDirectoryWriteAccess(path: path, legacy: false), "Guide grant cleanup")
        let cleared = try await model.checkGuideFolder()
        try check(cleared == nil && model.firstFileName == nil, "Grant removal or authorization counted as creation")
        let removed = FolderAccess.creationStatus(for: folder, restored: false, preferences: model.committedPreferences,
            remembered: model.rememberedFileAccess)
        try check(removed.saved == .none && !removed.hasWritableGrant, "A removed grant was treated as stale or restored")
        let grantStore = root.appendingPathComponent("file-write-access.json")
        let originalGrants = try Data(contentsOf: grantStore)
        try Data("damaged".utf8).write(to: grantStore)
        let retained = try await model.checkGuideFolder(selected: folder)
        try check(retained?.url == folder && retained?.status.saved == .unreadable &&
                  retained?.status.hasWritableGrant == false, "Grant failure redirected the selected guide folder")
        try originalGrants.write(to: grantStore, options: .atomic)
        var damaged = model.preferences
        damaged.monitoredFolderBookmarks[path] = Data("bad bookmark".utf8)
        let stale = FolderAccess.creationStatus(for: folder.resolvingSymlinksInPath(), restored: false,
            preferences: damaged, remembered: model.rememberedFileAccess)
        try check(stale.saved == .needsRenewal && !stale.hasWritableGrant, "Stale grant appeared writable")

        try await model.saveType(name: "Case notes", suffix: "md", content: "# {{fileName}}",
            id: "notes", customMenuIcon: nil, group: "  Client  ")
        model.toggleTemplatePin("notes")
        model.toggleTemplatePin("markdown")
        model.moveTemplate("markdown", to: "notes")
        try check(store.load().pinnedTemplateIDs == ["markdown", "notes"] &&
                  store.load().libraryTemplates(query: "md", group: "Client").map(\.id) == ["notes"],
                  "Pin order, group or suffix filter was not saved")
        let structure = ProjectFolderTemplate(name: "Notes", entries: [
            .init(path: "Notes/First.md", templateID: "notes"), .init(path: "Assets")
        ])
        try model.updateProjectTemplate(structure)
        let session = ProjectFolderSession()
        session.select(folder)
        session.prepare(structure, root: "Example", model: model)
        try await wait { !session.busy }
        try check(session.preview?.items.map(\.path) == ["Notes", "Notes/First.md", "Assets"] &&
                  (try FileManager.default.contentsOfDirectory(atPath: folder.path)).isEmpty,
                  "Project preview changed the destination or lost entries")
        session.create(model: model)
        session.create(model: model)
        try await wait { !session.busy }
        try check(session.created?.lastPathComponent == "Example" && model.pendingCreationCount == 0,
                  "Project session did not finish")
        try check(try Data(contentsOf: folder.appendingPathComponent("Example/Notes/First.md")) == Data("# First.md".utf8),
                  "Project starter file differs from preview")
        let variable = ProjectFolderTemplate(name: "Client", entries: [
            .init(path: "{{year}}/{{project}}-{{date}}.md", templateID: "notes")
        ], rootPattern: "{{client}}-{{project}}")
        try model.updateProjectTemplate(variable)
        session.prepare(variable, root: "Plan", model: model)
        try await wait { !session.busy }
        try check(session.preview == nil && session.error != nil, "Missing client produced a plan")
        session.prepare(variable, root: "Plan", client: "Studio", date: CreationContentResolver.exampleDate, model: model)
        try await wait { !session.busy }
        try check(session.preview?.rootName == "Studio-Plan" && session.preview?.items.last?.textExcerpt == "# Plan-2026-01-01.md",
                  "Project parameter preview lost a date or name")
        session.create(model: model)
        try await wait { !session.busy }
        try check(try Data(contentsOf: folder.appendingPathComponent("Studio-Plan/2026/Plan-2026-01-01.md")) ==
                  Data("# Plan-2026-01-01.md".utf8), "Project parameter output diverged from preview")
        try model.updateProjectTemplate(variable, deleting: true)
        session.close()
        try model.updateProjectTemplate(structure, deleting: true)
        model.removeType("notes")
        try await wait { model.templateMutationAllowed }
        try check(store.load().pinnedTemplateIDs == ["markdown"] && store.load().projectTemplates.isEmpty,
                  "Template removal left a broken entry")
        try check(model.firstFileName == nil && store.load().monitoredFolderURLs == original.monitoredFolderURLs,
                  "Project activity changed the guide receipt or Finder scope")

        let controller = CustomFileSavePanelController.shared
        let missing = folder.appendingPathComponent("missing", isDirectory: true)
        let body = "  Keep\n{{year}}  "
        controller.present(in: missing, preferences: model.committedPreferences, initialText: body)
        guard let panel = controller.panel, let create = panel.defaultButtonCell else {
            throw CheckFailure(message: "Missing draft controls")
        }
        create.performClick(nil)
        try await wait { panel.attachedSheet != nil }
        func fields(_ view: NSView) -> [NSView] { [view] + view.subviews.flatMap(fields) }
        guard let alert = panel.attachedSheet, let view = alert.contentView, !(alert is NSOpenPanel),
              fields(view).compactMap({ $0 as? NSTextField }).contains(where: { $0.stringValue.contains("save folder is unavailable") }),
              fields(view).compactMap({ $0 as? NSButton }).count >= 2 else {
            throw CheckFailure(message: "Unavailable destination lacks recovery actions")
        }
        panel.endSheet(alert, returnCode: .alertFirstButtonReturn)
        try await wait { panel.attachedSheet == nil }
        try check(model.firstFileName == nil && fields(panel.contentView!).compactMap { $0 as? NSTextView }.contains { $0.string == body },
                  "Failed creation lost the draft or signalled success")
        panel.close()
        try check(!controller.hasActiveDraft && model.firstFileName == nil, "Cancel signalled success")
        model.preferences = original
        try check(model.save(), "Restore creation workflow fixture")
        print("PASS project session, library persistence, guide grants, cancelled and failed draft recovery")
    }

    private func testFilenameRules(model: PreferencesModel, store: FileMintPreferencesStore,
                                   root: URL, tickets: QuickCreationTicketStore) async throws {
        let original = model.preferences
        let folder = root.appendingPathComponent("rules", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        model.preferences.revealAfterCreation = false
        let id = "custom-rule"
        let pattern = "{{project}}-{{date}}.md"
        let body = "# {{fileName}}"
        try await model.saveType(name: "Report", suffix: "md", content: body, id: id,
                                 suggestedFileName: pattern, filenameRule: .init(), customMenuIcon: nil)
        let saved = store.load()
        let controller = CustomFileSavePanelController.shared
        let issued = Date()
        let utc = ISO8601DateFormatter().string(from: issued).prefix(10)
        model.handle(url: try tickets.enqueue(directory: folder, templateID: id, now: issued))
        try await wait { controller.hasActiveDraft && model.pendingCreationCount == 0 }
        func views(_ view: NSView) -> [NSView] { [view] + view.subviews.flatMap(views) }
        guard let panel = controller.panel, let content = panel.contentView,
              let project = views(content).first(where: { $0.accessibilityIdentifier() == "creation.project" }) as? NSTextField,
              let name = views(content).first(where: { $0.accessibilityIdentifier() == "creation.filename" }) as? NSTextField,
              let create = panel.defaultButtonCell else { throw CheckFailure(message: "Rule controls missing") }
        try check(project.currentEditor() != nil && name.stringValue.isEmpty && !create.isEnabled,
                  "Incomplete Finder rule did not request a project")
        try check(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty, "Incomplete rule wrote a file")
        func change(_ field: NSTextField, _ value: String) {
            panel.makeFirstResponder(field)
            field.stringValue = value
            controller.controlTextDidChange(.init(name: NSControl.textDidChangeNotification, object: field))
        }
        change(project, "../escape")
        try check(!create.isEnabled, "Unsafe project enabled creation")
        change(project, "海岸 {{year}}")
        let expected = "海岸 {{year}}-\(utc).md"
        try check(create.isEnabled && name.stringValue == expected, "Project did not update the filename")
        change(name, "  ")
        try check(!create.isEnabled, "Blank override bypassed required input")
        change(name, "{{date}}.md")
        try check(name.stringValue == "{{date}}.md" && create.isEnabled, "Manual filename was expanded")
        guard let restore = views(content).first(where: { $0.accessibilityIdentifier() == "creation.restoreFilenameRule" }) as? NSButton
        else { throw CheckFailure(message: "Missing restore rule button") }
        restore.performClick(nil)
        try check(name.stringValue == expected && views(content).compactMap { $0 as? NSTextView }.contains { $0.string == "# " + expected },
                  "Restoring the rule did not restore the project and rendered body")
        create.performClick(nil)
        try await wait { !controller.hasActiveDraft && model.pendingCreationCount == 0 }
        try check(!controller.hasDraftContent, "A completed draft retained its body")
        try check(model.firstFileName == expected, "The guide did not receive the actual published name")
        try check(try Data(contentsOf: folder.appendingPathComponent(expected)) == Data(("# " + expected).utf8),
                  "Confirmed draft output did not match its preview")
        try check(store.load() == saved, "A one-time project change persisted")
        try await model.saveType(name: "Report", suffix: "md", content: body, id: id,
                                 suggestedFileName: pattern, filenameRule: .init(defaultProject: "Plan"), customMenuIcon: nil)
        model.handle(url: try tickets.enqueue(directory: folder, templateID: id, now: issued))
        try await wait { model.pendingCreationCount == 0 }
        let quickName = "Plan-\(utc).md"
        try check(!controller.hasActiveDraft && (try Data(contentsOf: folder.appendingPathComponent(quickName))) == Data(("# " + quickName).utf8),
                  "Complete rule did not create immediately from the ticket")
        model.preferences = original
        try check(model.save(), "Could not restore isolated template settings")
        print("PASS filename rules: quick ticket, missing and unsafe project, literal override, restore and confirmed bytes")
    }

    private func testOversizedDraft(model: PreferencesModel, root: URL) throws {
        var preferences = model.committedPreferences
        var template = TemplateCatalog.builtInTemplates[0]
        template.suggestedFileName = String(repeating: "a", count: 251) + ".txt"
        template.content = String(repeating: "{{fileName}}", count: 140_000)
        preferences.templates = [template]
        let surface = TemplatePreviewSurface()
        surface.show(template, assets: model.documentTemplates, language: .english, capturedAt: .now)
        try check(surface.state == "invalid", "Oversized preview was reported as complete")
        surface.close()
        let controller = CustomFileSavePanelController.shared
        controller.present(in: root, preferences: preferences, templateID: template.id)
        guard let panel = controller.panel, let content = panel.contentView, let create = panel.defaultButtonCell else {
            throw CheckFailure(message: "Missing creation panel for oversize template")
        }
        defer { panel.close() }
        func views(_ view: NSView) -> [NSView] { [view] + view.subviews.flatMap(views) }
        let hint = TemplateRenderError.tooLarge.message(preferences.language)
        let labels = views(content).compactMap { $0 as? NSTextField }
        try check(!create.isEnabled && labels.contains { $0.stringValue == hint && !$0.isHiddenOrHasHiddenAncestor },
                  "Oversized draft needs a visible explanation and disabled Create")
        guard let name = labels.first(where: { $0.accessibilityIdentifier() == "creation.filename" }) else {
            throw CheckFailure(message: "Missing filename field")
        }
        name.stringValue = "ok.txt"
        controller.controlTextDidChange(.init(name: NSControl.textDidChangeNotification, object: name))
        try check(create.isEnabled, "Shortening the name did not restore a usable draft")
    }

    private func testFinderDraftScope(model: PreferencesModel, root: URL) async throws {
        let original = model.committedPreferences
        let folder = root.appendingPathComponent("finder-draft", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        guard let route = CreationRoute.url(for: folder) else { throw CheckFailure(message: "Missing fixture route") }
        model.handle(url: route)
        guard let panel = CustomFileSavePanelController.shared.panel, panel.isVisible,
              let create = panel.defaultButtonCell else { throw CheckFailure(message: "Finder draft did not open") }
        defer { panel.close() }
        model.preferences.monitoredFolderURLs = []
        try check(model.save(), "Could not remove Finder fixture scope")
        create.performClick(nil)
        try await wait { panel.attachedSheet != nil }
        guard let error = panel.attachedSheet else { throw CheckFailure(message: "Missing scope error") }
        try check(!(error is NSOpenPanel), "Removed Finder scope requested a persistent grant")
        try check(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty, "Finder draft wrote outside current scope")
        panel.endSheet(error)
        error.orderOut(nil)
        model.preferences = original
        try check(model.save(), "Could not restore Finder fixture scope")
    }

    private func testUnavailableDraftLocation(model: PreferencesModel, root: URL) async throws {
        let unavailable = root.appendingPathComponent("absent", isDirectory: true)
        let access = ExternalDraftDirectoryAccess(url: unavailable)
        access.prepare(using: { try ExternalDraftDirectoryAccess.resolveDirectory(unavailable) }, didChange: {})
        try await wait { !access.isChecking }
        try check(access.error == .destinationUnavailable, "Missing fixture directory was classified as a permission denial")
        let seed = try ExternalDraftRequest(content: .verbatim("External draft"), destination: .directory(unavailable.path))
            .resolve(preferences: model.committedPreferences, capturedAt: .now)
        let controller = CustomFileSavePanelController.shared
        let id = UUID()
        controller.present(in: unavailable, preferences: model.committedPreferences, external: .init(
            sessionID: id, seed: seed, source: .externalLink, directory: access, validateTemplate: { _ in true }, didClose: {}))
        defer { controller.closeExternalSession(id) }
        guard let panel = controller.externalWindow, let create = panel.defaultButtonCell else {
            throw CheckFailure(message: "Missing external draft panel")
        }
        create.performClick(nil)
        try await wait { panel.attachedSheet != nil }
        guard let picker = panel.attachedSheet as? NSOpenPanel else { throw CheckFailure(message: "Missing recovery picker") }
        try check(picker.identifier?.rawValue == "io.github.daigua.filemint.custom-file-location",
                  "An unavailable target requested persistent write authorization")
        picker.cancel(nil)
        try await wait { panel.attachedSheet == nil }
        try check(controller.hasDraftContent, "A cancelled picker discarded the external draft")
        controller.closeExternalSession(id)
        try check(!controller.hasDraftContent, "A cancelled external session retained its body")
    }

    private func testCopiedCompoundSuffix(model: PreferencesModel, store: FileMintPreferencesStore, root: URL) async throws {
        let original = model.preferences
        let source = FileTemplate(id: "custom-compound", displayName: "Definition", suggestedFileName: "Untitled.d.ts",
            group: "Custom", content: "keep {{fileName}}", rank: 1000, fileExtension: "d.ts")
        model.preferences.templates.append(source)
        try check(model.save(), "Could not prepare compound-suffix template")
        let copy = TemplateCatalog.copyDraft(source, copySuffix: "Copy")
        try await model.saveType(name: copy.displayName, suffix: "md", content: copy.content, id: nil,
            suggestedFileName: copy.suggestedFileName, customMenuIcon: nil, copy: copy, sourceID: source.id)
        let saved = store.load()
        guard let copied = saved.templates.first(where: { $0.id == copy.id }) else {
            throw CheckFailure(message: "Copied template was not persisted")
        }
        try check(copied.suggestedFileName == "Untitled.md" && copied.fileExtension == "md",
                  "Copy retained part of its old compound suffix")
        try check(saved.templates.first { $0.id == source.id }?.suggestedFileName == "Untitled.d.ts",
                  "Copy changed the source template")
        let result = try await Task.detached {
            try FileCreationService().createFile(.init(destinationDirectory: root, template: copied))
        }.value
        try check(result.createdURL.lastPathComponent == "Untitled.md" &&
                  (try String(contentsOf: result.createdURL, encoding: .utf8)) == "keep Untitled.md",
                  "Copied template created the wrong name or content")
        model.preferences = original
        try check(model.save(), "Could not restore isolated copy preferences")
        print("PASS copied compound suffix: production saveType, persisted reload and actual output bytes"); fflush(nil)
    }
    @MainActor private final class UpdateCheckProbe {
        var requests = 0
        var cancellations = 0
        var holdRequest = false
        var modalPreservedSettings = false
        func check() async throws -> AppUpdate? {
            requests += 1
            if holdRequest {
                do { try await Task.sleep(for: .seconds(10)) }
                catch { cancellations += 1; throw error }
            }
            return nil
        }
    }
    private func testAutomaticUpdateDeferral(model: PreferencesModel, store: FileMintPreferencesStore) async throws {
        model.preferences.automaticallyChecksForUpdates = false
        model.preferences.lastUpdateCheckAttempt = nil
        try check(model.save(), "Could not prepare updater fixture preferences")
        let probe = UpdateCheckProbe()
        // Only the metadata transport and startup delay are injected. Timers,
        // native modal detection, preference writes and cancellation are production.
        let updater = UpdateModel(preferencesModel: model, automaticCheckStartupDelay: 0.15) { _ in
            try await probe.check()
        }
        let parent = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 380, height: 180),
            styleMask: [.titled, .closable], backing: .buffered, defer: false)
        let sheet = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 300, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false)
        parent.title = "FileMint · isolated updater check"
        parent.isReleasedWhenClosed = false; sheet.isReleasedWhenClosed = false
        defer {
            model.setAutomaticallyChecksForUpdates(false)
            if parent.attachedSheet != nil { parent.endSheet(sheet) }
            sheet.orderOut(nil); parent.close()
        }
        parent.makeKeyAndOrderFront(nil)
        parent.beginSheet(sheet, completionHandler: { _ in })
        updater.startAutomaticChecks()
        model.setAutomaticallyChecksForUpdates(true)
        let before = try Data(contentsOf: store.location!)
        let reviewRevision = try TemplateImportPlanner.revision(store.load())
        try await Task.sleep(for: .milliseconds(400))
        try check(probe.requests == 0 && (try Data(contentsOf: store.location!)) == before,
                  "An automatic check started or wrote preferences under an existing sheet")
        try check(try TemplateImportPlanner.revision(store.load()) == reviewRevision,
                  "An automatic check invalidated the import review")
        parent.endSheet(sheet); sheet.orderOut(nil)
        try await wait { probe.requests == 1 && updater.state == .upToDate }
        try check(store.load().lastUpdateCheckAttempt != nil, "Resumed check did not persist its attempt")
        try await Task.sleep(for: .milliseconds(350))
        try check(probe.requests == 1, "Modal dismissal scheduled duplicate checks")

        // Also block a timer that was already armed before the sheet appeared.
        model.setAutomaticallyChecksForUpdates(false)
        model.preferences.lastUpdateCheckAttempt = nil
        try check(model.save(), "Could not reset the isolated cooldown")
        model.setAutomaticallyChecksForUpdates(true)
        try await Task.sleep(for: .milliseconds(40))
        parent.beginSheet(sheet, completionHandler: { _ in })
        let armedBefore = try Data(contentsOf: store.location!)
        try await Task.sleep(for: .milliseconds(350))
        try check(probe.requests == 1 && (try Data(contentsOf: store.location!)) == armedBefore,
                  "An armed timer ignored a newly opened sheet")
        model.setAutomaticallyChecksForUpdates(false)
        parent.endSheet(sheet); sheet.orderOut(nil)
        try await Task.sleep(for: .milliseconds(350))
        try check(probe.requests == 1 && store.load().lastUpdateCheckAttempt == nil,
                  "Disabling automatic checks revived deferred work")

        // App-modal dialogs can order out without NSWindow.willCloseNotification.
        model.setAutomaticallyChecksForUpdates(true)
        try await Task.sleep(for: .milliseconds(40))
        let modal = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 300, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false)
        modal.isReleasedWhenClosed = false
        let preferencesURL = store.location!, modalBefore = try Data(contentsOf: preferencesURL)
        let dismissal = Timer(timeInterval: 0.35, repeats: false) { _ in
            MainActor.assumeIsolated {
                probe.modalPreservedSettings = probe.requests == 1 && (try? Data(contentsOf: preferencesURL)) == modalBefore
                NSApp.stopModal(); modal.orderOut(nil)
            }
        }
        RunLoop.main.add(dismissal, forMode: .common)
        NSApp.runModal(for: modal)
        dismissal.invalidate()
        try check(probe.modalPreservedSettings, "An automatic check wrote under an app-modal dialog")
        try await wait { probe.requests == 2 && updater.state == .upToDate }
        modal.close()
        model.setAutomaticallyChecksForUpdates(false)

        // Explicit checks remain available with automatic discovery switched off.
        updater.checkForUpdates()
        try await wait { probe.requests == 3 && updater.state == .upToDate }
        model.preferences.lastUpdateCheckAttempt = nil
        try check(model.save(), "Could not reset the isolated cancellation fixture")
        probe.holdRequest = true
        model.setAutomaticallyChecksForUpdates(true)
        try await wait { probe.requests == 4 && updater.isBusy }
        model.setAutomaticallyChecksForUpdates(false)
        try await wait { probe.cancellations == 1 && !updater.isBusy }
        try check(store.load().lastUpdateCheckAttempt != nil, "Cancellation erased the weekly cooldown")
        print("PASS automatic-update scheduler: existing/new sheets, app-modal order-out, unchanged review, one-shot resume, disable, manual and cancellation"); fflush(nil)
    }
    private func testApplicationIcons(model: PreferencesModel, root: URL, assets: DocumentTemplateStore) async throws {
        let captured = try await Task.detached {
            try OpenWithApplicationAccess.capture(URL(fileURLWithPath: "/System/Applications/TextEdit.app"))
        }.value
        let application = CreationApplication(id: captured.id,
            hint: .init(bundleIdentifier: captured.bundleIdentifier, displayName: captured.name),
            url: captured.url, bookmark: captured.bookmark)
        guard let expected = await CreationApplicationPresentation.icon(for: application) else {
            throw CheckFailure(message: "Selected TextEdit icon unavailable")
        }
        var invalid = application
        invalid.hint.bundleIdentifier = "invalid.editor"
        try check(await CreationApplicationPresentation.icon(for: invalid) == nil,
                  "An invalid local identity supplied an application icon")
        let original = model.preferences
        var preferences = original
        preferences.creationOpeningEnabled = true
        preferences.creationApplications = [application]
        preferences.templates[0].afterCreation = .init(.openWithApplication,
            application: application.hint, localApplicationID: application.id)
        model.preferences = preferences
        try check(model.save(), "Could not prepare selected-app icon fixture")
        let controller = CustomFileSavePanelController.shared
        controller.present(in: root, preferences: preferences, templateID: preferences.templates[0].id,
                           documentTemplates: assets)
        let panel = controller.panel
        defer { panel?.close(); model.preferences = original; _ = model.save() }
        func button(in view: NSView?) -> NSButton? {
            guard let view else { return nil }
            if let button = view as? NSButton, button.accessibilityIdentifier() == "creation.chooseApplication" { return button }
            return view.subviews.lazy.compactMap { button(in: $0) }.first
        }
        guard let selected = button(in: panel?.contentView) else { throw CheckFailure(message: "Missing selected-app button") }
        try await wait { selected.image?.tiffRepresentation == expected.tiffRepresentation }
        try check(selected.title == application.hint.displayName && !selected.isHiddenOrHasHiddenAncestor,
                  "Saved application did not show its name and native icon")
        model.setCreationFeature(opening: false)
        try check(selected.isHiddenOrHasHiddenAncestor && selected.image == nil, "Disabled opening retained application presentation")
        model.setCreationFeature(opening: true)
        try await wait { selected.image?.tiffRepresentation == expected.tiffRepresentation }
        print("PASS application presentation: native icon/name, invalid-identity fallback, gate hide and restoration"); fflush(nil)
    }
    private func testReviewRegressions(model: PreferencesModel, store: FileMintPreferencesStore, assets: DocumentTemplateStore) async throws {
        let original = model.preferences, before = try Data(contentsOf: store.location!)
        let gate = model.openingGate.permission
        model.isMutatingTemplates = true
        model.setCreationFeature(opening: true)
        let recorded = model.recordUpdateCheckAttempt(Date(timeIntervalSince1970: 1234))
        model.isMutatingTemplates = false
        try check(!recorded && model.preferences == original && model.openingGate.permission == gate,
                  "An ordinary save bypassed the import guard")
        try check(try Data(contentsOf: store.location!) == before, "Busy save changed persisted preferences")
        do {
            try await model.saveType(name: "Invalid app", suffix: "txt", content: "", id: nil,
                customMenuIcon: nil, action: .init(.openWithApplication))
            throw CheckFailure(message: "Missing selected-app identity was saved")
        } catch is TemplateCreationActionError {}
        try check(try Data(contentsOf: store.location!) == before, "Invalid action changed saved templates")

        // A real settings-limit failure must invalidate the old reviewed plan.
        let body = String(repeating: "x", count: 7 * 1024 * 1024)
        let large = (0..<4).map { index in
            FileTemplate(id: "custom-review-\(index)", displayName: "Review \(index)", suggestedFileName: "Review.txt",
                         group: "Custom", content: body, rank: 1000 + index)
        }
        model.preferences.templates += large
        try check(model.save(), "Could not prepare bounded review fixture")
        let small = FileTemplate(id: "custom-reviewed-small", displayName: "Small", suggestedFileName: "Small.txt",
                                 group: "Custom", content: "accepted", rank: 2000)
        let package = try TemplatePackageCodec.decode(TemplatePackageCodec.encode(
            templates: [large[0], small], defaults: [:], assets: assets))
        var incomingLarge = large[0]
        incomingLarge.id = "custom-incoming-large"
        incomingLarge.displayName = "Incoming large"
        let incomingURL = store.location!.deletingLastPathComponent().appendingPathComponent("partial.filemint-templates")
        try TemplatePackageCodec.encode(templates: [incomingLarge, small], defaults: [:], assets: assets).write(to: incomingURL)
        await model.importTemplatePackage(from: incomingURL)
        guard let partial = model.packageReview else { throw CheckFailure(message: "Over-budget package did not open review") }
        try check(!partial.canConfirm && partial.plan.rows.allSatisfy { $0.choice == .skip }, "Over-budget initial review selected rows")
        partial.choices[small.id] = .add
        model.rebuildTemplateReview(partial)
        try await wait { !partial.isPlanning }
        try check(partial.canConfirm && partial.plan.acceptedCount == 1, "Could not select a subset in initial review")
        model.packageReview = nil
        let initial = try TemplateImportPlanner.plan(package, into: model.committedPreferences)
        let review = TemplatePackageReview(package: package, plan: initial)
        model.packageReview = review
        let reviewBefore = try Data(contentsOf: store.location!)
        review.choices[large[0].id] = .copy
        model.rebuildTemplateReview(review)
        try check(!review.canConfirm, "Old plan remained confirmable during replan")
        try await wait { !review.isPlanning }
        try check(!review.canConfirm && review.message != nil, "Failed replan left an executable old plan")
        await model.confirmTemplateImport(review)
        try check(try Data(contentsOf: store.location!) == reviewBefore, "Failed review committed the old plan")
        review.choices[large[0].id] = .skip
        model.rebuildTemplateReview(review)
        try await wait { !review.isPlanning }
        try check(review.canConfirm && review.plan.acceptedCount == 1, "Corrected review could not be submitted")
        await model.confirmTemplateImport(review)
        try check(model.packageReview == nil && store.load().templates.contains { $0.id == small.id }, "Corrected review was not committed")
        model.preferences = original
        try check(model.save(), "Could not restore isolated fixture preferences")
        print("PASS review regressions: busy-save rollback, invalid app rejection, failed-review blocking and corrected import")
        fflush(nil)
    }
    private func showUI() {
        guard let model,let fixture else { return }
        let window=NSWindow(contentRect:NSRect(x:0,y:0,width:760,height:650),styleMask:[.titled,.closable,.resizable],backing:.buffered,defer:false)
        window.title="FileMint · Template QA (isolated)"; window.isReleasedWhenClosed=false
        window.contentView=NSHostingView(rootView:TemplateQARoot(directory:fixture).environmentObject(model))
        window.center(); window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps:true); self.window=window
    }
    private func cleanup() {
        QuickSearchChecks.cleanup()
        if !["screenshots", "opening-apps"].contains(ProcessInfo.processInfo.environment["FILEMINT_TEMPLATE_QA_MODE"] ?? ""), let fixture { try? FileManager.default.removeItem(at:fixture) }
    }
    private func renderSnapshots() async throws {
        guard let model, let fixture else { return }
        let output=fixture.appendingPathComponent("snapshots",isDirectory:true)
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:false)
        func save(_ window:NSWindow,_ name:String) throws {
            guard let view=window.contentView else { throw CheckFailure(message:"No view to render") }
            view.layoutSubtreeIfNeeded(); window.display()
            guard let bitmap=view.bitmapImageRepForCachingDisplay(in:view.bounds) else { throw CheckFailure(message:"No native bitmap") }
            view.cacheDisplay(in:view.bounds,to:bitmap)
            let opaque=NSImage(size:view.bounds.size)
            opaque.lockFocus()
            window.backgroundColor.setFill(); NSBezierPath(rect:NSRect(origin:.zero,size:view.bounds.size)).fill()
            bitmap.draw(in:NSRect(origin:.zero,size:view.bounds.size))
            opaque.unlockFocus()
            guard let tiff=opaque.tiffRepresentation, let composite=NSBitmapImageRep(data:tiff),
                  let png=composite.representation(using:.png,properties:[:]) else { throw CheckFailure(message:"No PNG") }
            try png.write(to:output.appendingPathComponent(name+".png"))
        }
        let window=NSWindow(contentRect:NSRect(x:0,y:0,width:710,height:660),styleMask:[.titled],backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false
        for language in [AppLanguage.english,.chinese] {
            model.preferences.language=language; _=model.save()
            for (opening,preview) in [(false,false),(true,false),(false,true),(true,true)] {
                model.setCreationFeature(opening:opening,preview:preview)
                model.setAppearance(preview ? .dark : .light)
                let name="\(language.rawValue)-\(opening)-\(preview)"
                window.contentView=NSHostingView(rootView:TemplateQARoot(directory:fixture,types:true).environmentObject(model))
                window.makeKeyAndOrderFront(nil)
                try await Task.sleep(for:.milliseconds(450))
                try save(window,"templates-"+name)
                window.contentView=NSHostingView(rootView:TemplateQARoot(directory:fixture).environmentObject(model))
                try await Task.sleep(for:.milliseconds(200))
                try save(window,"settings-"+name)
                CustomFileSavePanelController.shared.present(in:fixture,preferences:model.preferences,documentTemplates:model.documentTemplates)
                try await Task.sleep(for:.milliseconds(200))
                if let panel=NSApp.windows.first(where: { $0.identifier?.rawValue=="io.github.daigua.filemint.custom-file" }) {
                    try save(panel,"creation-"+name); panel.close()
                } else { throw CheckFailure(message:"No creation panel") }
            }
        }
        window.close()
        print("SNAPSHOTS "+output.path); fflush(nil)
    }
    #endif
}

#if !TEMPLATE_RECEIVER
private struct TemplateQARoot:View {
    @EnvironmentObject var model:PreferencesModel
    let directory:URL
    @State var types=false
    var body:some View {
        VStack {
            HStack {
                Button("Creation Behavior") { types=false }
                Button("Templates & Types") { types=true }
                Button("New File") { CustomFileSavePanelController.shared.present(in:directory,preferences:model.preferences,documentTemplates:model.documentTemplates) }
                Spacer()
                Button("Finish QA") { NSApp.terminate(nil) }
            }
            if types { TypesPane(selectionID: "word-document") } else { CreationSettingsPane() }
        }.padding(24).background(FileMintStyle.background).fileMintTheme()
    }
}
#endif
