import Foundation

public enum LoginItemState: Sendable {
    case notRegistered, enabled, requiresApproval, notFound
}

public enum LoginItemPolicy {
    public static func shouldShowSettingsOnLaunch(isDefault: Bool, event: NSAppleEventDescriptor?) -> Bool {
        guard isDefault, let event,
              event.paramDescriptor(forKeyword: AEKeyword(kAEApplicationActivationExpected))?.booleanValue == true
        else { return false }

        let launchedAtLogin = event.eventID == kAEOpenApplication &&
            event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        return !launchedAtLogin
    }

    public static func shouldRegisterInitially(wantsEnabled: Bool, attempted: Bool, status: LoginItemState, installed: Bool) -> Bool {
        installed && wantsEnabled && !attempted && (status == .notRegistered || status == .notFound)
    }

    public static func isInstalled(_ appURL: URL, userHome: URL, isDevelopmentBuild: Bool = false) -> Bool {
        guard !isDevelopmentBuild else { return false }
        let parent = appURL.standardizedFileURL.deletingLastPathComponent().path
        return parent == "/Applications" || parent == userHome.appendingPathComponent("Applications").path
    }
}
