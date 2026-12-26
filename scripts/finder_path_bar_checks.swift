import AppKit
import FileMintCore

/// Exercise the real coordinator and ticket store without querying the host's Finder.
@MainActor
func checkFinderPathBarDispatch(root: URL) async throws {
    func require(_ condition: Bool, _ message: String) throws {
        if !condition {
            throw NSError(domain: "FinderPathBarDispatchQA", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
        }
    }
    let folder = root.appendingPathComponent("Finder-Test", isDirectory: true)
    let desktop = root.appendingPathComponent("Desktop", isDirectory: true)
    let preferencesFile = root.appendingPathComponent("path-bar-settings.json")
    let store = FileMintPreferencesStore(fileURL: preferencesFile)
    let ticketDirectory = root.appendingPathComponent("path-bar-tickets", isDirectory: true)
    let tickets = FileOperationTicketStore(directory: ticketDirectory)
    var saved = FileMintPreferences.default
    saved.fileTools.isEnabled = true
    saved.fileTools.finderPathBar = true
    saved.fileTools.fileVisibility = true
    saved.monitoredFolderURLs = [folder, desktop]
    try store.save(saved)
    let original = try Data(contentsOf: preferencesFile)
    let now = Date()
    let request = FileOperationRequest.toggleFinderPathBar(directory: folder, processID: 701, windowNumber: 23)
    var hiddenCount = 0
    var received: [FinderWindowIdentity] = []
    var admissions: [Bool] = []
    let revokeOnWindow: CGWindowID = 24
    let coordinator = FileOperationCoordinator(tickets: tickets, preferencesFile: preferencesFile,
        desktopDirectory: desktop, ticketClock: { now }, hiddenFilesToggle: { _ in hiddenCount += 1 },
        pathBarToggle: { target, window, validate in
            if target == folder { received.append(window) }
            if window.windowNumber == revokeOnWindow {
                var latest = store.load()
                latest.fileTools.finderPathBar = false
                try store.save(latest)
            }
            admissions.append(validate())
            return true
        })
    func deliver(_ url: URL) async throws {
        coordinator.enqueue(url)
        for _ in 0..<150 where coordinator.isBusy { try await Task.sleep(for: .milliseconds(10)) }
        try require(!coordinator.isBusy, "Path bar operation did not release the coordinator")
    }
    let first = try tickets.enqueue(request, now: now)
    try await deliver(first)
    try await deliver(first)
    try await deliver(tickets.enqueue(.toggleHiddenFiles(directory: folder), now: now))
    try require(received == [.init(processID: 701, windowNumber: 23)] && admissions == [true] && hiddenCount == 1,
                "The independent Finder display commands did not dispatch exactly once")
    try require(try Data(contentsOf: preferencesFile) == original, "The path bar command changed saved settings")

    try await deliver(tickets.enqueue(request, now: now.addingTimeInterval(-61)))
    for target in [desktop, root] {
        try await deliver(tickets.enqueue(.toggleFinderPathBar(directory: target, processID: 701, windowNumber: 23), now: now))
    }
    try await deliver(tickets.enqueue(.toggleFinderPathBar(directory: folder, processID: 701, windowNumber: 0), now: now))
    let revoked = try tickets.enqueue(request, now: now)
    saved.fileTools.finderPathBar = false
    try store.save(saved)
    try await deliver(revoked)
    saved.fileTools.finderPathBar = true
    try store.save(saved)

    guard let release = coordinator.reserveExternalPresentation() else {
        throw FinderPathBarServiceError.unavailable
    }
    let busy = try tickets.enqueue(request, now: now)
    coordinator.enqueue(busy)
    let id = URLComponents(url: busy, resolvingAgainstBaseURL: false)?.queryItems?.first?.value ?? ""
    let pending = ticketDirectory.appendingPathComponent(id + ".json")
    for _ in 0..<150 where FileManager.default.fileExists(atPath: pending.path) {
        try await Task.sleep(for: .milliseconds(10))
    }
    release()
    try require(!FileManager.default.fileExists(atPath: pending.path) && admissions == [true],
                "Busy, expired, invalid or revoked requests must be consumed without dispatch")
    try await deliver(tickets.enqueue(.toggleFinderPathBar(directory: folder, processID: 701,
                                                          windowNumber: revokeOnWindow), now: now))
    try require(admissions == [true, false], "The last authorization check did not observe the updated switch")
    print("PASS Finder path bar: native events, isolation, consent, state readback, window binding, stale and busy dispatch")
}
