import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    case system = "system"
    case english = "en"
    case chinese = "zh-Hans"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system:
            return "Follow System"
        case .english:
            return "English"
        case .chinese:
            return "中文"
        }
    }
    public func resolved(preferredLanguages: [String]? = nil) -> AppLanguage {
        guard self == .system else { return self }
        for language in preferredLanguages ?? Locale.preferredLanguages {
            let prefix = language.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first
            if prefix == "zh" { return .chinese }
            if prefix == "en" { return .english }
        }
        return .english
    }

}

public enum FileMintTextKey: String, CaseIterable, Sendable {
    case pasteImageFile, clipboardImageHint, clipboardImageUnsupported, clipboardImageTooLarge, clipboardImageFailed
    case newFileFromClipboard, clipboardTextUnsupported, clipboardTextTooLarge
    case imagePreview, imageFileName, clipboardJPEGHint, clipboardJPEGFailed
    case defaultFileName, defaultTemplate, makeDefaultTemplate, selectedTemplate, noTemplate
    case importDocumentTemplate, documentTemplate, documentTemplateHint, documentUnsupported, builtInDocumentUnavailable
    case documentTooLarge, documentInvalid, documentUnavailable, documentImportFailed, documentDraftEdited
    case followSystem
    case appearance, theme, lightAppearance, darkAppearance
    case accentColor, mintAccent, blueAccent, purpleAccent, amberAccent
    case tealAccent, indigoAccent, mossAccent, coralAccent, roseAccent, slateAccent
    case customAccent, chooseAccentColor, accentHexCode, applyAccentColor
    case finderMenuIconStyle, coloredMenuIcons, systemMonochromeMenuIcons, finderMenuIconStyleHint
    case launchAtLogin, launchAtLoginHint
    case showMenuBar
    case automaticallyCheckForUpdates
    case automaticUpdateHint
    case viewUpdate
    case loginNeedsApproval
    case loginInstallFirst
    case loginRegistrationFailed
    case loginRemovalFailed, loginDevelopmentBuild
    case openLoginSettings
    case retry
    case folderAccessSaved
    case fileAccess, fileAccessHint, directoryWriteAccess, directoryWriteAuthorizationHint
    case diskRootAccess, diskRootAccessHint, authorizeDiskRoot, diskRootAuthorized, diskRootSelectionRequired
    case authorizeOtherDirectory, removeDirectoryAccess, directoryAccessRemovalHint
    case noDirectoryWriteAccess, legacyDirectoryAccess, directoryAccessLoadFailed, directoryAccessChangeFailed
    case importSettings

    case settingsLabel
    case basicSettings
    case extensions
    case fileTools
    case fileToolsHint
    case resourceTools
    case fileDrawer, fileDrawerHint, openFileDrawer
    case favoriteLocations
    case resourceToolsHint
    case openWithApps, openWithAppsHint, openWithAppName, addApplication, openWithEmptyTitle
    case openWithEmptyHint, openWithMenuHint, openWithSubmenu, openWithChooseHint, openWithRemove
    case terminalFollowApp, terminalNewTab, terminalNewWindow, terminalOpenMode
    case openWithMore, openWithRepair
    case openWithInvalidApp, openWithUnavailableApp, openWithChanged, openWithMissingSelection, openWithFailed
    case openWithMissingDirectory, openWithUnsupportedTerminal, openWithServiceUnavailable
    case openWithUnavailable, openWithConfiguredApps, openWithReorderHint
    case openWithAuthorizeFolder, openWithFolderAccessHint, openWithFolderSettings, openWithFolderAccessFailed
    case enableFileTools
    case fileToolsOffHint
    case fileToolsActions
    case fileToolsActionsHint
    case toolMenuPosition
    case toolSubmenu
    case toolMainMenu
    case moveHereMenuPosition
    case copyNamesSettingsHint
    case copyPathsSettingsHint
    case copyPathFormat, copyFullPath, copyTerminalArguments, copyFileURL
    case copyFullPathHint, copyTerminalArgumentsHint, copyFileURLHint
    case copyContentsSettingsHint
    case scanQRCode, scanQRCodeHint
    case moveSettingsHint
    case deleteSettingsHint
    case showInMainMenu
    case moveHereInMainMenu
    case permanentDelete
    case deleteConfirmation
    case deleteRequireConfirmation
    case deleteSilently
    case permanentDeleteHint
    case deleteConfirmTitle
    case deleteConfirmMessage
    case deleteFailedCount
    case airDrop
    case sendAliasToDesktop
    case desktopAliasHint
    case batchRename, batchRenameHint, batchRenameSelectionLimit, batchRenameTicketLimit
    case fileInfo, fileInfoHint
    case changeDefaultApplication, changeDefaultApplicationHint, defaultApplicationInvalidSelection
    case batchRenameChangedSelection, batchRenameUnsupportedSelection, batchRenameUnavailableSelection
    case desktopAliasFailedCount
    case desktopAliasAuthorize
    case airDropHint
    case airDropUnavailable
    case fileOperationFailed
    case fileOperationRecoveryPath
    case preferencesRecoveryRequired
    case fileOperationAuthorize
    case copyItemNames
    case copyItemPaths
    case copyFileContents
    case copyItemsHint
    case fileToolsErrorTitle
    case clipboardWriteFailed
    case moveItems
    case moveItemsHint
    case moveSelectedHere
    case moveSelectedHereCount
    case moveFailed
    case moveInvalidSelection
    case moveSourceChanged
    case moveCopiedSourceRetained, moveRetryDestination, moveRestoreBlocked, moveSourceRestored
    case moveInvalidDestination
    case moveDestinationExists
    case moveStaleRequest
    case moveDisabled
    case moveAuthorizeFolder
    case moveChooseExactFolder
    case creationSettings
    case templatesAndTypes
    case finderAndFolders
    case fileVisibility, fileVisibilityHint, hiddenFilesPermission, hiddenFilesUnavailable
    case finderPathBar, finderPathBarHint, pathBarPermission, pathBarRetry, pathBarStale, pathBarUnavailable, pathBarUnconfirmed
    case accessibilitySettingsPath, deviceControlSettingsPath, openSystemSettings
    case generalSettingsHint
    case creationSettingsHint
    case finderFoldersHint
    case interfaceLanguage
    case startupAndAccess
    case viewUpdateSettings
    case quickCreation
    case newFileMenuPosition, newFileMenuPositionHint
    case quickCollisionHint
    case afterCreationHint
    case manageTemplates
    case finderExtension
    case menuFolders
    case showFinderMenusOnExternalDisks
    case finderExternalDisksHint
    case enabledTypes
    case templateReorderHint

    case general
    case integrations
    case shortcuts
    case launchers
    case launcherSettingsHint
    case fileTypes
    case folders
    case about
    case aboutFileMint
    case version
    case copyright
    case developers
    case specialThanks
    case signingThanks
    case projectPage
    case privacyPolicy
    case license
    case updates
    case checkForUpdates
    case downloadUpdate
    case openInstaller
    case releaseNotes
    case updateSummary, updateSummaryUnavailable, userGuide, onlineGuideHint
    case availableVersion
    case updateIdle
    case updateChecking
    case updateCurrent
    case updateAvailable
    case updateDownloading
    case updateVerifying
    case updateInstalling
    case updateFinishWork
    case updateRestartNow
    case updateInstallFailed
    case updateReady
    case updateInstallHint
    case updateSaveHint
    case updateInstallerAuthorizationFailed
    case updateNetworkFailed
    case updateChecksumFailed
    case updateMissingAssets
    case updateInvalidRelease
    case updateNoRelease
    case updateRateLimited
    case updateDownloadFailed
    case updateOpenFailed
    case addType
    case editType
    case remove
    case displayName
    case extensionLabel
    case save
    case paste
    case noClipboardText
    case contentHint
    case creating
    case authorizeFolderHint
    case authorizationTitle, authorizeAccess, authorizeNamedFile, authorizeNamedFolder, authorizeNamedItem, authorizeSelectedFolders
    case folderHint
    case authorize
    case ready
    case needsAccess
    case productTagline
    case productDetail
    case finderSetup
    case finderSettingsPathModern
    case finderSettingsPathLegacy
    case fileTypeHint
    case customTypeHint
    case restoreConfirm
    case duplicateType
    case emptyTypeName
    case deleteTypeConfirm
    case noCustomSelection
    case newFileShortcut
    case sourceAvailable
    case viewHelp
    case restore

    case status
    case locations
    case templates
    case behavior
    case finder
    case integration
    case finderSyncExtension
    case openExtensionSettings
    case permissionSetup
    case activeMenu
    case lastError
    case addFolder
    case resetBuiltIns
    case moveUp
    case moveDown
    case language
    case naming
    case whenFileExists
    case autoIncrement
    case fail
    case afterCreation
    case revealCreatedFile
    case favoritesFirst
    case openFileMint
    case quitFileMint
    case createNewFileTooltip
    case noTemplatesEnabled
    case newFile
    case customNewFile
    case customPanelSubtitle
    case fileName
    case saveLocation
    case chooseOtherFolder
    case fileFormat
    case initialContent
    case formatHint
    case placeholderHint
    case create
    case cancel
    case replace
    case replaceExistingFileTitle
    case replaceExistingFileMessage
    case invalidFileExtension
    case createFileErrorTitle
}

public enum FileMintStrings {
    private static let focused: [FileMintTextKey: (String, String)] = [
        .appearance: ("Appearance", "外观"),
        .theme: ("Appearance Mode", "外观模式"),
        .lightAppearance: ("Light", "浅色"),
        .darkAppearance: ("Dark", "深色"),
        .accentColor: ("Accent Color", "主题色"),
        .mintAccent: ("Mint", "薄荷绿"),
        .blueAccent: ("Ocean Blue", "海蓝"),
        .purpleAccent: ("Soft Purple", "柔紫"),
        .amberAccent: ("Amber", "琥珀"),
        .tealAccent: ("Teal", "青绿"),
        .indigoAccent: ("Indigo", "靛蓝"),
        .mossAccent: ("Moss", "苔绿"),
        .coralAccent: ("Coral", "珊瑚"),
        .roseAccent: ("Rose", "玫瑰"),
        .slateAccent: ("Slate", "石板灰"),
        .customAccent: ("Custom", "自定义"),
        .chooseAccentColor: ("Choose Color…", "自定义颜色…"),
        .accentHexCode: ("Hex color", "十六进制颜色"),
        .applyAccentColor: ("Apply", "应用"),
        .finderMenuIconStyle: ("Finder menu icons", "Finder 菜单图标"),
        .coloredMenuIcons: ("Colored", "彩色"),
        .systemMonochromeMenuIcons: ("System Monochrome", "系统单色"),
        .finderMenuIconStyleHint: ("System Monochrome follows Finder’s appearance; saved colors return in Colored. App icons keep their original appearance.", "系统单色跟随 Finder 外观；切回彩色恢复已保存的配色。App 图标保留原样。"),
        .pasteImageFile: ("Paste Image as File…", "图片粘贴为文件…"),
        .newFileFromClipboard: ("New File from Clipboard…", "从剪贴板新建…"),
        .clipboardTextUnsupported: ("Copy one text item, then try again. Copied files and images are not text drafts.", "请先拷贝一段文本再试。文件和图片不会转成文本草稿。"),
        .clipboardTextTooLarge: ("Use text up to 8 MB in UTF-8.", "文本的 UTF-8 大小不能超过 8 MB。"),
        .clipboardImageHint: ("PNG keeps transparency. Duplicate names are numbered.", "PNG 保留透明区域。同名时自动编号。"),
        .clipboardJPEGHint: ("JPEG fills transparent areas with white. Duplicate names are numbered.", "JPEG 将透明区域填充为白色。同名时自动编号。"),
        .clipboardJPEGFailed: ("Couldn’t create the JPEG. Try again or choose PNG.", "无法生成 JPEG。请重试或改用 PNG。"),
        .clipboardImageUnsupported: ("Copy one screenshot or image, then try again. File references and animated images are not supported.", "请先拷贝一张截图或图片，再试一次。暂不支持文件引用或动画图片。"),
        .clipboardImageTooLarge: ("Use an image up to 16 million pixels, 16,384 pixels per side and 64 MB.", "请选择不超过 1600 万像素、单边 16384 像素、64 MB 的图片。"),
        .clipboardImageFailed: ("The image could not be converted to PNG. Copy it again and retry.", "图片无法转换为 PNG，请重新拷贝后再试。"),
        .imagePreview: ("Image Preview", "图片预览"),
        .imageFileName: ("Image.png", "图片.png"),
        .defaultFileName: ("Default File Name", "默认文件名"),
        .defaultTemplate: ("Default", "默认"),
        .makeDefaultTemplate: ("Make Default", "设为默认"),
        .selectedTemplate: ("Template: %@", "模板：%@"),
        .noTemplate: ("Plain text", "纯文本"),
        .importDocumentTemplate: ("Import Document Template…", "导入文档模板…"),
        .documentTemplate: ("Document Template", "文档模板"),
        .documentTemplateHint: ("Creates an independent copy with the template’s original content and formatting.", "创建独立副本，保留模板原有的内容和排版。"),
        .documentUnsupported: ("Choose a downloaded DOCX or XLSX document. Links, folders and macro-enabled formats are not supported.", "请选择已下载的 DOCX 或 XLSX 文档。暂不支持链接、文件夹或启用宏的格式。"),
        .documentTooLarge: ("Use a document up to 64 MB, with at most 4,096 package items and 128 MB expanded content.", "请选择不超过 64 MB、内部项目不超过 4096 个、展开后不超过 128 MB 的文档。"),
        .documentInvalid: ("The document is damaged or its format is unsupported. Save a fresh DOCX or XLSX in your office app, then import it again.", "文档已损坏或格式不受支持。请用办公软件重新保存为 DOCX 或 XLSX，再导入。"),
        .documentUnavailable: ("The saved template is missing or damaged. Remove this template and import the original document again.", "保存的模板已丢失或损坏。请移除此模板，并重新导入原文档。"),
        .builtInDocumentUnavailable: ("The built-in template is unavailable. Restore built-in templates, or reinstall FileMint if the problem continues.", "内置模板不可用。请恢复内置模板；若问题仍然存在，请重新安装 FileMint。"),
        .documentImportFailed: ("The document template could not be saved. Check file access and available disk space, then retry.", "文档模板无法保存。请检查文件访问权限和剩余磁盘空间后重试。"),
        .documentDraftEdited: ("Save or cancel the text you entered before switching to a document template.", "请先保存或取消已输入的文本，再切换到文档模板。"),
        .settingsLabel: ("Settings", "设置"),
        .basicSettings: ("Basics", "基础设置"),
        .extensions: ("Extensions", "扩展功能"),
        .fileTools: ("File & Folder Tools", "文件（夹）工具"),
        .fileToolsHint: ("Choose the tools you need in Finder’s context menu.", "选择需要的工具，让 Finder 右键菜单更顺手。"),
        .resourceTools: ("Resource Tools", "资源工具"),
        .fileDrawer: ("File Drawer", "文件抽屉"),
        .openFileDrawer: ("Open File Drawer", "打开文件抽屉"),
        .fileDrawerHint: ("Browse a folder, work with files and preview a selection at the edge of your screen.", "在屏幕边缘浏览文件夹、操作文件和预览所选项目。"),
        .favoriteLocations: ("Favorite Locations", "常用文件（夹）"),
        .resourceToolsHint: ("Convert, resize and process local images.", "转换格式、调整尺寸，处理本地图片。"),
        .openWithApps: ("Open with App", "使用 App 打开"),
        .terminalFollowApp: ("Follow App", "跟随终端"),
        .terminalNewTab: ("New Tab", "新标签页"),
        .terminalNewWindow: ("New Window", "新窗口"),
        .terminalOpenMode: ("Open folders in", "打开目录时"),
        .openWithMore: ("More actions", "更多操作"),
        .openWithRepair: ("Choose App Again…", "重新选择 App…"),
        .openWithAppsHint: ("Open selected files with an app, or open the current folder from its background menu.", "选中文件时使用 App 打开文件；在文件夹空白处打开当前目录。"),
        .openWithAppName: ("Open with %@", "使用「%@」打开"),
        .addApplication: ("Add App", "添加 App"),
        .openWithConfiguredApps: ("Applications", "应用列表"),
        .openWithEmptyTitle: ("Keep your favorite apps close", "添加常用 App"),
        .openWithEmptyHint: ("Add an app to open selected items or the current folder from Finder.", "添加 App 后，可从 Finder 右键菜单打开选中项或当前文件夹。"),
        .openWithMenuHint: ("Submenu entries appear under Open with App. If none remain, the group is hidden.", "二级菜单收纳在「使用 App 打开」中；没有二级项目时，自动隐藏分组入口。"),
        .openWithSubmenu: ("Submenu", "二级菜单"),
        .openWithChooseHint: ("Choose apps to add to Finder’s context menu.", "选择要添加到 Finder 右键菜单的应用程序。"),
        .openWithRemove: ("Remove %@", "移除 %@"),
        .openWithInvalidApp: ("Choose a valid macOS application (.app).", "请选择有效的 macOS 应用程序（.app）。"),
        .openWithUnavailableApp: ("This app is unavailable. Add it again in Open with App settings to update its location or access.", "此 App 已不可用。请在「使用 App 打开」中重新添加，更新位置或访问权限。"),
        .openWithChanged: ("The app or folder settings changed. Select the items and open the Finder menu again.", "应用或文件夹设置已更改，请重新选中项目并打开 Finder 右键菜单。"),
        .openWithMissingSelection: ("Some selected items are no longer available. Select the files or folders again.", "部分所选项目已不可用，请重新选择文件或文件夹。"),
        .openWithMissingDirectory: ("This folder is unavailable. Open the Finder menu again.", "此目录已不可用，请重新打开 Finder 右键菜单。"),
        .openWithUnsupportedTerminal: ("This terminal version cannot use the selected opening mode.", "此终端版本暂不支持所选打开方式。"),
        .openWithServiceUnavailable: ("The terminal's folder service is unavailable. Re-add the app or check macOS Services settings.", "终端的文件夹服务不可用。请重新添加 App，或检查 macOS 的服务设置。"),
        .openWithFailed: ("The app could not open the selection. Check that it supports these files or folders and try again.", "无法使用此 App 打开所选项目。请确认它支持这些文件或文件夹后重试。"),
        .openWithUnavailable: ("Unavailable · add again to repair", "App 不可用 · 请重新添加"),
        .openWithReorderHint: ("Drag the handle to set app order in Finder. You can also use the arrow buttons.", "拖动把手调整 App 在 Finder 菜单中的顺序，也可使用上下按钮。"),
        .openWithAuthorizeFolder: ("Allow FileMint to access this folder so it can open it or its selected items with your app. This folder access will be remembered for future use.", "允许 FileMint 访问当前文件夹，以使用所选 App 打开目录或其中的项目。授权会被记住，后续会复用有效授权。"),
        .openWithFolderAccessHint: ("The first open may ask you to allow folder access. FileMint remembers it for later use, including after relaunch. File Access settings also let you authorize working folders ahead of time.", "首次打开时可能需要允许访问文件夹，FileMint 会记住授权，重启后也可复用。也可前往「文件访问」提前授权工作目录。"),
        .openWithFolderSettings: ("Folder Access Settings…", "设置文件夹访问权限…"),
        .openWithFolderAccessFailed: ("Folder access could not be restored or saved. Check folder permissions and available disk space, then try again.", "无法恢复或保存文件夹授权。请检查文件夹权限和剩余磁盘空间后重试。"),
        .newFileMenuPosition: ("New File menu location", "新建文件菜单位置"),
        .newFileMenuPositionHint: ("Keep creation actions under New File, or show them directly in Finder’s menu.", "可将各项新建文件操作收在「新建文件」中，或直接显示在 Finder 右键菜单。"),
        .enableFileTools: ("Enable File & Folder Tools", "启用文件（夹）工具"),
        .fileToolsOffHint: ("Turning this off hides the Finder menu and preserves your choices.", "关闭后隐藏右键菜单，并保留各项设置。"),
        .fileToolsActionsHint: ("Check to enable; choose where each tool appears.", "勾选启用；菜单位置可单独设置。"),
        .toolMenuPosition: ("Menu location", "菜单位置"),
        .toolSubmenu: ("Tools submenu", "工具子菜单"),
        .toolMainMenu: ("Main menu", "一级菜单"),
        .moveHereMenuPosition: ("“Move Here” menu location", "「移到此处」菜单位置"),
        .copyNamesSettingsHint: ("Includes extensions, one item per line.", "包含文件后缀，多选时每项一行。"),
        .copyPathsSettingsHint: ("Copy selected paths, or right-click empty space to copy the current folder’s path.", "拷贝所选项目的路径。在空白处右键可拷贝当前文件夹路径。"),
        .copyPathFormat: ("Path Format", "路径格式"),
        .copyFullPath: ("Full Path", "完整路径"),
        .copyTerminalArguments: ("Terminal Arguments", "终端参数"),
        .copyFileURL: ("File URL", "文件 URL"),
        .copyFullPathHint: ("One path per line, with spaces preserved.", "每行一个路径，保留空格。"),
        .copyTerminalArgumentsHint: ("Paste after a zsh or bash command. Each path is quoted separately.", "粘贴到 zsh 或 bash 命令后。每个路径单独加引号，路径之间用空格分隔。"),
        .copyFileURLHint: ("One file:// URL per line, with spaces encoded as %20.", "每行一个 file:// 地址，空格编码为 %20。"),
        .copyContentsSettingsHint: ("Copies one code/text file or RTF with basic text and styles. Advanced RTF content is unsupported. Up to 8 MiB.", "无需打开文件，完整拷贝单个代码、文本或含基础文字和样式的 RTF；不支持复杂 RTF 内容，上限 8 MiB。"),
        .moveSettingsHint: ("Select items, then right-click their destination. Across volumes, originals stay in the source volume’s Trash and use space until it is emptied.", "先选择项目，再右键目标文件夹。跨卷移动会把原件保留在源卷的废纸篓中，清空废纸篓后释放空间。"),
        .deleteSettingsHint: ("Bypasses Trash. Deletion cannot be undone.", "不经过废纸篓，删除后无法撤销。"),
        .showInMainMenu: ("Show in main menu", "显示在一级菜单"),
        .moveHereInMainMenu: ("Show “Move Selected Items Here” in main menu", "将「将所选项目移到此处」显示在一级菜单"),
        .permanentDelete: ("Delete Permanently", "彻底删除"),
        .deleteConfirmation: ("Before deleting", "删除方式"),
        .deleteRequireConfirmation: ("Require confirmation", "需要二次确认"),
        .deleteSilently: ("Delete silently", "直接静默删除"),
        .permanentDeleteHint: ("Bypasses Trash and cannot be undone. Silent mode skips confirmation; system permissions still apply.", "不经过废纸篓，删除后无法撤销。静默删除不再二次确认，系统授权仍可能出现。"),
        .deleteConfirmTitle: ("Permanently delete %d selected items?", "彻底删除所选的 %d 个项目？"),
        .deleteConfirmMessage: ("These files and folders will be deleted immediately, bypassing Trash. This cannot be undone.", "这些文件和文件夹将直接删除，不会放入废纸篓，且无法撤销。"),
        .deleteFailedCount: ("Deletion stopped. Deleted: %d. Not completed: %d. Check folder access and select the remaining items again.", "删除已停止。已删除 %d 个，未完成 %d 个。请检查文件夹权限，重新选择剩余项目后再试。"),
        .airDrop: ("AirDrop", "隔空投送"),
        .sendAliasToDesktop: ("Send Alias to Desktop", "发送替身到桌面"),
        .desktopAliasHint: ("Create Desktop shortcuts to the originals. Existing items are kept; duplicate names are numbered.", "在桌面创建指向原项目的替身，保留原文件，重名时自动编号。"),
        .batchRename: ("Batch Rename…", "批量重命名…"),
        .fileInfo: ("File Info…", "文件信息…"),
        .fileInfoHint: ("View information and calculate file checksums.", "查看信息并计算文件校验值。"),
        .changeDefaultApplication: ("Change Default App…", "更改默认应用…"),
        .changeDefaultApplicationHint: ("Choose the macOS default app for all files of the selected type.", "为所选类型的所有文件设置 macOS 默认打开应用。"),
        .defaultApplicationInvalidSelection: ("Select one file with a known type in Finder and try again.", "请在 Finder 中重新选择一个类型明确的普通文件。"),
        .batchRenameHint: ("Preview and rename 2–1,000 files or folders in the same folder. Extensions are preserved.", "预览并重命名同一文件夹中的 2–1,000 个文件或文件夹，保留扩展名。"),
        .batchRenameSelectionLimit: ("Select 2–1,000 distinct items in the same folder.", "请选择同一文件夹中的 2–1,000 个不同项目。"),
        .batchRenameTicketLimit: ("This selection is too large to open. Select fewer items and try again.", "所选项目的数据量过大，无法打开。请减少选择的项目后重试。"),
        .batchRenameChangedSelection: ("The selected items or their folder changed. Select the items again.", "所选项目或所在文件夹已变化，请重新选择。"),
        .batchRenameUnsupportedSelection: ("Choose ordinary files and folders. Links, aliases and packages cannot be renamed in a batch.", "请选择普通文件和文件夹。链接、替身和包不能参与批量重命名。"),
        .batchRenameUnavailableSelection: ("The selection could not be prepared. Check that all items and their folder are available and accessible.", "无法准备所选项目。请检查所有项目及所在文件夹是否可用，以及是否具有访问权限。"),
        .desktopAliasFailedCount: ("Alias creation stopped. Created: %d. Not completed: %d. Check the original items and folder access, then select the remaining items to try again.", "替身创建已停止。已创建 %d 个，未完成 %d 个。请检查原项目和文件夹权限，重新选择剩余项目后再试。"),
        .desktopAliasAuthorize: ("Choose Desktop to allow FileMint to create aliases there.", "请选择桌面文件夹，允许 FileMint 在其中创建替身。"),
        .airDropHint: ("Open the system AirDrop window for the selected files and folders.", "为选中的文件或文件夹打开系统隔空投送窗口。"),
        .airDropUnavailable: ("AirDrop cannot share these items right now. Check that AirDrop is available and the selected items are accessible.", "暂时无法隔空投送这些项目，请检查隔空投送是否可用，以及所选项目是否可访问。"),
        .fileOperationFailed: ("The operation could not be completed. Check the selected items, folder access and tool settings, then try again.", "操作未能完成。请检查所选项目、文件夹权限和功能开关后重试。"),
        .fileOperationRecoveryPath: ("A changed item was preserved at %@. Move it back manually.", "已将发生变化的项目保留在 %@，请手动移回。"),
        .preferencesRecoveryRequired: ("Saved settings could not be read. Finder actions are disabled. Import a valid settings file to recover; the original is preserved.", "无法读取已保存的设置，Finder 操作已停用。请导入有效的设置文件进行恢复；原文件已保留。"),
        .fileOperationAuthorize: ("Choose this exact folder to allow access to the selected items.", "请选择当前文件夹，以允许访问所选项目。"),
        .fileToolsActions: ("Menu actions", "菜单功能"),
        .copyItemNames: ("Copy File / Folder Names", "拷贝文件（夹）名称"),
        .copyItemPaths: ("Copy File / Folder Paths", "拷贝文件（夹）路径"),
        .copyFileContents: ("Copy File Contents", "拷贝文件内容"),
        .scanQRCode: ("Scan QR Code", "扫描二维码"),
        .scanQRCodeHint: ("Scan selected images locally and copy individual results. Links never open automatically.", "在本机识别所选图片中的二维码，可逐条拷贝结果，不会自动打开链接。"),
        .copyItemsHint: ("Names include extensions. Paths use the selected format. An empty tools menu is hidden.", "名称包含后缀，路径按所选格式拷贝。没有启用的子功能时隐藏工具菜单。"),
        .fileToolsErrorTitle: ("File & Folder Tools", "文件（夹）工具"),
        .clipboardWriteFailed: ("Could not write to the clipboard. Please try again.", "无法写入剪贴板，请重试。"),
        .moveItems: ("Move File / Folder", "移动文件（夹）"),
        .moveItemsHint: ("Choose items to move, then right-click the destination folder and choose Move Selected Items Here. A new selection replaces the previous one; pending items stay until moved.", "选择要移动的项目，再在目标位置右键选择“将所选项目移到此处”。新选择覆盖旧选择，待移动项目会一直保留。"),
        .moveSelectedHere: ("Move Selected Items Here", "将所选项目移到此处"),
        .moveSelectedHereCount: ("Move Selected Items Here (%d items)", "将所选项目移到此处（%d 项）"),
        .moveFailed: ("Move could not be completed", "未能完成移动"),
        .moveInvalidSelection: ("Select files or folders again. A selection cannot include a folder together with items inside it.", "请重新选择文件或文件夹，不能同时选择文件夹及其内部项目。"),
        .moveSourceChanged: ("A source item is missing or has been replaced. Select the items to move again.", "源项目已不存在或已被替换，请重新选择要移动的项目。"),
        .moveCopiedSourceRetained: ("The destination copy and the original have both been kept. Retry from the same destination after checking the files and the source volume’s Trash, or prepare a new selection.", "已保留目标副本和源项目。检查两份文件与源卷的废纸篓后，可在同一目标重试，也可重新选择项目。"),
        .moveRetryDestination: ("Finish the interrupted move by choosing Move Selected Items Here in %@.", "请在 %@ 选择「将所选项目移到此处」以处理上次中断的移动。"),
        .moveRestoreBlocked: ("The original is preserved at %@. Retry Move Selected Items Here in %@ to finish the move. To restore the original instead, free its original name first and then retry.", "原件已保留在 %@。在 %@ 再选一次「将所选项目移到此处」可继续移动。若要恢复原件，请先腾出原来的名称，再重试。"),
        .moveSourceRestored: ("The original was restored to its previous location. You can prepare a new selection or retry the move.", "原件已恢复到原位置。现在可以重新选择项目，也可以重试移动。"),
        .moveInvalidDestination: ("Choose a different folder. Items cannot be moved to their current folder or inside themselves.", "请选择其他文件夹，不能移动到原文件夹或项目自身内部。"),
        .moveDestinationExists: ("An item with the same name already exists. Nothing will be overwritten. Choose another destination or resolve the name conflict, then try again.", "目标位置已有同名项目，不会覆盖。请选择其他位置或处理同名项目后重试。"),
        .moveStaleRequest: ("The pending selection has changed. Reopen the destination context menu and try again.", "待移动项目已变化，请重新打开目标位置的右键菜单后重试。"),
        .moveDisabled: ("Enable Move File / Folder in File & Folder Tools, and check the configured folder scope.", "请启用文件（夹）工具中的移动功能，并检查菜单文件夹范围。"),
        .moveAuthorizeFolder: ("Allow access to this folder to move the selected items. Choose the indicated folder; your pending selection is kept if you close this dialog.", "移动所选项目需要访问此文件夹。请选择当前指定的文件夹；关闭此对话框会保留待移动项目。"),
        .moveChooseExactFolder: ("Please choose the indicated folder.", "请选择指定的文件夹。"),
        .creationSettings: ("Creation", "创建行为"),
        .templatesAndTypes: ("Templates & Types", "模板与类型"),
        .finderAndFolders: ("Finder & Folders", "Finder 与文件夹"),
        .fileVisibility: ("Toggle Hidden Files", "切换隐藏文件显示"),
        .finderPathBar: ("Show/Hide Path Bar", "显示/隐藏路径栏"),
        .finderPathBarHint: ("Right-click in Finder to toggle its path bar (⌥⌘P), except at the Desktop root. After granting Automation access to Finder, choose this command again.",
                             "在 Finder 窗口中右键切换原生路径栏（⌥⌘P），桌面根目录除外。首次允许自动化控制 Finder 后，请再选择一次此命令。"),
        .pathBarPermission: ("Allow FileMint to control Finder in System Settings → Privacy & Security → Automation, then choose the command again.",
                             "请在「系统设置 → 隐私与安全 → 自动化」中展开 FileMint，允许控制 Finder，然后重新选择此命令。"),
        .pathBarRetry: ("Finder access granted. Choose Show/Hide Path Bar again in the window you want to change.",
                        "已获授权。请在目标 Finder 窗口再次右键选择「显示/隐藏路径栏」。"),
        .pathBarStale: ("The window or settings changed. Choose the command again in the intended Finder folder.",
                        "窗口或设置已变化，请在目标 Finder 文件夹中重新选择此命令。"),
        .pathBarUnavailable: ("Open a folder in the front Finder window and try again.", "请在最前方的 Finder 窗口打开文件夹后重试。"),
        .pathBarUnconfirmed: ("Couldn’t verify the change. Check Show Path Bar in Finder’s View menu.",
                             "未能确认切换结果，请在 Finder 的「显示」菜单中查看路径栏状态。"),
        .fileVisibilityHint: ("Show or hide hidden files in Finder, just like pressing ⌘⇧. macOS asks for permission to send the shortcut on first use.", "和按下 ⌘⇧. 一样，可以切换 Finder 中隐藏文件的显示。首次使用需在 macOS 中允许发送快捷键。"),
        .hiddenFilesPermission: ("To let FileMint send ⌘⇧. to Finder, turn on FileMint in %@. Once the switch is on, quit and reopen FileMint, then choose this command again.", "要让 FileMint 向 Finder 发送 ⌘⇧.，请在「%@」中打开 FileMint 的开关。开关开启后，请退出并重新打开 FileMint，再选择此命令。"),
        .hiddenFilesUnavailable: ("Could not send the shortcut to Finder. Open Finder and try again, or press ⌘⇧. directly in Finder.", "无法向 Finder 发送快捷键。请打开 Finder 后重试，或直接在 Finder 中按 ⌘⇧.。"),
        .accessibilitySettingsPath: ("System Settings → Privacy & Security → Accessibility", "系统设置 → 隐私与安全性 → 辅助功能"),
        .deviceControlSettingsPath: ("System Settings → Privacy & Security → Device Control and Data Access", "系统设置 → 隐私与安全 → 设备控制和数据访问"),
        .openSystemSettings: ("Open System Settings…", "打开系统设置…"),
        .generalSettingsHint: ("Make FileMint fit the way you work.", "设置语言、启动方式与更新偏好。"),
        .creationSettingsHint: ("Choose what happens when you create a file.", "设置同名处理与创建完成后的行为。"),
        .finderFoldersHint: ("Manage the Finder extension and where its menus appear.", "管理 Finder 扩展和菜单显示范围。"),
        .interfaceLanguage: ("Interface language", "界面语言"),
        .startupAndAccess: ("Startup & menu bar", "启动与菜单栏"),
        .viewUpdateSettings: ("View version and updates…", "查看版本与更新…"),
        .quickCreation: ("Quick creation", "快速创建"),
        .quickCollisionHint: ("Applies to one-click creation from Finder. New File… asks before replacing an existing file.", "适用于 Finder 中的一键创建。“新建文件…”面板仍会在替换已有文件前询问。"),
        .afterCreationHint: ("Select the saved file in Finder after either creation method succeeds.", "任一创建方式成功后，在 Finder 中选中已保存的文件。"),
        .manageTemplates: ("Manage templates and file types…", "管理模板与文件类型…"),
        .finderExtension: ("Finder extension", "Finder 扩展"),
        .menuFolders: ("Menu locations", "菜单显示范围"),
        .showFinderMenusOnExternalDisks: ("Show Finder menus on external disks", "在外接磁盘显示右键菜单"),
        .finderExternalDisksHint: ("Menus appear on supported external disks when mounted. Finder may change their sidebar icons. FileMint asks for file access when needed.", "支持的外接磁盘挂载后会显示菜单。Finder 可能更改磁盘的侧栏图标。需要访问文件时，FileMint 会请求授权。"),
        .enabledTypes: ("enabled", "已启用"),
        .templateReorderHint: ("Drag the handle to reorder templates, or use Move Up and Move Down.", "拖动把手调整模板顺序，也可使用上移和下移。"),

        .followSystem: ("Follow System", "跟随系统"),
        .launchAtLogin: ("Launch at login", "开机自动启动"),
        .launchAtLoginHint: (
            "Start FileMint in the background at login. If turned off, open FileMint manually to use the global shortcuts for File Drawer and Quick Search.",
            "登录 macOS 时在后台启动 FileMint。关闭此项后，需先手动打开 FileMint，才能用全局快捷键唤起文件抽屉和快捷搜索。"
        ),
        .showMenuBar: ("Show in menu bar", "显示在菜单栏"),
        .automaticallyCheckForUpdates: ("Automatically check for updates", "自动检查更新"),
        .automaticUpdateHint: ("While FileMint is running, check for a new version at most once every 7 days. Download and install when you choose.", "FileMint 运行时，每 7 天最多检查一次新版本。下载和安装由你决定。"),
        .viewUpdate: ("View Update", "查看更新"),
        .loginNeedsApproval: ("Allow FileMint in macOS Login Items to finish enabling startup.", "请在 macOS 登录项中允许 FileMint，完成开机启动设置。"),
        .loginInstallFirst: ("Move FileMint to Applications to enable launch at login.", "将 FileMint 移到“应用程序”后启用开机启动。"),
        .loginRegistrationFailed: ("Launch at login could not be enabled. Retry or check macOS Login Items.", "未能启用开机启动，可重试或检查 macOS 登录项设置。"),
        .loginRemovalFailed: ("Launch at login could not be disabled. Retry or check macOS Login Items.", "未能关闭开机启动，可重试或检查 macOS 登录项设置。"),
        .loginDevelopmentBuild: ("Development builds leave login items unchanged.", "开发版本会保留现有登录项设置。"),
        .openLoginSettings: ("Login Items Settings…", "打开登录项设置…"),
        .retry: ("Retry", "重试"),
        .folderAccessSaved: ("Folder access saved", "已保存此文件夹的授权"),
        .fileAccess: ("File Access", "文件访问"),
        .fileAccessHint: ("Authorize folders and manage saved access.", "管理文件夹的读写授权。"),
        .directoryWriteAccess: ("Saved Folder Access", "已保存的目录授权"),
        .directoryWriteAuthorizationHint: ("FileMint will remember read and write access to the selected folder and its subfolders.", "FileMint 会记住所选文件夹及其子文件夹的读写授权。"),
        .diskRootAccess: ("Disk Root Access", "磁盘根目录授权"),
        .diskRootAccessHint: ("FileMint can remember read and write access to the disk root (/) and its subfolders. Access is subject to macOS permissions.", "FileMint 可以记住磁盘根目录（/）及其子文件夹的读写授权。实际访问受 macOS 权限限制。"),
        .authorizeDiskRoot: ("Authorize Disk Root…", "授权根目录…"),
        .diskRootAuthorized: ("Disk Root Authorized", "根目录已授权"),
        .diskRootSelectionRequired: ("Select the disk root (/) in the folder picker.", "请在选择器中选择磁盘根目录（/）。"),
        .authorizeOtherDirectory: ("Authorize Other Folder…", "授权其他文件夹…"),
        .removeDirectoryAccess: ("Remove Access", "移除授权"),
        .directoryAccessRemovalHint: ("Removing a saved grant takes it out of use for future operations. Other grants and macOS permissions can still apply.", "移除后，后续操作会按其余授权重新判断访问权限。上级目录授权和 macOS 权限仍可能适用。"),
        .noDirectoryWriteAccess: ("No saved folder access.", "还没有保存的目录授权。"),
        .legacyDirectoryAccess: ("From Finder folder settings", "来自旧 Finder 文件夹设置"),
        .directoryAccessLoadFailed: ("Saved folder access could not be loaded.", "无法读取已保存的目录授权。"),
        .directoryAccessChangeFailed: ("Folder access could not be changed. The previous records were kept.", "无法更新目录授权，已保留原有记录。"),
        .importSettings: ("Import Settings…", "导入设置…"),

        .general: ("General", "通用"),
        .integrations: ("Shortcuts & Launchers", "快捷指令与启动器"),
        .shortcuts: ("Shortcuts", "快捷指令"),
        .launchers: ("Launchers", "启动器"),
        .launcherSettingsHint: ("Set a template and folder once. Enter a name, review, then create.", "配置好模板和位置，日常只填名称，确认后创建。"),
        .fileTypes: ("File Types", "文件类型"),
        .folders: ("Folders", "文件夹"),
        .about: ("About", "关于"),
        .aboutFileMint: ("About FileMint", "关于 FileMint"),
        .version: ("Version", "版本"),
        .copyright: ("Copyright", "版权"),
        .developers: ("Developers", "开发者"),
        .specialThanks: ("Special Thanks", "特别感谢"),
        .signingThanks: ("For helping with Developer ID signing and Apple notarization.", "感谢为 FileMint 的 Developer ID 签名与 Apple 公证提供帮助。"),
        .projectPage: ("Project", "项目主页"),
        .privacyPolicy: ("Privacy", "隐私说明"),
        .license: ("License", "使用许可"),
        .updates: ("Software Update", "软件更新"),
        .checkForUpdates: ("Check for Updates…", "检查更新…"),
        .downloadUpdate: ("Update and Restart", "更新并重启"),
        .openInstaller: ("Reopen Installer", "重新打开安装包"),
        .releaseNotes: ("Release Notes", "查看发布说明"),
        .updateSummary: ("What's in this update", "本次更新亮点"),
        .updateSummaryUnavailable: ("A summary isn't available in this language. See the full release notes for details.", "此版本暂未提供当前语言的更新摘要，可查看完整发布说明。"),
        .userGuide: ("User Guide", "使用指南"),
        .onlineGuideHint: ("Opens the online guide in your browser, with setup steps, feature instructions and troubleshooting.", "在浏览器中打开在线指南，查看首次设置、功能用法和常见问题。"),
        .availableVersion: ("Available version", "可用版本"),
        .updateIdle: ("Check for a new version now, or manage automatic checks in General. Downloads always require your confirmation.", "可立即检查新版本，或在“通用”中管理自动检查。下载始终需要你的确认。"),
        .updateChecking: ("Checking for updates…", "正在检查更新…"),
        .updateCurrent: ("You're up to date. No newer stable release is available.", "当前已是最新版本，暂无更新的正式版本。"),
        .updateAvailable: ("A new version is available. Download it when you're ready.", "发现新版本，可下载更新。"),
        .updateDownloading: ("Downloading the installer…", "正在下载安装包…"),
        .updateVerifying: ("Verifying the installer…", "正在校验安装包…"),
        .updateReady: ("Installer verified and opened. Finish installing in Finder.", "安装包已校验并打开，请在 Finder 中完成安装。"),
        .updateInstallHint: ("FileMint will download, verify, install the update and restart automatically. Finish creating or editing files first. macOS may request administrator authorization.", "FileMint 将下载、校验并安装更新，然后自动重启。请先完成文件创建或编辑。macOS 可能要求管理员授权。"),
        .updateInstalling: ("Installing the update and restarting…", "正在安装更新并重启…"),
        .updateFinishWork: ("Finish or cancel the open creation or editing window, then choose Update and Restart again.", "请先完成或取消打开的创建或编辑窗口，再选择更新并重启。"),
        .updateRestartNow: ("Restart to Finish Updating", "重启以完成更新"),
        .updateInstallFailed: ("The update could not be installed. Try again or download the installer from the release page.", "未能安装更新，请重试或从发布页面下载安装包。"),
        .updateSaveHint: ("Choose where to save the installer. It opens after the download is verified.", "请选择安装包的保存位置。下载并校验完成后会打开安装包。"),
        .updateInstallerAuthorizationFailed: ("macOS has not authorized this installer to run. Download again and confirm its location in the system save window.", "macOS 尚未允许此安装包运行。请重新下载，并在系统保存窗口中确认保存位置。"),
        .updateNetworkFailed: ("Could not connect to GitHub. Check your connection and retry, or visit the release page.", "无法连接 GitHub，请检查网络后重试，或前往发布页面。"),
        .updateChecksumFailed: ("Installer verification failed. Nothing was opened. Retry the download or visit the release page.", "安装包校验失败，未打开文件。请重新下载或前往发布页面。"),
        .updateMissingAssets: ("This release is missing a ready installer or checksum. Try again later or visit the release page.", "此版本尚无完整的安装包与校验文件，请稍后重试或前往发布页面。"),
        .updateInvalidRelease: ("The update response could not be verified. Retry or visit the release page.", "更新信息无法验证，请重试或前往发布页面。"),
        .updateNoRelease: ("No published release was found. Try again later or visit the release page.", "暂未找到已发布版本，请稍后重试或前往发布页面。"),
        .updateRateLimited: ("GitHub is limiting requests. Try again later or visit the release page.", "GitHub 暂时限制了请求频率，请稍后重试或前往发布页面。"),
        .updateDownloadFailed: ("Could not save the installer. Check available disk space and retry the download.", "无法保存安装包，请检查磁盘剩余空间后重新下载。"),
        .updateOpenFailed: ("The verified installer could not be opened. Try reopening it or visit the release page.", "已校验安装包，但未能打开。请重新打开或前往发布页面。"),
        .addType: ("New Text Template…", "新建文本模板…"),
        .editType: ("Edit…", "编辑…"),
        .remove: ("Remove", "移除"),
        .displayName: ("Name", "名称"),
        .extensionLabel: ("Extension", "后缀"),
        .save: ("Save", "保存"),
        .paste: ("Paste", "粘贴"),
        .noClipboardText: ("The clipboard does not contain text.", "剪贴板中没有文本内容。"),
        .contentHint: ("Optional. Paste or type text; it is saved exactly as entered.", "可选。粘贴或输入文本，内容会原样保存。"),
        .creating: ("Creating…", "正在创建…"),
        .authorizeFolderHint: ("Select this folder to let FileMint create files here.", "选择此文件夹，允许 FileMint 在这里创建文件。"),
        .authorizationTitle: ("Allow FileMint Access", "允许 FileMint 访问"),
        .authorizeAccess: ("Authorize", "授权"),
        .authorizeNamedFile: ("Allow FileMint to read the file “%@”.", "允许 FileMint 读取文件“%@”。"),
        .authorizeNamedFolder: ("Allow FileMint to access the folder “%@”.", "允许 FileMint 访问文件夹“%@”。"),
        .authorizeNamedItem: ("Allow FileMint to read “%@”.", "允许 FileMint 读取“%@”。"),
        .authorizeSelectedFolders: ("Allow FileMint to access the selected folders.", "允许 FileMint 访问选中的文件夹。"),
        .folderHint: ("Choose where FileMint menus appear. Saved folder access is managed in File Access.", "选择 FileMint 菜单的显示位置。目录授权在「文件访问」中单独管理。"),
        .authorize: ("Authorize…", "授权访问…"),
        .ready: ("Ready", "已就绪"),
        .needsAccess: ("Choose this folder once", "需首次选择此文件夹以授权"),
        .productTagline: ("A new file. Right here.", "新文件，就在此刻。"),
        .productDetail: ("Right-click in Finder to create a file. Use New File… when you want to name it or paste content first.", "在 Finder 右键创建文件。需要命名或粘贴内容时，选择“新建文件…”。"),
        .finderSetup: ("macOS requires you to enable the Finder extension. Click Open Extension Settings, enable FileMint, then return here to refresh its status. You can also use New File… in the sidebar.", "Finder 扩展需要你在 macOS 中开启。点击“打开扩展设置”，开启 FileMint 后返回这里，状态会自动刷新。也可使用侧栏中的“新建文件…”。"),
        .finderSettingsPathModern: ("If needed, find FileMint in System Settings → General → Login Items & Extensions → Finder (or Added Extensions).", "如果没有直接看到 FileMint，请前往“系统设置 → 通用 → 登录项与扩展 → Finder”（或“已添加的扩展”）查找。"),
        .finderSettingsPathLegacy: ("If needed, find FileMint in System Settings → Privacy & Security → Extensions.", "如果没有直接看到 FileMint，请前往“系统设置 → 隐私与安全性 → 扩展”查找。"),
        .fileTypeHint: ("Save different templates for the same format. Enabled templates appear in Finder and the creation panel.", "为同一种格式保存不同模板。勾选后显示在 Finder 和创建面板中。"),
        .customTypeHint: ("Creates UTF-8 text with this suffix. A suffix does not convert text into PDF, images or Office files.", "以此后缀创建 UTF-8 文本；不能通过更改后缀生成 PDF、图片或 Office 文件。"),
        .restoreConfirm: ("Restore built-in templates? This resets edits and brings back removed built-ins. Custom templates are kept.", "恢复内置模板？这会重置修改并找回已移除的内置模板，自定义模板会保留。"),
        .duplicateType: ("This extension already exists. Edit or enable the existing type.", "这个后缀已存在，请编辑或启用已有类型。"),
        .emptyTypeName: ("Enter a name for this file type.", "请填写文件类型名称。"),
        .deleteTypeConfirm: ("Remove this template? Existing files are unaffected.", "移除此模板？已创建的文件不受影响。"),
        .noCustomSelection: ("Select a template to edit or remove.", "选中模板后可编辑或移除。"),
        .newFileShortcut: ("⌘↩ Create", "⌘↩ 创建"),
        .sourceAvailable: ("Local. Native. No account.", "本地运行 · 原生体验 · 无需账号"),
        .viewHelp: ("Installation Help", "安装帮助"),
        .restore: ("Restore", "恢复"),
    ]

    public static func text(_ key: FileMintTextKey, language: AppLanguage) -> String {
        let language = language.resolved()
        if let pair = focused[key] { return language == .english ? pair.0 : pair.1 }
        switch language {
        case .english, .system:
            return englishText(key)
        case .chinese:
            return chineseText(key)
        }
    }

    public static func templateDisplayName(for template: FileTemplate, language: AppLanguage) -> String {
        // Preserve localized catalog labels only while the user has not renamed a preset.
        guard TemplateCatalog.builtInTemplates.first(where: { $0.id == template.id })?.displayName == template.displayName else {
            return template.displayName
        }
        switch language.resolved() {
        case .english, .system:
            return template.displayName
        case .chinese:
            switch template.id {
            case "plain-text":
                return "文本"
            case "markdown":
                return "Markdown"
            case "swift":
                return "Swift"
            case "json":
                return "JSON"
            case "html":
                return "HTML"
            case "css":
                return "CSS"
            case "shell":
                return "Shell 脚本"
            case "word-document":
                return "Word 文档"
            case "excel-workbook":
                return "Excel 工作簿"
            default:
                return template.displayName
            }
        }
    }

    public static func templateGroupName(for template: FileTemplate, language: AppLanguage) -> String {
        templateGroupName(template.group, language: language)
    }

    public static func templateGroupName(_ group: String, language: AppLanguage) -> String {
        guard language.resolved() == .chinese else { return group }
        switch group {
        case "Basic": return "基础"
        case "Writing": return "写作"
        case "Code": return "代码"
        case "Data": return "数据"
        case "Web": return "网页"
        case "Office": return "办公"
        case "Custom": return "自定义"
        default: return group
        }
    }

    public static func replaceExistingFileMessage(
        fileName: String,
        language: AppLanguage
    ) -> String {
        String(
            format: text(.replaceExistingFileMessage, language: language),
            locale: Locale(identifier: language.resolved().rawValue),
            fileName
        )
    }

    private static func englishText(_ key: FileMintTextKey) -> String {
        switch key {
        case .status:
            return "Status"
        case .locations:
            return "Locations"
        case .templates:
            return "Templates"
        case .behavior:
            return "Behavior"
        case .finder:
            return "Finder"
        case .integration:
            return "Integration"
        case .finderSyncExtension:
            return "Finder Sync Extension"
        case .openExtensionSettings:
            return "Open Extension Settings"
        case .permissionSetup:
            return "Permission Setup"
        case .activeMenu:
            return "Active Menu"
        case .lastError:
            return "Last Error"
        case .addFolder:
            return "Add Folder"
        case .resetBuiltIns:
            return "Reset Built-ins"
        case .moveUp:
            return "Move Up"
        case .moveDown:
            return "Move Down"
        case .language:
            return "Language"
        case .naming:
            return "Naming"
        case .whenFileExists:
            return "When File Exists"
        case .autoIncrement:
            return "Auto Increment"
        case .fail:
            return "Fail"
        case .afterCreation:
            return "After Creation"
        case .revealCreatedFile:
            return "Reveal Created File"
        case .favoritesFirst:
            return "Favorites First"
        case .openFileMint:
            return "Open FileMint"
        case .quitFileMint:
            return "Quit FileMint"
        case .createNewFileTooltip:
            return "Create a new file"
        case .noTemplatesEnabled:
            return "No Templates Enabled"
        case .newFile:
            return "New File"
        case .customNewFile:
            return "New File…"
        case .customPanelSubtitle:
            return "Choose a template or format, then name your file."
        case .fileName:
            return "File Name"
        case .saveLocation:
            return "Save Location"
        case .chooseOtherFolder:
            return "Choose Other Folder..."
        case .fileFormat:
            return "Format"
        case .initialContent:
            return "Initial Content"
        case .formatHint:
            return "Search a format or enter a custom text-file extension."
        case .placeholderHint:
            return "UTF-8 text · Your edits are saved verbatim."
        case .create:
            return "Create"
        case .cancel:
            return "Cancel"
        case .replace:
            return "Replace"
        case .replaceExistingFileTitle:
            return "A file with this name already exists."
        case .replaceExistingFileMessage:
            return "Replace \"%@\" in the selected folder?"
        case .invalidFileExtension:
            return "Enter a non-empty extension without spaces or path separators."
        case .createFileErrorTitle:
            return "FileMint could not create the file."
        default: return focused[key]?.0 ?? key.rawValue
        }
    }

    private static func chineseText(_ key: FileMintTextKey) -> String {
        switch key {
        case .status:
            return "状态"
        case .locations:
            return "监听目录"
        case .templates:
            return "模板"
        case .behavior:
            return "行为"
        case .finder:
            return "Finder"
        case .integration:
            return "集成"
        case .finderSyncExtension:
            return "Finder 同步扩展"
        case .openExtensionSettings:
            return "打开扩展设置"
        case .permissionSetup:
            return "权限设置"
        case .activeMenu:
            return "当前菜单"
        case .lastError:
            return "上次错误"
        case .addFolder:
            return "添加文件夹"
        case .resetBuiltIns:
            return "重置内置模板"
        case .moveUp:
            return "上移"
        case .moveDown:
            return "下移"
        case .language:
            return "语言"
        case .naming:
            return "命名"
        case .whenFileExists:
            return "文件已存在时"
        case .autoIncrement:
            return "自动递增"
        case .fail:
            return "失败"
        case .afterCreation:
            return "创建后"
        case .revealCreatedFile:
            return "显示新建文件"
        case .favoritesFirst:
            return "收藏优先"
        case .openFileMint:
            return "打开 FileMint"
        case .quitFileMint:
            return "退出 FileMint"
        case .createNewFileTooltip:
            return "新建文件"
        case .noTemplatesEnabled:
            return "没有启用的模板"
        case .newFile:
            return "新建文件"
        case .customNewFile:
            return "新建文件…"
        case .customPanelSubtitle:
            return "选择模板或格式，起个名字，然后创建。"
        case .fileName:
            return "文件名"
        case .saveLocation:
            return "保存位置"
        case .chooseOtherFolder:
            return "选择其他文件夹…"
        case .fileFormat:
            return "格式"
        case .initialContent:
            return "初始内容"
        case .formatHint:
            return "搜索格式，或输入自定义文本文件后缀。"
        case .placeholderHint:
            return "UTF-8 文本 · 编辑后的内容原样保存。"
        case .create:
            return "创建"
        case .cancel:
            return "取消"
        case .replace:
            return "替换"
        case .replaceExistingFileTitle:
            return "已存在同名文件"
        case .replaceExistingFileMessage:
            return "是否替换所选文件夹中的“%@”？"
        case .invalidFileExtension:
            return "请输入非空且不含空格或路径分隔符的后缀。"
        case .createFileErrorTitle:
            return "FileMint 无法创建文件。"
        default: return focused[key]?.1 ?? key.rawValue
        }
    }
}

public struct PermissionGuideStep: Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
}

public enum PermissionGuide {
    public static func steps(language: AppLanguage) -> [PermissionGuideStep] {
        switch language.resolved() {
        case .english, .system:
            return [
                PermissionGuideStep(
                    id: "open-settings",
                    title: "Open macOS extension settings",
                    detail: "Use the button below to open the Extensions pane in System Settings."
                ),
                PermissionGuideStep(
                    id: "enable-extension",
                    title: "Enable FileMint Finder Extension",
                    detail: "macOS 15+: General > Login Items & Extensions > Finder. Older macOS: Privacy & Security > Extensions. Enable FileMint."
                ),
                PermissionGuideStep(
                    id: "check-location",
                    title: "Use a monitored folder",
                    detail: "Right-click inside Desktop, Documents, Downloads, or another folder listed in Locations."
                ),
                PermissionGuideStep(
                    id: "relaunch-finder",
                    title: "Relaunch Finder if the menu is still missing",
                    detail: "Finder may need a relaunch after extension permissions change."
                )
            ]
        case .chinese:
            return [
                PermissionGuideStep(
                    id: "open-settings",
                    title: "打开 macOS 扩展设置",
                    detail: "点击下面的按钮，打开系统设置里的扩展面板。"
                ),
                PermissionGuideStep(
                    id: "enable-extension",
                    title: "启用 FileMint Finder 扩展",
                    detail: "macOS 15 及更新版本：通用 > 登录项与扩展 > Finder。旧版：隐私与安全性 > 扩展。启用 FileMint。"
                ),
                PermissionGuideStep(
                    id: "check-location",
                    title: "在监听目录内使用",
                    detail: "在桌面、文稿、下载，或“监听目录”里列出的其他文件夹中右键。"
                ),
                PermissionGuideStep(
                    id: "relaunch-finder",
                    title: "如果菜单仍未出现，重新启动 Finder",
                    detail: "扩展权限变化后，Finder 可能需要重新启动才会刷新菜单。"
                )
            ]
        }
    }
}
