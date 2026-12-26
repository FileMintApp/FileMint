import Foundation

public enum FileTool: String, Codable, CaseIterable, Sendable {
    case copyNames, copyPaths, copyContents, scanQRCode, move, permanentDelete, airDrop, desktopAlias, batchRename, fileInfo, defaultApplication, fileVisibility, finderPathBar

    public var title: FileMintTextKey {
        switch self {
        case .copyNames: .copyItemNames
        case .copyPaths: .copyItemPaths
        case .copyContents: .copyFileContents
        case .scanQRCode: .scanQRCode
        case .move: .moveItems
        case .permanentDelete: .permanentDelete
        case .airDrop: .airDrop
        case .desktopAlias: .sendAliasToDesktop
        case .batchRename: .batchRename
        case .fileInfo: .fileInfo
        case .defaultApplication: .changeDefaultApplication
        case .fileVisibility: .fileVisibility
        case .finderPathBar: .finderPathBar
        }
    }
}

public enum DeleteConfirmation: String, Codable, CaseIterable, Sendable {
    case required, silent

    public static func isRequired(captured: Self, current: Self) -> Bool {
        captured == .required || current == .required
    }
}

public enum FilePathCopyFormat: String, Codable, CaseIterable, Sendable {
    case fullPath, terminalArguments, fileURL

    public var title: FileMintTextKey {
        switch self {
        case .fullPath: .copyFullPath
        case .terminalArguments: .copyTerminalArguments
        case .fileURL: .copyFileURL
        }
    }

    public var hint: FileMintTextKey {
        switch self {
        case .fullPath: .copyFullPathHint
        case .terminalArguments: .copyTerminalArgumentsHint
        case .fileURL: .copyFileURLHint
        }
    }

    fileprivate func text(for urls: [URL]) -> String {
        switch self {
        case .fullPath:
            return urls.map(\.path).joined(separator: "\n")
        case .fileURL:
            return urls.map { URL(fileURLWithPath: $0.path, isDirectory: $0.hasDirectoryPath).absoluteString }
                .joined(separator: "\n")
        case .terminalArguments:
            return urls.map { Self.terminalArgument($0.path) }.joined(separator: " ")
        }
    }

    // zsh and bash ANSI-C quotes keep each path one argument, even for file
    // names containing apostrophes, literal escape sequences or line breaks.
    private static func terminalArgument(_ path: String) -> String {
        var result = "$'"
        for scalar in path.unicodeScalars {
            switch scalar {
            // Interactive Bash 3.2 can expand ! after a backslash-quoted apostrophe.
            case "'": result += "\\x27"
            case "!": result += "\\x21"
            case "\\": result += "\\\\"
            case "\n": result += "\\n"
            case "\r": result += "\\r"
            case "\t": result += "\\t"
            default:
                switch scalar.properties.generalCategory {
                case .control, .lineSeparator, .paragraphSeparator:
                    for byte in scalar.utf8 { result += String(format: "\\x%02x", Int(byte)) }
                default: result.unicodeScalars.append(scalar)
                }
            }
        }
        return result + "'"
    }
}

public struct FileToolsPreferences: Codable, Equatable, Sendable {
    public var isEnabled = false
    public var copyNames = true
    public var copyPaths = true
    public var copyPathFormat = FilePathCopyFormat.fullPath
    public var copyContents = false
    public var scanQRCode = false
    public var move = true
    public var permanentDelete = false
    public var airDrop = false
    public var desktopAlias = false
    public var batchRename = false
    public var fileInfo = false
    public var defaultApplication = false
    public var fileVisibility = false
    public var finderPathBar = false
    public var mainMenuTools: Set<FileTool> = []
    public var moveHereInMainMenu = true
    public var deleteConfirmation: DeleteConfirmation = .required

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case isEnabled, copyNames, copyPaths, copyContents, scanQRCode, move, permanentDelete, airDrop, desktopAlias, batchRename, fileInfo
        case mainMenuTools, moveHereInMainMenu, deleteConfirmation, fileVisibility, finderPathBar, defaultApplication, copyPathFormat
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = (try? values.decode(Bool.self, forKey: .isEnabled)) ?? false
        copyNames = (try? values.decode(Bool.self, forKey: .copyNames)) ?? true
        copyPaths = (try? values.decode(Bool.self, forKey: .copyPaths)) ?? true
        copyPathFormat = (try? values.decode(FilePathCopyFormat.self, forKey: .copyPathFormat)) ?? .fullPath
        copyContents = (try? values.decode(Bool.self, forKey: .copyContents)) ?? false
        scanQRCode = (try? values.decode(Bool.self, forKey: .scanQRCode)) ?? false
        move = (try? values.decode(Bool.self, forKey: .move)) ?? true
        permanentDelete = (try? values.decode(Bool.self, forKey: .permanentDelete)) ?? false
        airDrop = (try? values.decode(Bool.self, forKey: .airDrop)) ?? false
        desktopAlias = (try? values.decode(Bool.self, forKey: .desktopAlias)) ?? false
        batchRename = (try? values.decode(Bool.self, forKey: .batchRename)) ?? false
        fileInfo = (try? values.decode(Bool.self, forKey: .fileInfo)) ?? false
        defaultApplication = (try? values.decode(Bool.self, forKey: .defaultApplication)) ?? false
        fileVisibility = (try? values.decode(Bool.self, forKey: .fileVisibility)) ?? false
        finderPathBar = (try? values.decode(Bool.self, forKey: .finderPathBar)) ?? false
        mainMenuTools = (try? values.decode(Set<FileTool>.self, forKey: .mainMenuTools)) ?? []
        moveHereInMainMenu = (try? values.decode(Bool.self, forKey: .moveHereInMainMenu)) ?? true
        deleteConfirmation = (try? values.decode(DeleteConfirmation.self, forKey: .deleteConfirmation)) ?? .required
    }

    public func allows(_ tool: FileTool) -> Bool { isEnabled && isToolEnabled(tool) }

    public mutating func setEnabled(_ enabled: Bool, for tool: FileTool) {
        switch tool {
        case .copyNames: copyNames = enabled
        case .copyPaths: copyPaths = enabled
        case .copyContents: copyContents = enabled
        case .scanQRCode: scanQRCode = enabled
        case .move: move = enabled
        case .permanentDelete: permanentDelete = enabled
        case .airDrop: airDrop = enabled
        case .desktopAlias: desktopAlias = enabled
        case .batchRename: batchRename = enabled
        case .fileInfo: fileInfo = enabled
        case .defaultApplication: defaultApplication = enabled
        case .fileVisibility: fileVisibility = enabled
        case .finderPathBar: finderPathBar = enabled
        }
    }

    public func isToolEnabled(_ tool: FileTool) -> Bool {
        switch tool {
        case .copyNames: return copyNames
        case .copyPaths: return copyPaths
        case .copyContents: return copyContents
        case .scanQRCode: return scanQRCode
        case .move: return move
        case .permanentDelete: return permanentDelete
        case .airDrop: return airDrop
        case .desktopAlias: return desktopAlias
        case .batchRename: return batchRename
        case .fileInfo: return fileInfo
        case .defaultApplication: return defaultApplication
        case .fileVisibility: return fileVisibility
        case .finderPathBar: return finderPathBar
        }
    }
}

public enum FileToolTarget: Equatable, Sendable {
    case selection([URL])
    case directory(URL)
}

public enum FileToolsPolicy {
    public static func menuActions(directory: URL, selection: [URL], isItemMenu: Bool, isContainer: Bool,
                                   preferences: FileMintPreferences) -> [FileMenuAction] {
        let toolTarget = target(directory: directory, selection: selection, isItemMenu: isItemMenu, isContainer: isContainer)
        var actions = toolTarget.map { target in
            availableTools(target: target, preferences: preferences).map {
                FileMenuAction(directory: directory, tool: $0, target: target)
            }
        } ?? []
        if (isItemMenu || isContainer), allowsHiddenFilesToggle(in: directory, preferences: preferences) {
            actions.append(FileMenuAction(directory: directory, tool: .fileVisibility, target: .directory(directory)))
        }
        if preferences.fileTools.allows(.finderPathBar), let toolTarget,
           let folder = pathBarFolder(directory: directory, target: toolTarget),
           allowsFinderPathBarToggle(in: folder, preferences: preferences) {
            actions.append(FileMenuAction(directory: folder, tool: .finderPathBar, target: .directory(folder)))
        }
        return actions
    }

    public static func allowsHiddenFilesToggle(in directory: URL, preferences: FileMintPreferences) -> Bool {
        preferences.fileTools.allows(.fileVisibility)
            && (directory.host == nil || directory.host == "" || directory.host == "localhost")
            && FolderScope.contains(directory, in: preferences.finderFolderURLs)
    }

    public static func allowsFinderPathBarToggle(in directory: URL, preferences: FileMintPreferences) -> Bool {
        preferences.fileTools.allows(.finderPathBar)
            && pathBarPath(directory.absoluteString) != nil
            && FolderScope.contains(directory, in: preferences.finderFolderURLs)
    }

    /// Finder can report the selected folder itself as the menu destination.
    /// The native path bar belongs to the window containing that selection.
    private static func pathBarFolder(directory: URL, target: FileToolTarget) -> URL? {
        switch target {
        case .directory(let folder): return folder
        case .selection(let items):
            guard let first = items.first, let callback = pathBarPath(directory.absoluteString) else { return nil }
            let parent = first.deletingLastPathComponent()
            let parentPath = parent.path
            var matches = callback == parentPath
            for item in items {
                guard let path = pathBarPath(item.absoluteString), path != "/",
                      item.deletingLastPathComponent().path == parentPath else { return nil }
                if callback == path { matches = true }
            }
            return matches ? parent : nil
        }
    }

    public static func finderPathBarTarget(_ finderURL: String, matches directory: URL) -> Bool {
        guard let path = pathBarPath(finderURL) else { return false }
        return path == pathBarPath(directory.absoluteString)
    }

    /// Compare local file URLs lexically. Checking the entire
    /// envelope rejects credentials, remote hosts, queries and silent URL repairs.
    private static func pathBarPath(_ raw: String) -> String? {
        guard raw.utf8.count <= 16_384, let parts = URLComponents(string: raw) else { return nil }
        let encoded = parts.percentEncodedPath
        guard raw == "file://" + encoded || raw == "file://localhost" + encoded || raw == "file:" + encoded,
              encoded.hasPrefix("/"), !encoded.lowercased().contains("%2f"),
              let path = encoded.removingPercentEncoding, !path.utf8.contains(0),
              !path.contains("//"), !path.hasPrefix("/.file/"),
              !path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." }) else { return nil }
        return path != "/" && path.hasSuffix("/") ? String(path.dropLast()) : path
    }

    public static func target(directory: URL, selection: [URL], isItemMenu: Bool,
                              isContainer: Bool) -> FileToolTarget? {
        if isContainer { return .directory(directory) }
        guard isItemMenu, !selection.isEmpty else { return nil }
        return .selection(selection)
    }

    public static func availableTools(target: FileToolTarget,
                                      preferences: FileMintPreferences) -> [FileTool] {
        switch target {
        case .selection(let selection):
            return availableTools(selection: selection, isItemMenu: true, preferences: preferences)
        case .directory(let directory):
            guard OpenWithPolicy.isLocalFileURL(directory),
                  FolderScope.contains(directory, in: preferences.finderFolderURLs),
                  preferences.fileTools.allows(.copyPaths) else { return [] }
            return [.copyPaths]
        }
    }

    public static func availableTools(selection: [URL], isItemMenu: Bool,
                                      preferences: FileMintPreferences) -> [FileTool] {
        guard isItemMenu, !selection.isEmpty,
              selection.allSatisfy({ OpenWithPolicy.isLocalFileURL($0) && FolderScope.contains($0, in: preferences.finderFolderURLs) })
        else { return [] }
        return FileTool.allCases.filter {
            $0 != .fileVisibility && $0 != .finderPathBar && preferences.fileTools.allows($0)
                && ($0 != .batchRename || canBatchRename(selection))
                && ($0 != .fileInfo || FileDigestService.supportsMenuSelection(selection))
                && ($0 != .defaultApplication || DefaultApplicationSelection.supportsMenuSelection(selection))
                && ($0 != .copyContents || FileContentCopyPolicy.supportsMenuSelection(selection))
                && ($0 != .scanQRCode || QRCodeScanPolicy.supportsMenuSelection(selection))
        }
    }

    /// Finder menu construction performs only bounded URL checks. Actual item
    /// identities, kinds and filesystem capabilities are checked after the click.
    public static func canBatchRename(_ selection: [URL]) -> Bool {
        guard (2...BatchRenameRuleEngine.maximumRowCount).contains(selection.count),
              selection.allSatisfy({ $0.isFileURL && ($0.host == nil || $0.host == "" || $0.host == "localhost") })
        else { return false }
        let normalized = selection.map(\.standardizedFileURL)
        let paths = normalized.map(\.path)
        guard Set(paths).count == paths.count, let first = normalized.first else { return false }
        let parent = first.deletingLastPathComponent().path
        return normalized.allSatisfy { $0.path != "/" && $0.deletingLastPathComponent().path == parent }
    }

    public static func clipboardText(for tool: FileTool, selection: [URL],
                                     pathFormat: FilePathCopyFormat = .fullPath) -> String? {
        switch tool {
        case .copyNames: selection.map(\.lastPathComponent).joined(separator: "\n")
        case .copyPaths: pathFormat.text(for: selection)
        default: nil
        }
    }

    public static func clipboardText(for tool: FileTool, target: FileToolTarget,
                                     pathFormat: FilePathCopyFormat = .fullPath) -> String? {
        switch target {
        case .selection(let selection):
            return clipboardText(for: tool, selection: selection, pathFormat: pathFormat)
        case .directory(let directory):
            return tool == .copyPaths ? pathFormat.text(for: [directory]) : nil
        }
    }
}

/// One partition drives the native menu, including the conditional move destination.
public struct FileToolsMenuLayout: Equatable, Sendable {
    public let main: [FileTool]
    public let submenu: [FileTool]
    public let moveHereInMain: Bool
    public let moveHereInSubmenu: Bool
    public var showsSubmenu: Bool { !submenu.isEmpty || moveHereInSubmenu }

    public init(tools: [FileTool], hasMoveDestination: Bool, preferences: FileToolsPreferences) {
        let enabled = tools.filter { preferences.allows($0) }
        main = enabled.filter { preferences.mainMenuTools.contains($0) }
        submenu = enabled.filter { !preferences.mainMenuTools.contains($0) }
        let moveHere = hasMoveDestination && preferences.allows(.move)
        moveHereInMain = moveHere && preferences.moveHereInMainMenu
        moveHereInSubmenu = moveHere && !preferences.moveHereInMainMenu
    }
}
