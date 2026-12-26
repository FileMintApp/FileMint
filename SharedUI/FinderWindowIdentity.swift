import AppKit

/// Bind one menu click to the front Finder window across a possible cold launch.
/// Quartz numbers and Finder's scripting IDs are separate namespaces.
struct FinderWindowIdentity: Equatable, Sendable {
    let processID: pid_t
    let windowNumber: CGWindowID

    static var foregroundFinder: NSRunningApplication? {
        guard let app = NSWorkspace.shared.frontmostApplication, !app.isTerminated,
              app.bundleIdentifier == "com.apple.finder",
              app.bundleURL?.path == "/System/Library/CoreServices/Finder.app" else { return nil }
        return app
    }

    static func capture() -> Self? {
        guard let app = foregroundFinder,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                       kCGNullWindowID) as? [[String: Any]],
              let front = windows.first(where: {
                  $0[kCGWindowOwnerPID as String] as? pid_t == app.processIdentifier &&
                  $0[kCGWindowLayer as String] as? Int == 0
              }), let number = front[kCGWindowNumber as String] as? CGWindowID, number != kCGNullWindowID else { return nil }
        return .init(processID: app.processIdentifier, windowNumber: number)
    }
}
