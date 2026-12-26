import AppKit
import Darwin
import FileMintCore
import SwiftUI

private struct RenameSmokeFailure: Error { let message: String }

private final class RenameSmokeCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    func next() -> Int { lock.lock(); defer { lock.unlock() }; count += 1; return count }
}

private final class RenameSmokePreviewGate: @unchecked Sendable {
    private let counter = RenameSmokeCounter()
    private let gate = DispatchSemaphore(value: 0)
    func waitOnce() throws {
        if counter.next() == 1, gate.wait(timeout: .now() + 15) != .success {
            throw RenameSmokeFailure(message: "Preview gate timed out")
        }
    }
    func release() { gate.signal() }
}

@main
@MainActor
final class BatchRenameSmoke: NSObject, NSApplicationDelegate {
    private var activeController: BatchRenameController?
    private var assertions = 0

    static func main() {
        let app = NSApplication.shared
        #if FILEMINT_NATIVE_QA
        NativeQADisplay.install()
        #endif
        let delegate = BatchRenameSmoke()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
        withExtendedLifetime(delegate) {}
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Task {
            do {
                if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--crash-fixture" {
                    try await Self.crashChild(URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true))
                    throw RenameSmokeFailure(message: "Crash child returned without interruption")
                }
                let root = try makeRunRoot()
                if ProcessInfo.processInfo.environment["FILEMINT_BATCH_RENAME_MODE"] == "workspace-transitions" {
                    try await transitionScenarios(root: root)
                    print("PASS batch rename workspace transitions: \(assertions) assertions")
                    fflush(stdout)
                    NSApp.terminate(nil)
                    return
                }
                if ProcessInfo.processInfo.environment["FILEMINT_BATCH_RENAME_MODE"] == "workspace-preview" {
                    try await workspaceScenarios(root: root)
                    print("Completed workspace visual inspection")
                    fflush(stdout)
                    NSApp.terminate(nil)
                    return
                }
                if ProcessInfo.processInfo.environment["FILEMINT_BATCH_RENAME_MODE"] == "external-export" {
                    try await externalExport(root: root)
                    print("PASS external recovery export: \(assertions) assertions; confirmation/save cancellation, disabled-switch access, manual retirement and original preservation")
                    fflush(stdout)
                    NSApp.terminate(nil)
                    return
                }
                let clipboardCount = NSPasteboard.general.changeCount
                print("CHECK remembered folder access")
                try await authorizationScenarios(root: root)
                try await renumberedAuthorizationScenarios(root: root)
                print("CHECK production engine")
                try await engineScenarios(root: root)
                print("CHECK interrupted recovery")
                try await interruptedRecovery(root: root)
                print("CHECK native previews and keyboard")
                try await workspaceScenarios(root: root)
                print("CHECK reusable rule presets")
                try await presetScenarios(root: root)
                try await previewScenarios(root: root)
                try await transitionScenarios(root: root)
                print("CHECK serialized coordinator")
                try await coordinatorScenarios(root: root)
                try require(NSPasteboard.general.changeCount == clipboardCount, "Fixture changed clipboard")
                print("PASS batch rename sandbox: \(assertions) assertions; mixed files/folders, swap, case, rollback, crash recovery, undo, latest preview, keyboard dispatch, native view renders and serialized ticket intake")
                print("Fixture artifacts: \(root.path)")
                fflush(stdout)
                NSApp.terminate(nil)
            } catch {
                // Only fixed assertion labels/codes: no user paths or file contents.
                if let failure = error as? RenameSmokeFailure { print("FAIL batch rename sandbox: \(failure.message)") }
                else { let value = error as NSError; print("FAIL batch rename sandbox: \(value.domain) \(value.code)") }
                fflush(stdout)
                exit(1)
            }
        }
    }

    private func makeRunRoot() throws -> URL {
        guard Bundle.main.bundleIdentifier == "io.github.daigua.filemint.batch-rename-smoke",
              let runID = Bundle.main.object(forInfoDictionaryKey: "FixtureRunID") as? String,
              !runID.contains("/"), !runID.isEmpty else {
            throw RenameSmokeFailure(message: "Unpublished or wrong fixture identity")
        }
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FileMintBatchRenameQA", isDirectory: true)
            .appendingPathComponent(runID, isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    nonisolated private static func fixture(_ root: URL, names: [String] = ["First.txt", "Folder"]) throws -> [URL] {
        let parent = root.appendingPathComponent("items", isDirectory: true)
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        var values: [URL] = []
        for (index, name) in names.enumerated() {
            let url = parent.appendingPathComponent(name)
            if name == "Folder" {
                try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
                try Data("nested-original".utf8).write(to: url.appendingPathComponent("child.txt"), options: .withoutOverwriting)
            } else { try Data("original-\(index)".utf8).write(to: url, options: .withoutOverwriting) }
            values.append(url)
        }
        return values
    }

    nonisolated private static func prepared(root: URL, selection: [URL]) throws -> (BatchRenameService, BatchRenameSession) {
        let service = BatchRenameService(store: BatchRenameStore(directory: root.appendingPathComponent("state", isDirectory: true)))
        let capture = try BatchRenameSelection.capture(selection: selection)
        let bookmark = try capture.parent.bookmarkData(options: .withSecurityScope,
            includingResourceValuesForKeys: nil, relativeTo: nil)
        let session = try service.prepare(selection: capture, parentBookmark: bookmark,
            observationRoots: [root], privateLocations: [root.appendingPathComponent("state", isDirectory: true)])
        return (service, session)
    }

    nonisolated private static func plan(_ session: BatchRenameSession, service: BatchRenameService,
                             mode: BatchRenameMode) throws -> BatchRenamePlan {
        let proposed = try BatchRenamePlanner.preview(batch: session.batch, revision: 1, mode: mode,
            caseSensitivity: session.caseSensitivity, nativeNameByteLimit: session.nativeNameByteLimit)
        let checked = try BatchRenamePlanner.checkingTargets(of: proposed,
            using: service.observeTargets(preview: proposed, session: session))
        return try BatchRenamePlanner.freeze(checked)
    }

    private func authorizationScenarios(root: URL) async throws {
        let directory = root.appendingPathComponent("remembered-access", isDirectory: true)
        let selection = try Self.fixture(directory, names: ["a.txt", "b.txt"])
        let captured = try await Task.detached(priority: .userInitiated) {
            try BatchRenameSelection.capture(selection: selection)
        }.value
        let cache = BatchRenameAccessStore(file: directory.appendingPathComponent("folder-access.json"))
        let bookmark = try captured.parent.bookmarkData(options: .withSecurityScope,
            includingResourceValuesForKeys: nil, relativeTo: nil)
        try cache.remember(parent: captured.parent, identity: captured.parentIdentity, bookmark: bookmark)
        var pickerCount = 0
        for _ in 0..<2 {
            let access = BatchRenameAccess(store: BatchRenameAccessStore(file: cache.file),
                chooseDirectory: { _, _ in pickerCount += 1; return nil })
            let restored = try await access.authorize(parent: captured.parent, identity: captured.parentIdentity,
                bookmark: nil, allowRelocation: false, language: .english)
            try require(restored != nil && pickerCount == 0, "Fresh access instance did not restore the remembered parent")
            access.release()
        }
        try cache.save([captured.parent.path: .init(identity: captured.parentIdentity, bookmark: Data([255]))])
        let invalidBytes = try Data(contentsOf: cache.file)
        let invalid = BatchRenameAccess(store: cache, chooseDirectory: { _, _ in pickerCount += 1; return nil })
        let cancelled = try await invalid.authorize(parent: captured.parent, identity: captured.parentIdentity,
            bookmark: bookmark, allowRelocation: false, language: .english)
        try require(cancelled == nil && pickerCount == 1, "Invalid saved authority did not request renewed consent")
        invalid.release()
        try require(try Data(contentsOf: cache.file) == invalidBytes, "Cancelled renewal changed remembered authority")
        let independent = BatchRenameAccess(store: cache, chooseDirectory: { _, _ in pickerCount += 1; return nil })
        let accepted = try await independent.authorize(parent: captured.parent, identity: captured.parentIdentity,
            bookmark: bookmark, allowRelocation: false, language: .english, hasIndependentAccess: true)
        independent.release()
        try require(accepted?.0.path == captured.parent.path && pickerCount == 1,
                    "Rejected cache entry hid independently confirmed parent access")

        try Data("damaged".utf8).write(to: cache.file)
        let recovery = BatchRenameAccess(chooseDirectory: { _, _ in pickerCount += 1; return nil })
        let original = try await recovery.authorize(parent: captured.parent, identity: captured.parentIdentity,
            bookmark: bookmark, allowRelocation: true, language: .english)
        try require(original?.0.path == captured.parent.path && pickerCount == 1,
                    "Independent operation bookmark could not restore access with a damaged cache")
        recovery.release()

        let replacementCache = BatchRenameAccessStore(file: directory.appendingPathComponent("replacement-access.json"))
        try replacementCache.remember(parent: captured.parent, identity: captured.parentIdentity, bookmark: bookmark)
        let displaced = directory.appendingPathComponent("original-parent", isDirectory: true)
        try FileManager.default.moveItem(at: captured.parent, to: displaced)
        try await checkReselectParent(captured, displaced: displaced)
        try FileManager.default.createDirectory(at: captured.parent, withIntermediateDirectories: false)
        try await checkReselectParent(captured, displaced: displaced)
        for name in ["a.txt", "b.txt"] { try Data("replacement".utf8).write(to: captured.parent.appendingPathComponent(name)) }
        let replacement = try BatchRenameSelection.capture(selection: ["a.txt", "b.txt"].map { captured.parent.appendingPathComponent($0) })
        let replaced = BatchRenameAccess(store: replacementCache, chooseDirectory: { _, _ in pickerCount += 1; return nil })
        let denied = try await replaced.authorize(parent: replacement.parent, identity: replacement.parentIdentity,
            bookmark: nil, allowRelocation: false, language: .english)
        try require(denied == nil && pickerCount == 2, "Replacement parent reused another directory's saved authority")
        replaced.release()

        let stale = BatchRenameAccess(chooseDirectory: { _, _ in pickerCount += 1; return nil })
        defer { stale.release() }
        do {
            _ = try await stale.authorize(parent: captured.parent, identity: captured.parentIdentity,
                bookmark: nil, allowRelocation: false, language: .english)
            throw RenameSmokeFailure(message: "A replaced captured parent needs a new selection")
        } catch BatchRenameError.parentChanged {
            try require(pickerCount == 2, "A replaced captured parent triggered an authorization prompt")
        }
    }

    private func checkReselectParent(_ captured: BatchRenameSelection, displaced: URL) async throws {
        let wrong = displaced.deletingLastPathComponent()
        for choice: URL? in [nil, wrong, displaced] {
            var prompts = 0
            let access = BatchRenameAccess(chooseDirectory: { _, _ in prompts += 1; return choice })
            defer { access.release() }
            do {
                let grant = try await access.authorize(parent: captured.parent, identity: captured.parentIdentity,
                    bookmark: Data([255]), allowRelocation: true, language: .english)
                try require(choice != wrong && grant?.0.path == choice?.path, "Recovery reused a different folder or ignored cancellation")
            } catch BatchRenameError.parentChanged {
                try require(choice == wrong, "Recovery rejected the relocated parent before it could be reselected")
            }
            try require(prompts == 1, "Recovery did not offer to reselect the original parent")
        }
    }

    private func renumberedAuthorizationScenarios(root: URL) async throws {
        let directory = root.appendingPathComponent("renumbered-access", isDirectory: true)
        let names = ["a.txt", "b.txt"]
        let selection = try Self.fixture(directory, names: names)
        let captured = try BatchRenameSelection.capture(selection: selection)
        let bookmark = try captured.parent.bookmarkData(options: .withSecurityScope,
            includingResourceValuesForKeys: nil, relativeTo: nil)
        var fields = try JSONSerialization.jsonObject(with: JSONEncoder().encode(captured.parentIdentity)) as! [String: Any]
        fields["device"] = captured.parentIdentity.device + 37
        let previous = try JSONDecoder().decode(BatchRenameIdentity.self, from: JSONSerialization.data(withJSONObject: fields))
        let cache = BatchRenameAccessStore(file: directory.appendingPathComponent("folder-access.json"))
        try cache.save([captured.parent.path: .init(identity: previous, bookmark: bookmark)])
        var pickerCount = 0
        for moved in [false, true] {
            let parent = moved ? directory.appendingPathComponent("moved-items", isDirectory: true) : captured.parent
            if moved { try FileManager.default.moveItem(at: captured.parent, to: parent) }
            let snapshot = try BatchRenameSelection.capture(selection: names.map { parent.appendingPathComponent($0) })
            let access = BatchRenameAccess(store: BatchRenameAccessStore(file: cache.file),
                chooseDirectory: { _, _ in pickerCount += 1; return nil })
            defer { access.release() }
            let restored = try await access.authorize(parent: snapshot.parent, identity: snapshot.parentIdentity,
                bookmark: nil, allowRelocation: false, language: .english)
            try require(restored != nil && pickerCount == 0,
                        "Device renumbering or relocation prompted for an already granted directory")
            guard let (resolved, refreshed) = restored else { throw RenameSmokeFailure(message: "Missing restored authority") }
            try require(resolved.path == parent.path && (try snapshot.parentIdentity.matchesDirectory(at: resolved)),
                        "Restored grant did not retain the current operation identity")
            let service = BatchRenameService(store: BatchRenameStore(directory: directory.appendingPathComponent("state")))
            _ = try service.prepare(selection: snapshot, parentBookmark: refreshed,
                observationRoots: [directory], privateLocations: [cache.file])
            if moved {
                try cache.remember(parent: resolved, identity: snapshot.parentIdentity, bookmark: refreshed)
                let grants = try cache.load()
                try require(grants.count == 1 && grants[captured.parent.path] == nil
                            && grants[resolved.path]?.identity == snapshot.parentIdentity,
                            "Refreshing a relocated grant retained the old mount/path entry")
                try require(grants[resolved.path]?.volumeUUID != nil, "Refreshed bookmark omitted persistent volume identity")
            }
        }
    }

    private func engineScenarios(root: URL) async throws {
        let evidence = try await Task.detached(priority: .userInitiated) { () throws -> Int in
            var count = 0
            func check(_ condition: @autoclosure () throws -> Bool, _ label: String) throws {
                guard try condition() else { throw RenameSmokeFailure(message: label) }; count += 1
            }
            for (kind, names, mode) in [
                ("mixed", ["First.txt", "Folder"], BatchRenameMode.rules([.prepend("Renamed_")])),
                ("case", ["alpha.txt", "beta.txt"], .rules([.uppercase])),
                ("remove", ["01-Archive-A.TAR.GZ", "02-Notes-B.md"], .rules([
                    .removeCharacters(count: 3, from: .start), .removeCharacters(count: 2, from: .end)
                ]))
            ] {
                let directory = root.appendingPathComponent(kind, isDirectory: true)
                let selection = try Self.fixture(directory, names: names)
                let (service, session) = try Self.prepared(root: directory, selection: selection)
                let plan = try Self.plan(session, service: service, mode: mode)
                let result = try service.execute(plan: plan, session: session, shouldContinue: { true })
                try check(result.outcome == .renamed && result.renamedCount == 2, "Rule rename did not complete")
                if kind == "mixed" {
                    try check(String(contentsOf: session.parentURL.appendingPathComponent("Renamed_Folder/child.txt"), encoding: .utf8) == "nested-original", "Directory descendant changed")
                } else if kind == "remove" {
                    try check(String(contentsOf: session.parentURL.appendingPathComponent("Archive.TAR.GZ"), encoding: .utf8) == "original-0", "Character removal damaged a compound suffix or bytes")
                    try check(String(contentsOf: session.parentURL.appendingPathComponent("Notes.md"), encoding: .utf8) == "original-1", "Character removal damaged the second file")
                }
                let undo = try service.undoPreview(parentURL: session.parentURL,
                    observationRoots: [directory], privateLocations: [directory.appendingPathComponent("state")])
                let reverted = try service.undo(preview: undo, shouldContinue: { true })
                try check(reverted.outcome == .undone, "Undo did not complete")
                try check(String(contentsOf: selection[0], encoding: .utf8) == "original-0", "Undo changed file bytes")
                try check(!BatchRenameStore(directory: directory.appendingPathComponent("state")).status().canUndo, "Undo generated a redo receipt")
            }

            let swappedRoot = root.appendingPathComponent("swap", isDirectory: true)
            let swapped = try Self.fixture(swappedRoot, names: ["Alpha.txt", "Beta.txt"])
            let (swapService, swapSession) = try Self.prepared(root: swappedRoot, selection: swapped)
            let list = try BatchRenameNameList(text: "Beta\nAlpha", rowIDs: BatchRenamePlanner.orderedRowIDs(in: swapSession.batch))
            let swapPlan = try Self.plan(swapSession, service: swapService, mode: .nameList(list))
            let swapResult = try swapService.execute(plan: swapPlan, session: swapSession, shouldContinue: { true })
            try check(swapResult.outcome == .renamed, "Swap did not complete")
            try check(String(contentsOf: swapped[0], encoding: .utf8) == "original-1", "Swap overwrote first original")
            try check(String(contentsOf: swapped[1], encoding: .utf8) == "original-0", "Swap overwrote second original")

            for stopAt in [3, 5] {
                let directory = root.appendingPathComponent("rollback-\(stopAt)", isDirectory: true)
                let selected = try Self.fixture(directory)
                let (service, session) = try Self.prepared(root: directory, selection: selected)
                let proposed = try Self.plan(session, service: service, mode: .rules([.prepend("Changed_")]))
                let counter = RenameSmokeCounter()
                let result = try service.execute(plan: proposed, session: session, shouldContinue: { counter.next() < stopAt })
                try check(result.outcome == .restored && result.restoredCount == 2, "Cancellation did not fully restore")
                try check(String(contentsOf: selected[0], encoding: .utf8) == "original-0", "Rollback changed original file")
                try check(String(contentsOf: selected[1].appendingPathComponent("child.txt"), encoding: .utf8) == "nested-original", "Rollback changed directory contents")
                try check(!BatchRenameStore(directory: directory.appendingPathComponent("state")).status().hasUnresolvedOperation, "Restored cancellation left a blocker")
            }
            return count
        }.value
        assertions += evidence
    }

    private static func crashChild(_ root: URL) async throws {
        guard root.deletingLastPathComponent().lastPathComponent.count == 36,
              root.lastPathComponent == "interrupted",
              root.path.contains("/FileMintBatchRenameQA/") else {
            throw RenameSmokeFailure(message: "Invalid owned crash fixture")
        }
        try await Task.detached(priority: .userInitiated) {
            let selection = try Self.fixture(root)
            let (service, session) = try Self.prepared(root: root, selection: selection)
            let plan = try Self.plan(session, service: service, mode: .rules([.prepend("Changed_")]))
            let counter = RenameSmokeCounter()
            _ = try service.execute(plan: plan, session: session, shouldContinue: {
                // Production ordering: manifest+stage precede call two, and the
                // first original is staged before call three. Never fake a log.
                if counter.next() == 3 { _exit(73) }
                return true
            })
        }.value
    }

    private func interruptedRecovery(root: URL) async throws {
        let directory = root.appendingPathComponent("interrupted", isDirectory: true)
        let executable = try unwrap(Bundle.main.executableURL, "Missing fixture executable")
        let status = try await Task.detached(priority: .userInitiated) {
            let child = Process()
            child.executableURL = executable
            child.arguments = ["--crash-fixture", directory.path]
            child.standardOutput = FileHandle.nullDevice
            child.standardError = FileHandle.nullDevice
            try child.run()
            child.waitUntilExit()
            return child.terminationStatus
        }.value
        try require(status == 73, "Child failed before the intended crash boundary")
        let store = BatchRenameStore(directory: directory.appendingPathComponent("state", isDirectory: true))
        try require(store.status().hasUnresolvedOperation, "Interrupted operation was not discovered")
        let result = try await Task.detached(priority: .userInitiated) {
            try BatchRenameService(store: store).restore(parentURL: directory.appendingPathComponent("items", isDirectory: true))
        }.value
        try require(result.outcome == .restored && result.restoredCount == 2, "Crash recovery did not fully restore")
        try require(!store.status().hasUnresolvedOperation, "Crash recovery left a blocker")
        try require(try String(contentsOf: directory.appendingPathComponent("items/First.txt"), encoding: .utf8) == "original-0", "Crash recovery changed original bytes")
        try require(try String(contentsOf: directory.appendingPathComponent("items/Folder/child.txt"), encoding: .utf8) == "nested-original", "Crash recovery changed directory contents")
    }

    private func workspaceScenarios(root: URL) async throws {
        for (language, appearance) in [(AppLanguage.chinese, NSAppearance.Name.aqua), (.english, .darkAqua)] {
            let directory = root.appendingPathComponent("workspace-\(language.rawValue)", isDirectory: true)
            let (service, session) = try await Task.detached(priority: .userInitiated) {
                let names = ["IMG_1042.JPG", "IMG_1043.JPG", "IMG_1044.HEIC", "IMG_1045.JPG",
                             "IMG_1046.png", "IMG_1047.JPG", "IMG_1048.JPG", "Folder"]
                return try Self.prepared(root: directory, selection: Self.fixture(directory, names: names))
            }.value
            NSApp.appearance = NSAppearance(named: appearance)
            let controller = BatchRenameController(presetStore: .init(file: directory.appendingPathComponent("presets.json")))
            activeController = controller
            let presentation = Task {
                try await controller.present(session: session, language: language, checkTargets: { preview in
                    try service.observeTargets(preview: preview, session: session)
                }, execute: { plan, continuation in
                    try service.execute(plan: plan, session: session, shouldContinue: continuation)
                })
            }
            try await waitUntil { !controller.isChecking && controller.rows.count == 8 }
            try require(!controller.canSubmit && controller.statusTitle == controller.text(.chooseRule),
                        "Empty workspace did not explain its disabled action")
            let panel = try unwrap(NSApp.windows.first { $0.identifier?.rawValue == "batchRenamePanel" && $0.isVisible }, "Missing workspace panel")
            panel.appearance = NSAppearance(named: appearance)
            try await Task.sleep(for: .milliseconds(180))
            try render(panel, to: root.appendingPathComponent("workspace-empty-\(language.rawValue).png"))
            controller.addRule(.removeCharacters)
            var removal = try unwrap(controller.rules.first, "Missing character removal rule")
            try await waitUntil { controller.canSubmit }
            try require(controller.rows.first?.target == "older", "Default removal did not take one leading character")
            removal.removalCount = "x"
            controller.updateRule(removal)
            try await waitUntil { !controller.isChecking }
            try require(!controller.canSubmit && controller.message == controller.text(.invalidRemovalCount),
                        "An invalid count reused a previous preview")
            removal.removalCount = "7"
            controller.updateRule(removal)
            try await waitUntil { !controller.isChecking }
            try require(!controller.canSubmit && controller.rows.first?.issue == controller.text(.bodyTooShort),
                        "Short names were not marked invalid")
            removal.removalCount = "2"
            removal.removalEdge = .end
            controller.updateRule(removal)
            try await waitUntil { !controller.isChecking }
            try require(controller.rows.first?.target == "Fold" && controller.hasRowErrors && !controller.canSubmit,
                        "Removing the end missed a duplicate or changed the wrong edge")
            try await Task.sleep(for: .milliseconds(180))
            try render(panel, to: root.appendingPathComponent("workspace-remove-\(language.rawValue).png"))
            controller.removeRule(removal.id)
            controller.addRule(.numbering)
            var draft = try unwrap(controller.rules.first, "Missing workspace numbering rule")
            draft.unified = true
            draft.unifiedText = language == .chinese ? "京都漫步" : "Kyoto Walk"
            controller.updateRule(draft)
            try await waitUntil { !controller.isChecking && controller.canSubmit }
            try require(controller.rows.count == 8 && controller.statusTitle == controller.text(.ready),
                        "Ready workspace lost selection or readiness")
            try require(controller.rows.first?.target == "\(draft.unifiedText)_001" &&
                        controller.rows.last?.target == "\(draft.unifiedText)_008.JPG",
                        "Numbered preview no longer follows natural order or preserves suffixes")
            try await Task.sleep(for: .milliseconds(180))
            try render(panel, to: root.appendingPathComponent("workspace-rules-\(language.rawValue).png"))
            if ProcessInfo.processInfo.environment["FILEMINT_BATCH_RENAME_INTERACTIVE"] == "1" {
                print("READY redesigned workspace \(language.rawValue)")
                fflush(stdout)
                _ = try await presentation.value
                activeController = nil
                continue
            }
            try require(panel.contentMinSize.width >= 900 && panel.contentMinSize.height >= 560,
                        "Hosting the workspace removed the minimum window size: \(panel.contentMinSize)")
            panel.setContentSize(panel.contentMinSize)
            controller.selectedRowID = controller.rows.first?.id
            try await Task.sleep(for: .milliseconds(180))
            try render(panel, to: root.appendingPathComponent("workspace-minimum-\(language.rawValue).png"))
            if let table = descendant(in: panel.contentView, matching: { (view: NSTableView) in view.numberOfColumns == 3 }) {
                try require(table.rect(ofColumn: 2).maxX <= table.visibleRect.maxX + 1,
                            "Status column is clipped at minimum window size")
            }
            try require(controller.selectedRow?.target == "\(draft.unifiedText)_001", "Full-name details lost the selected item")
            controller.chooseMode(.nameList)
            controller.setListText(Array(repeating: "Duplicate", count: 8).joined(separator: "\n"))
            try await waitUntil { !controller.isChecking && controller.hasRowErrors }
            try require(!controller.canSubmit && controller.statusTitle == controller.text(.reviewIssues),
                        "Conflicting workspace remained ready")
            controller.selectedRowID = controller.rows.last?.id
            controller.selectFirstIssue()
            try require(controller.selectedRowID == controller.rows.first(where: \.isError)?.id && controller.rows.count == 8,
                        "First-issue navigation changed or hid the complete selection")
            try await Task.sleep(for: .milliseconds(180))
            try render(panel, to: root.appendingPathComponent("workspace-issues-\(language.rawValue).png"))
            controller.chooseMode(.rules)
            try await waitUntil { !controller.isChecking && controller.canSubmit }
            try require(controller.rules == [draft] && controller.listText.contains("Duplicate"),
                        "Mode switch discarded the other draft")
            controller.addRule(.prepend)
            var prefix = try unwrap(controller.rules.last, "Missing workspace prefix")
            prefix.text = "Trip_"; controller.updateRule(prefix)
            try await waitUntil { !controller.isChecking && controller.canSubmit }
            try require(controller.rows.allSatisfy { $0.target.hasPrefix("Trip_") }, "Ordered rules were not composed")
            controller.moveRule(prefix.id, by: -1)
            try await waitUntil { !controller.isChecking && controller.canSubmit }
            try require(controller.rows.allSatisfy { $0.target.hasPrefix(draft.unifiedText) },
                        "Moving a rule did not recompute from original names")
            controller.requestClose()
            _ = try await presentation.value
            activeController = nil
            try require(!BatchRenameStore(directory: directory.appendingPathComponent("state")).status().hasUnresolvedOperation,
                        "Workspace editing created recovery state")
        }
    }

    private func presetScenarios(root: URL) async throws {
        let store = BatchRenamePresetStore(file: root.appendingPathComponent("saved-presets.json"))
        for index in 0...1 {
            let directory = root.appendingPathComponent("presets-\(index)", isDirectory: true)
            let names = index == 0 ? ["First.txt", "Second.txt"] : ["Page 3.JPG", "Page 10.JPG"]
            let (service, session) = try await Task.detached(priority: .userInitiated) {
                try Self.prepared(root: directory, selection: Self.fixture(directory, names: names))
            }.value
            let controller = BatchRenameController(presetStore: store)
            activeController = controller
            let presentation = Task {
                try await controller.present(session: session, language: index == 0 ? .chinese : .english,
                    checkTargets: { try service.observeTargets(preview: $0, session: session) },
                    execute: { try service.execute(plan: $0, session: session, shouldContinue: $1) })
            }
            try await waitUntil { controller.isEditing && !controller.isChecking && !controller.isLoadingPresets }
            let panel = try unwrap(NSApp.windows.first { $0.delegate === controller && $0.isVisible }, "Missing presets window")
            try require(!controller.presetLibraryError && controller.rules.isEmpty && !controller.canSubmit,
                        "Opening a batch reused an old draft")
            controller.chooseMode(.nameList)
            controller.setListText("Private List A\nPrivate List B")
            try require(!controller.canSavePreset, "Name list enabled rule persistence")
            controller.chooseMode(.rules)
            if index == 0 {
                controller.choosePreset(try unwrap(controller.examples.last, "Missing stock preset"))
                var number = try unwrap(controller.rules.first, "Example did not create a numbering rule")
                number.unifiedText = "01-Coast"
                number.text = "Inactive field"
                number.start = "7"
                number.step = "2"
                controller.updateRule(number)
                controller.addRule(.removeCharacters)
                var removal = try unwrap(controller.rules.last, "Missing preset character removal")
                removal.removalCount = "3"
                controller.updateRule(removal)
                controller.chooseOrder(.descending)
                try await waitUntil { controller.canSubmit }
                try require(controller.presetModified && controller.canSavePreset, "Edited example cannot be saved")
                controller.presetDialog = .save
                try await waitUntil { panel.attachedSheet != nil }
                try require(!controller.canSubmit, "A preset sheet allowed a rename")
                controller.confirmPreset(name: "Delivery")
                try await waitUntil { !controller.isSavingPreset && panel.attachedSheet == nil }
                try require(controller.presets.count == 1 && !controller.presetModified, "Preset was not saved")
                let data = try String(contentsOf: store.file, encoding: .utf8)
                try require(!data.contains("Private List") && !data.contains("Inactive field") && !data.contains("First.txt") &&
                            !data.contains("Second.txt"), "Unrelated inputs were persisted")
            } else {
                let saved = try unwrap(controller.presets.first, "New controller did not restore presets")
                try require(saved.rules.last == .removeCharacters(count: 3, from: .start),
                            "Saved preset lost the character removal parameters")
                let occupied = session.parentURL.appendingPathComponent("Coast-007.JPG")
                try Data("other".utf8).write(to: occupied, options: .withoutOverwriting)
                controller.choosePreset(saved)
                try await waitUntil { !controller.isChecking }
                try require(!controller.canSubmit && controller.hasRowErrors && controller.rows.first?.isError == true,
                            "New selection bypassed an occupied target")
                try FileManager.default.moveItem(at: occupied, to: directory.appendingPathComponent("held.jpg"))
                controller.choosePreset(saved)
                try require(controller.isChecking && !controller.canSubmit, "Applying a preset reused a checked preview")
                try await waitUntil { controller.canSubmit }
                try require(controller.rows.map(\.original) == ["Page 10.JPG", "Page 3.JPG"] &&
                            controller.rows.map(\.target) == ["Coast-007.JPG", "Coast-009.JPG"],
                            "Restored rule, sort or suffix changed")
                controller.chooseMode(.nameList)
                try await waitUntil { panel.attachedSheet != nil && controller.isAwaitingReassignment }
                try await confirmReassignment(panel: panel)
                try await waitUntil { !controller.isChecking && controller.mode == .nameList }
                try require(controller.listText == "Private List A\nPrivate List B", "Applying a preset changed list text")
                controller.chooseMode(.rules)
                controller.addRule(.lowercase)
                try await waitUntil { controller.canSubmit }
                controller.choosePreset(saved)
                try require(controller.presetDialog?.id == .replaceDraft && !controller.canSubmit,
                            "Edited preset was replaced without confirmation")
                try await waitUntil { panel.attachedSheet != nil }
                let sheet = try unwrap(panel.attachedSheet, "Missing preset replacement confirmation")
                // Use the same key-window setup as the reassignment keyboard checks.
                NSApp.activate(ignoringOtherApps: true)
                sheet.makeKeyAndOrderFront(nil)
                try await waitUntil { sheet.isKeyWindow }
                try sendKey("\u{1b}", code: 53, modifiers: [], window: sheet)
                try await waitUntil { panel.attachedSheet == nil }
                try require(controller.isEditing && controller.rules.count == 3 && controller.presetModified,
                            "Cancelling preset replacement lost edits")
                controller.presetDialog = .save
                try await waitUntil { panel.attachedSheet != nil }
                controller.confirmPreset(name: "DELIVERY")
                try await waitUntil { !controller.isSavingPreset && controller.presetError != nil }
                try require(controller.presetError == controller.text(.duplicatePreset) && controller.presets == [saved],
                            "Duplicate save discarded the original or dismissed the draft")
                controller.cancelPresetDialog()
                try await waitUntil { panel.attachedSheet == nil }
                controller.presetDialog = .update(saved)
                try await waitUntil { panel.attachedSheet != nil }
                controller.confirmPreset(name: "Delivery v2")
                try await waitUntil { !controller.isSavingPreset && panel.attachedSheet == nil }
                let updated = try unwrap(try store.load().first, "Updated preset was not stored")
                try require(updated.id == saved.id && updated.name == "Delivery v2" && updated.rules.count == 3,
                            "Updating a preset did not retain its identity and rules")
                controller.presetDialog = .remove(updated)
                try await waitUntil { panel.attachedSheet != nil }
                controller.confirmPreset()
                try await waitUntil { !controller.isSavingPreset && panel.attachedSheet == nil }
                try require(try store.load().isEmpty && controller.rules.count == 3 && controller.canSubmit,
                            "Deleting a preset lost the active draft")
            }
            controller.requestClose()
            _ = try await presentation.value
            activeController = nil
            try require(try String(contentsOf: session.parentURL.appendingPathComponent(names[0]), encoding: .utf8) == "original-0",
                        "Managing presets performed an implicit rename")
        }
    }

    private func transitionScenarios(root: URL) async throws {
        let directory = root.appendingPathComponent("transitions", isDirectory: true)
        let (service, session) = try await Task.detached(priority: .userInitiated) {
            try Self.prepared(root: directory, selection: Self.fixture(directory, names: ["Alpha.txt", "Beta.txt"]))
        }.value
        let controller = BatchRenameController(presetStore: .init(file: directory.appendingPathComponent("presets.json")))
        activeController = controller
        let presentation = Task {
            try await controller.present(session: session, language: .english,
                checkTargets: { try service.observeTargets(preview: $0, session: session) },
                execute: { try service.execute(plan: $0, session: session, shouldContinue: $1) })
        }
        try await waitUntil { !controller.isChecking && controller.rows.count == 2 }
        controller.chooseMode(.nameList)
        controller.setListText("First\nSecond")
        try await waitUntil { !controller.isChecking && controller.canSubmit }
        controller.requestClose()
        _ = try await presentation.value
        // A queued NSTextView/SwiftUI binding callback can outlive its panel.
        // It must not create a preview with no source session or worker to finish it.
        controller.setListText("Late first\nLate second")
        try require(controller.listText == "First\nSecond" && !controller.isChecking,
                    "Closed editor callback started an ownerless checking state")

        let sorting = Task {
            try await controller.present(session: session, language: .english,
                checkTargets: { try service.observeTargets(preview: $0, session: session) },
                execute: { try service.execute(plan: $0, session: session, shouldContinue: $1) })
        }
        try await waitUntil { !controller.isChecking && controller.rows.count == 2 && controller.isEditing }
        controller.chooseMode(.nameList)
        controller.setListText("First\nSecond")
        try await waitUntil { !controller.isChecking && controller.canSubmit }
        let panel = try unwrap(NSApp.windows.first { $0.identifier?.rawValue == "batchRenamePanel" && $0.isVisible }, "Missing sort panel")
        let originalRows = controller.rows.map { [$0.original, $0.target] }
        controller.chooseOrder(.descending)
        try await waitUntil { panel.attachedSheet != nil }
        try require(controller.isAwaitingReassignment && !controller.canSubmit && controller.order == .ascending &&
                    controller.statusTitle == controller.text(.awaitingReassignment),
                    "Pending reassignment changed the checked order or enabled submission")
        controller.setListText("Unexpected\nEdit")
        controller.chooseMode(.rules)
        try require(controller.mode == .nameList && controller.listText == "First\nSecond",
                    "Underlying edits changed a pending reassignment")
        let firstSheet = try unwrap(panel.attachedSheet, "Missing reassignment sheet")
        let cancel = try unwrap(descendant(in: firstSheet.contentView, matching: { (button: NSButton) in
            button.title == "Cancel" && button.cell === firstSheet.defaultButtonCell
        }), "Reassignment does not default to Cancel")
        if let content = firstSheet.contentView {
            content.layoutSubtreeIfNeeded()
            let frame = cancel.convert(cancel.bounds, to: content)
            let bottomGap = content.isFlipped ? content.bounds.maxY - frame.maxY : frame.minY - content.bounds.minY
            try require(bottomGap >= 8 && bottomGap <= 32 && content.bounds.height < 160,
                        "Confirmation has excessive empty space below its actions")
        }
        try render(firstSheet, to: root.appendingPathComponent("confirmation-english.png"))
        // AppKit may normalize the key-equivalent string when installing the
        // default cell. Check its ownership above and actual Return below.
        NSApp.activate(ignoringOtherApps: true)
        firstSheet.makeKeyAndOrderFront(nil)
        try await waitUntil { firstSheet.isKeyWindow }
        print("CHECK reassignment Return cancellation")
        try sendKey("\r", code: 36, modifiers: [], window: firstSheet)
        try await waitUntil { !controller.isAwaitingReassignment && panel.attachedSheet == nil }
        try require(controller.order == .ascending && controller.rows.map { [$0.original, $0.target] } == originalRows && controller.canSubmit,
                    "Cancelling reassignment changed the original mapping")

        controller.chooseOrder(.descending)
        try await waitUntil { panel.attachedSheet != nil }
        let escapeSheet = try unwrap(panel.attachedSheet, "Missing Escape cancellation sheet")
        try await waitUntil { escapeSheet.isKeyWindow }
        print("CHECK reassignment Escape cancellation")
        try sendKey("\u{1b}", code: 53, modifiers: [], window: escapeSheet)
        try await waitUntil { !controller.isAwaitingReassignment && panel.attachedSheet == nil }
        try require(panel.isVisible && controller.order == .ascending && controller.rows.map { [$0.original, $0.target] } == originalRows,
                    "Escape closed the workspace or changed the name-list mapping")

        controller.chooseOrder(.descending)
        try await confirmReassignment(panel: panel)
        try await waitUntil { !controller.isChecking && controller.canSubmit }
        try require(controller.order == .descending && controller.listText == "First\nSecond" &&
                    controller.rows.map(\.original) == ["Beta.txt", "Alpha.txt"] &&
                    controller.rows.map(\.target) == ["First.txt", "Second.txt"],
                    "Confirmed reassignment lost text or mapped names to the old order")
        controller.chooseMode(.rules)
        controller.chooseOrder(.ascending)
        try await waitUntil { !controller.isChecking }
        controller.chooseMode(.nameList)
        try await waitUntil { panel.attachedSheet != nil }
        let modeSheet = try unwrap(panel.attachedSheet, "Missing mode reassignment sheet")
        let modeCancel = try unwrap(descendant(in: modeSheet.contentView, matching: { (button: NSButton) in
            button.title == "Cancel"
        }), "Missing mode cancellation")
        modeCancel.performClick(nil)
        try await waitUntil { !controller.isAwaitingReassignment }
        try require(controller.mode == .rules && controller.order == .ascending && controller.listText == "First\nSecond",
                    "Cancelled return to list changed mode, order or draft")
        controller.chooseMode(.nameList)
        try await confirmReassignment(panel: panel)
        try await waitUntil { !controller.isChecking && controller.canSubmit }
        try require(controller.mode == .nameList && controller.rows.map(\.original) == ["Alpha.txt", "Beta.txt"] &&
                    controller.rows.map(\.target) == ["First.txt", "Second.txt"],
                    "Confirmed return to list did not rebuild its mapping")
        controller.chooseOrder(.descending)
        try await waitUntil { panel.attachedSheet != nil }
        controller.requestClose()
        _ = try await sorting.value
        try require(!controller.isAwaitingReassignment && !controller.isChecking && !panel.isVisible,
                    "Closing confirmation retained an active modal or checking state")

        // Reuse the same production controller through several list/result/undo
        // windows, including late editor callbacks after the result window closes.
        for cycle in 0..<5 {
            let editing = Task {
                try await controller.present(session: session, language: .english,
                    checkTargets: { try service.observeTargets(preview: $0, session: session) },
                    execute: { try service.execute(plan: $0, session: session, shouldContinue: $1) })
            }
            try await waitUntil { controller.isEditing && !controller.isChecking }
            controller.chooseMode(.nameList)
            controller.setListText("Renamed-\(cycle)-A\nRenamed-\(cycle)-B")
            try await waitUntil { !controller.isChecking && controller.canSubmit }
            controller.submit()
            try await waitUntil { !controller.isRunning && controller.result != nil }
            try require(controller.result?.outcome == .renamed, "Repeated list rename failed")
            controller.chooseResultAction(.undo)
            try require(try await editing.value == .undo, "Result action did not request undo")
            let reverse = try await Task.detached(priority: .userInitiated) {
                try service.undoPreview(parentURL: session.parentURL,
                    observationRoots: [directory], privateLocations: [directory.appendingPathComponent("state")])
            }.value
            let undo = Task {
                await controller.presentUndo(preview: reverse, language: .english) {
                    try service.undo(preview: reverse, shouldContinue: $0)
                }
            }
            try await waitUntil { controller.isUndo && controller.canSubmit }
            controller.setListText("Late\nCallback")
            controller.chooseOrder(.descending)
            controller.chooseMode(.nameList)
            controller.addRule(.prepend)
            try require(controller.canSubmit && !controller.isChecking && controller.rules.isEmpty,
                        "Late editing callback invalidated the undo preview")
            controller.submit()
            try await waitUntil { !controller.isRunning && controller.result != nil }
            try require(controller.result?.outcome == .undone, "Repeated result-page undo failed")
            controller.requestClose()
            _ = await undo.value
            let store = BatchRenameStore(directory: directory.appendingPathComponent("state"))
            try require(!store.status().hasUnresolvedOperation && !store.status().canUndo &&
                        (try String(contentsOf: session.parentURL.appendingPathComponent("Alpha.txt"), encoding: .utf8)) == "original-0" &&
                        (try String(contentsOf: session.parentURL.appendingPathComponent("Beta.txt"), encoding: .utf8)) == "original-1",
                        "Undo did not preserve originals or consume the receipt")
        }
        activeController = nil
    }

    private func confirmReassignment(panel: NSWindow) async throws {
        try await waitUntil { panel.attachedSheet != nil }
        let sheet = try unwrap(panel.attachedSheet, "Missing reassignment confirmation")
        let confirm = try unwrap(descendant(in: sheet.contentView, matching: { (button: NSButton) in
            button.title == "Reassign" && button.keyEquivalent != "\r"
        }), "Missing explicit reassignment action")
        confirm.performClick(nil)
        try await waitUntil { panel.attachedSheet == nil }
    }

    private func previewScenarios(root: URL) async throws {
        for (language, appearance) in [(AppLanguage.chinese, NSAppearance.Name.aqua), (.english, .darkAqua)] {
            let directory = root.appendingPathComponent("ui-\(language.rawValue)", isDirectory: true)
            let (service, session) = try await Task.detached(priority: .userInitiated) {
                let selection = try Self.fixture(directory)
                return try Self.prepared(root: directory, selection: selection)
            }.value
            NSApp.appearance = NSAppearance(named: appearance)
            let gate = RenameSmokePreviewGate()
            let controller = BatchRenameController(presetStore: .init(file: directory.appendingPathComponent("presets.json")))
            activeController = controller
            let presentation = Task {
                try await controller.present(session: session, language: language, checkTargets: { preview in
                    try gate.waitOnce()
                    return try service.observeTargets(preview: preview, session: session)
                }, execute: { plan, continuation in
                    try service.execute(plan: plan, session: session, shouldContinue: continuation)
                })
            }
            try await waitUntil { controller.isChecking && controller.rows.count == 2 }
            controller.addRule(.prepend)
            var draft = try unwrap(controller.rules.first, "Missing prepend draft")
            draft.text = "Old_"; controller.updateRule(draft)
            try require(!controller.canSubmit, "Checking preview enabled submission")
            draft.text = "Current_"; controller.updateRule(draft)
            gate.release()
            try await waitUntil { !controller.isChecking && controller.canSubmit }
            try require(controller.rows.allSatisfy { $0.target.hasPrefix("Current_") }, "Obsolete preview replaced the latest revision")
            try await checkUnicodePreview(controller)
            let panel = try unwrap(NSApp.windows.first { $0.identifier?.rawValue == "batchRenamePanel" && $0.isVisible }, "Missing rename panel")
            try require(panel.isKeyWindow && NSApp.isActive, "Rename panel did not take focus")
            panel.appearance = NSAppearance(named: appearance)
            try await Task.sleep(for: .milliseconds(180))
            try render(panel, to: root.appendingPathComponent("preview-\(language.rawValue).png"))
            let ruleField = try unwrap(descendant(in: panel.contentView, matching: { (field: NSTextField) in
                field.isEditable && field.stringValue == "Current_"
            }), "Missing native rule text field")
            try require(panel.makeFirstResponder(ruleField), "Cannot focus the native rule text field")
            try sendKey("\r", code: 36, modifiers: [], window: panel)
            try await Task.sleep(for: .milliseconds(120))
            try require(!controller.isRunning && controller.result == nil, "Ordinary Return committed a rename")
            // Ending text-field editing may deliver a binding update and start
            // another preview. A keyboard commit must wait for that revision.
            try await waitUntil { !controller.isChecking && controller.canSubmit }
            if ProcessInfo.processInfo.environment["FILEMINT_BATCH_RENAME_INTERACTIVE"] == "1" {
                print("READY native batch rename \(language.rawValue); fixture artifacts: \(root.path)")
                fflush(stdout)
                _ = try await presentation.value
                activeController = nil
                continue
            }
            // The production submit action and engine run, while this fixture
            // owns every input and all private operation records.
            try sendKey("\r", code: 36, modifiers: .command, window: panel)
            try await waitUntil { !controller.isRunning && controller.result != nil }
            try require(controller.result?.outcome == .renamed, "Native submit did not rename")
            try render(panel, to: root.appendingPathComponent("result-\(language.rawValue).png"))
            try sendKey("\u{1b}", code: 53, modifiers: [], window: panel)
            try await waitUntil { !panel.isVisible }
            _ = try await presentation.value
            activeController = nil
        }
        try await maximumPreview(root: root)
    }

    private func checkUnicodePreview(_ controller: BatchRenameController) async throws {
        // Build two differently spelled intermediate names without depending
        // on filesystem normalization of the fixture's original URLs.
        var added: [UUID] = []
        for (search, replacement) in [("First", "café-A"), ("Folder", "cafe\u{301}-B"), ("é", "X")] {
            controller.addRule(.replace)
            var rule = try unwrap(controller.rules.last, "Missing literal replacement rule")
            added.append(rule.id)
            rule.text = search
            rule.replacement = replacement
            controller.updateRule(rule)
        }
        try await waitUntil { !controller.isChecking && controller.canSubmit }
        try require(controller.rows.filter { $0.target.contains("cafX") }.map(\.original) == ["First.txt"],
                    "Composed literal did not match the first filename")
        var edited = try unwrap(controller.rules.last, "Missing composed search draft")
        edited.text = "e\u{301}"
        controller.updateRule(edited)
        try require(!controller.canSubmit, "A byte-distinct edit kept the previous plan executable")
        try await waitUntil { !controller.isChecking && controller.canSubmit }
        try require(controller.rows.filter { $0.target.contains("cafX") }.map(\.original) == ["Folder"],
                    "Decomposed search reused the composed preview")
        for id in added { controller.removeRule(id) }
        try await waitUntil { !controller.isChecking && controller.canSubmit }
    }

    private func maximumPreview(root: URL) async throws {
        let directory = root.appendingPathComponent("maximum-preview", isDirectory: true)
        let (service, session) = try await Task.detached(priority: .userInitiated) {
            let selected = try Self.fixture(directory, names: (0..<1_000).map { "Item-\($0).txt" })
            return try Self.prepared(root: directory, selection: selected)
        }.value
        let controller = BatchRenameController(presetStore: .init(file: directory.appendingPathComponent("presets.json")))
        activeController = controller
        let presentation = Task {
            try await controller.present(session: session, language: .english, checkTargets: { preview in
                try service.observeTargets(preview: preview, session: session)
            }, execute: { plan, continuation in
                try service.execute(plan: plan, session: session, shouldContinue: continuation)
            })
        }
        try await waitUntil { !controller.isChecking && controller.rows.count == 1_000 }
        controller.chooseMode(.nameList)
        let list = (0..<1_000).map { "Revised-\($0)" }.joined(separator: "\n")
        controller.setListText(list)
        try await waitUntil { !controller.isChecking && controller.canSubmit }
        try require(controller.rows.count == 1_000 && controller.rows.allSatisfy { $0.target.hasPrefix("Revised-") && $0.target.hasSuffix(".txt") }, "Name-list preview lost rows or protected suffixes")
        controller.setListText(String(repeating: "x", count: BatchRenameNameList.maximumBytes + 1))
        try require(controller.listText == list, "Oversized list edit replaced the previous draft")
        let panel = try unwrap(NSApp.windows.first { $0.identifier?.rawValue == "batchRenamePanel" && $0.isVisible }, "Missing thousand-row panel")
        try await Task.sleep(for: .milliseconds(180))
        try render(panel, to: root.appendingPathComponent("name-list-1000.png"))
        let editor = try unwrap(descendant(in: panel.contentView, matching: { (view: NSTextView) in
            view.isEditable && view.string == list
        }), "Missing native name-list editor")
        try require(panel.makeFirstResponder(editor), "Cannot focus the native name-list editor")
        try sendKey("\u{1b}", code: 53, modifiers: [], window: panel)
        try await waitUntil { !panel.isVisible }
        _ = try await presentation.value
        activeController = nil
        try require(!BatchRenameStore(directory: directory.appendingPathComponent("state")).status().hasUnresolvedOperation, "Closing preview created operation state")
        try require(try String(contentsOf: session.parentURL.appendingPathComponent("Item-0.txt"), encoding: .utf8) == "original-0", "Preview changed the first file")
        try require(try String(contentsOf: session.parentURL.appendingPathComponent("Item-999.txt"), encoding: .utf8) == "original-999", "Preview changed the last file")
    }

    private func render(_ window: NSWindow, to output: URL) throws {
        let view = try unwrap(window.contentView, "Missing native content view")
        view.layoutSubtreeIfNeeded(); window.display()
        try require(view.bounds.width > 0 && view.bounds.height > 0,
                    "Native workspace has empty bounds for \(output.lastPathComponent): \(view.bounds.size); window \(window.frame.size)")
        let bitmap = try unwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds), "Native render allocation failed")
        view.cacheDisplay(in: view.bounds, to: bitmap)
        // NSHostingView's root can be transparent. Composite its real cached
        // pixels onto the window background without changing product visuals.
        let opaque = NSImage(size: view.bounds.size)
        window.effectiveAppearance.performAsCurrentDrawingAppearance {
            opaque.lockFocus()
            window.backgroundColor.setFill()
            NSBezierPath(rect: NSRect(origin: .zero, size: view.bounds.size)).fill()
            bitmap.draw(in: NSRect(origin: .zero, size: view.bounds.size))
            opaque.unlockFocus()
        }
        let tiff = try unwrap(opaque.tiffRepresentation, "Opaque native render failed")
        let composite = try unwrap(NSBitmapImageRep(data: tiff), "Opaque native bitmap failed")
        let data = try unwrap(composite.representation(using: .png, properties: [:]), "Native PNG render failed")
        try data.write(to: output, options: .withoutOverwriting)
        if ProcessInfo.processInfo.environment["FILEMINT_BATCH_RENAME_EXPORT_ARTIFACTS"] == "1" {
            // Explicitly export only this render's newly generated bytes. The
            // host can inspect QA artifacts without opening container files.
            let record = ["artifact": output.lastPathComponent, "pngBase64": data.base64EncodedString()]
            let encoded = try JSONSerialization.data(withJSONObject: record, options: .sortedKeys)
            FileHandle.standardOutput.write(encoded)
            FileHandle.standardOutput.write(Data([10]))
        }
        assertions += 1
    }

    private func coordinatorScenarios(root: URL) async throws {
        let directory = root.appendingPathComponent("coordinator", isDirectory: true)
        let first = try Self.fixture(directory.appendingPathComponent("first", isDirectory: true))
        let later = try Self.fixture(directory.appendingPathComponent("later", isDirectory: true), names: ["Later-1.txt", "Later-2.txt"])
        let captures = try await Task.detached(priority: .userInitiated) {
            (try BatchRenameSelection.capture(selection: first), try BatchRenameSelection.capture(selection: later))
        }.value
        let preferencesFile = directory.appendingPathComponent("preferences.json")
        var preferences = FileMintPreferences.default
        preferences.monitoredFolderURLs = [directory]
        preferences.monitoredFolderBookmarks = [:]
        preferences.fileTools.isEnabled = true
        preferences.fileTools.batchRename = true
        preferences.language = .english
        try FileMintPreferencesStore(fileURL: preferencesFile).save(preferences)
        let sharedAccess = RememberedFileAccess(preferencesFile: preferencesFile)
        try sharedAccess.rememberWriteDirectory(directory)
        let ticketsDirectory = directory.appendingPathComponent("tickets", isDirectory: true)
        let tickets = FileOperationTicketStore(directory: ticketsDirectory)
        let pending = PendingFileMoveStore(file: directory.appendingPathComponent("pending-move.json"))
        let controller = BatchRenameController(presetStore: .init(file: directory.appendingPathComponent("presets.json")))
        activeController = controller
        var feedback: [String] = []
        let operations = BatchRenameOperations(store: BatchRenameStore(directory: directory.appendingPathComponent("rename-state")),
            accessStore: BatchRenameAccessStore(file: directory.appendingPathComponent("rename-folder-access.json")),
            controller: controller, preferencesFile: preferencesFile, feedback: { feedback.append($0) })
        let coordinator = FileOperationCoordinator(store: pending, tickets: tickets, preferencesFile: preferencesFile,
            aliasAccessStore: DesktopAliasAccessStore(file: directory.appendingPathComponent("alias-access.json")),
            openWithAccessStore: OpenWithFolderAccessStore(file: directory.appendingPathComponent("open-access.json")),
            desktopDirectory: directory.appendingPathComponent("unused-desktop"),
            resourceController: ResourceToolsController(preferencesFile: preferencesFile), renameOperations: operations)
        let firstURL = try tickets.enqueue(.batchRename(selection: captures.0))
        coordinator.enqueue(firstURL)
        try require(coordinator.isBusy, "Rename intake did not synchronously reserve ownership")
        try await waitUntil { !feedback.isEmpty || !controller.isChecking && controller.rows.count == 2 }
        try require(feedback.isEmpty, "Initial coordinator request failed: \(feedback.joined(separator: "; "))")
        let remembered = try BatchRenameAccessStore(file: directory.appendingPathComponent("rename-folder-access.json")).load()
        try require(remembered.isEmpty, "Using a shared directory grant created a second reusable rename grant")
        let firstRows = controller.rows.map(\.id)
        let secondURL = try tickets.enqueue(.batchRename(selection: captures.1))
        coordinator.enqueue(secondURL)
        try await waitUntil { feedback.count == 1 }
        try require(feedback[0] == BatchRenameText.busy.text(.english), "Busy request did not report rejection")
        try require(try tickets.consume(secondURL) == nil, "Busy ticket was not promptly consumed")
        try require(controller.rows.map(\.id) == firstRows && coordinator.isBusy, "Second request replaced the active batch")
        try require(!ApplicationTerminationPolicy.canQuit(pendingCreations: 0, hasActiveWrite: false,
            hasFileOperation: coordinator.isBusy, hasFavoriteOperation: false), "Panel did not hold quit guard")
        let queuedMove = try tickets.enqueue(.prepare(later))
        coordinator.enqueue(queuedMove)
        let id = try unwrap(URLComponents(url: queuedMove, resolvingAgainstBaseURL: false)?.queryItems?.first?.value, "Missing queued ticket ID")
        try require(FileManager.default.fileExists(atPath: ticketsDirectory.appendingPathComponent("\(id).json").path), "Other operation ticket consumed before rename closed")
        controller.requestClose()
        try await waitUntil { !coordinator.isBusy }
        try sharedAccess.forgetDirectoryWrite(at: directory.resolvingSymlinksInPath().standardizedFileURL.path)
        try require(try pending.load()?.items.map(\.source) == later, "Existing move queue did not resume after rename closed")
        let expired = try tickets.enqueue(.batchRename(selection: captures.1), now: Date().addingTimeInterval(-61))
        coordinator.enqueue(expired)
        try await waitUntil { !coordinator.isBusy && feedback.count == 2 }
        try require(feedback[1] == BatchRenameText.invalidPreview.text(.english), "Expired request lacked explicit rejection")
        try require(try tickets.consume(expired) == nil, "Expired ticket remained replayable")
        coordinator.enqueue(firstURL)
        try await waitUntil { !coordinator.isBusy && feedback.count == 3 }
        try require(!controller.focusExistingPanel(), "Rejected request opened another panel")
        try require(ApplicationTerminationPolicy.canQuit(pendingCreations: 0, hasActiveWrite: false,
            hasFileOperation: coordinator.isBusy, hasFavoriteOperation: false), "Closed panel retained quit guard")
        activeController = nil
    }

    /// Interactive permission acceptance only targets a newly created host QA
    /// destination. The source evidence and remaining original are synthetic.
    private func externalExport(root: URL) async throws {
        let externalPath = ProcessInfo.processInfo.environment["FILEMINT_BATCH_RENAME_EXPORT_DIRECTORY"]
        if let externalPath {
            guard externalPath.hasPrefix("/private/tmp/filemint-batch-rename-export.") else {
                throw RenameSmokeFailure(message: "External export requires a dedicated host QA destination")
            }
            let handle = open(externalPath, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
            if handle >= 0 { close(handle) }
            try require(handle < 0, "External QA destination was readable before the Save panel grant")
        }
        let store = BatchRenameStore(directory: root.appendingPathComponent("corrupt-state", isDirectory: true))
        try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        let originalIndex = Data("FileMint QA corrupt control record\n".utf8)
        let index = store.directory.appendingPathComponent("index.json")
        try originalIndex.write(to: index, options: .withoutOverwriting)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: index.path)
        let remaining = root.appendingPathComponent("remaining-staged-original.txt")
        let originalBytes = Data("FileMint QA remaining original\n".utf8)
        try originalBytes.write(to: remaining, options: .withoutOverwriting)
        let preferencesFile = root.appendingPathComponent("preferences.json")
        var preferences = FileMintPreferences.default
        preferences.language = .english
        preferences.monitoredFolderURLs = []
        preferences.monitoredFolderBookmarks = [:]
        preferences.fileTools.isEnabled = false
        preferences.fileTools.batchRename = false
        try FileMintPreferencesStore(fileURL: preferencesFile).save(preferences)
        var feedback: [String] = []
        let operations = BatchRenameOperations(store: store,
            accessStore: BatchRenameAccessStore(file: root.appendingPathComponent("rename-folder-access.json")),
            controller: BatchRenameController(presetStore: .init(file: root.appendingPathComponent("presets.json"))),
            preferencesFile: preferencesFile, feedback: { feedback.append($0) })
        try require(store.status().hasUnresolvedOperation && store.status().isCorrupt, "Synthetic corrupt record not blocked")
        for stage in ["cancel confirmation", "cancel save panel"] {
            print("READY external export: \(stage)")
            fflush(stdout)
            try await operations.perform(.exportAndUnblock, preferencesFile: preferencesFile)
            try require(store.status().hasUnresolvedOperation, "Cancelled export cleared the blocker")
            try require(try Data(contentsOf: index) == originalIndex, "Cancelled export altered original control bytes")
            try require(try Data(contentsOf: remaining) == originalBytes, "Cancelled export touched a remaining original")
            try require(feedback.isEmpty, "Cancelled export reported success")
        }
        print("READY external export: confirm and choose the unique host QA destination")
        fflush(stdout)
        try await operations.perform(.exportAndUnblock, preferencesFile: preferencesFile)
        try require(!store.status().hasUnresolvedOperation && !store.status().canUndo, "Manual retirement left a blocker or undo")
        try require(!FileManager.default.fileExists(atPath: index.path), "Manual retirement retained retired private index")
        try require(try Data(contentsOf: remaining) == originalBytes, "Manual retirement touched a remaining original")
        try require(feedback.count == 1 && feedback[0].contains("manually closed"), "Manual retirement did not report its actual outcome")
    }

    private func sendKey(_ characters: String, code: UInt16, modifiers: NSEvent.ModifierFlags, window: NSWindow) throws {
        let event = try unwrap(NSEvent.keyEvent(with: .keyDown, location: .zero,
            modifierFlags: modifiers, timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, characters: characters,
            charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code), "Unable to create keyboard event")
        NSApp.sendEvent(event)
    }

    private func waitUntil(line: Int = #line, _ condition: @MainActor () -> Bool) async throws {
        for _ in 0..<300 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw RenameSmokeFailure(message: "Native condition timed out at line \(line)")
    }

    private func require(_ condition: Bool, _ label: String) throws {
        guard condition else { throw RenameSmokeFailure(message: label) }
        assertions += 1
    }

    private func unwrap<T>(_ value: T?, _ label: String) throws -> T {
        guard let value else { throw RenameSmokeFailure(message: label) }
        return value
    }

    private func descendant<T: NSView>(in root: NSView?, matching predicate: (T) -> Bool) -> T? {
        guard let root else { return nil }
        if let value = root as? T, predicate(value) { return value }
        for child in root.subviews {
            if let result = descendant(in: child, matching: predicate) { return result }
        }
        return nil
    }
}
