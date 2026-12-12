import FileMintCore
import Foundation
import Testing

@Suite("Startup preferences and localization")
struct StartupPreferencesTests {
    @Test("live preferences require a complete document and keep unrecognized bytes for recovery")
    func liveDocumentRecognition() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("preferences.json")
        let store = FileMintPreferencesStore(fileURL: file)
        for json in ["{}", #"{"items":[]}"#, #"{"showMenuBar":false}"#, #"{"templates":[]}"#] {
            let original = Data(json.utf8)
            try original.write(to: file)
            let loaded = store.loadWithStatus()
            #expect(loaded.requiresRecovery && loaded.initialLoginItemChoice == nil)
            #expect(loaded.preferences.finderFolderURLs.isEmpty)
            #expect(throws: FileMintPreferencesStoreError.recoveryRequired) { try store.save(.default) }
            #expect(throws: FileMintPreferencesStoreError.recoveryRequired) { try store.update { $0.showMenuBar = false } }
            #expect(try Data(contentsOf: file) == original)
        }
        let legacy = Data(#"{"templates":[],"monitoredFolderURLs":[],"collisionStrategy":"increment","revealAfterCreation":false,"favoritesFirst":true}"#.utf8)
        try legacy.write(to: file)
        #expect(!store.loadWithStatus().requiresRecovery)
        try store.update { $0.showMenuBar = false }
        let restored = store.load()
        #expect(!restored.showMenuBar && !restored.revealAfterCreation && restored.monitoredFolderURLs.isEmpty)
    }

    @Test("settings import rejects unrelated documents, including inside a legacy wrapper")
    func importIdentification() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = FileMintPreferencesStore(fileURL: root.appendingPathComponent("settings.json"))
        let input = root.appendingPathComponent("import.json")
        var original = FileMintPreferences.default
        original.launchAtLogin = false
        original.monitoredFolderURLs = [root]
        try store.save(original)
        let originalBytes = try Data(contentsOf: #require(store.location))
        let unrelated = Data(#"{"items":[]}"#.utf8)
        func wrapped(_ data: Data) throws -> Data {
            try PropertyListSerialization.data(fromPropertyList: [FileMintAppGroup.preferencesKey: data], format: .binary, options: 0)
        }
        let legacy = Data(#"{"templates":[],"monitoredFolderURLs":[],"collisionStrategy":"increment","revealAfterCreation":false,"favoritesFirst":true}"#.utf8)
        let malformed = Data(String(decoding: legacy, as: UTF8.self).replacingOccurrences(of: "false", with: #""invalid""#).utf8)
        for data in [unrelated, Data("{}".utf8), Data(#"{"language":"typescript"}"#.utf8),
                     Data(#"{"appearance":"modern","items":[]}"#.utf8), Data(#"{"showMenuBar":false}"#.utf8),
                     malformed, try wrapped(unrelated), try wrapped(malformed)] {
            try data.write(to: input)
            #expect(throws: (any Error).self) {
                try store.save(FileMintPreferencesStore.decodeFile(at: input), recoveringInvalidFile: true)
            }
            #expect(try Data(contentsOf: #require(store.location)) == originalBytes)
        }
        for data in [legacy, try wrapped(legacy)] {
            try data.write(to: input)
            let imported = try FileMintPreferencesStore.decodeFile(at: input)
            #expect(!imported.revealAfterCreation && imported.monitoredFolderURLs.isEmpty)
        }
        try JSONEncoder().encode(original).write(to: input)
        #expect(try FileMintPreferencesStore.decodeFile(at: input) == original)
    }

    @Test("a damaged template list blocks ordinary writes and preserves all original records",
          arguments: ["record", "null", "container"])
    func damagedTemplateList(kind: String) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("preferences.json")
        let store = FileMintPreferencesStore(fileURL: file)
        var original = FileMintPreferences.default
        original.templates.append(FileTemplate(id: "custom-preserved", displayName: "Keep me",
            suggestedFileName: "Keep.txt", group: "Custom", content: "valuable template", rank: 1000))
        original.templates.removeAll { $0.id == "markdown" }
        original.removedBuiltInTemplateIDs = ["markdown"]
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(original)) as? [String: Any])
        switch kind {
        case "record":
            var templates = try #require(object["templates"] as? [[String: Any]])
            templates[0]["rank"] = "damaged"
            object["templates"] = templates
        case "null": object["templates"] = NSNull()
        default: object["templates"] = ["unexpected": "container"]
        }
        let damaged = try JSONSerialization.data(withJSONObject: object)
        try damaged.write(to: file)
        let loaded = store.loadWithStatus()
        #expect(loaded.requiresRecovery)
        #expect(loaded.preferences.monitoredFolderURLs.isEmpty)
        #expect(throws: (any Error).self) { try FileMintPreferencesStore.decode(damaged) }
        #expect(throws: FileMintPreferencesStoreError.self) { try store.save(loaded.preferences) }
        #expect(throws: FileMintPreferencesStoreError.self) { try store.update { $0.language = .chinese } }
        #expect(try Data(contentsOf: file) == damaged)

        try store.save(original, recoveringInvalidFile: true)
        #expect(store.load() == original)
        let backups = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("preferences-recovery-") }
        #expect(backups.count == 1)
        #expect(try Data(contentsOf: #require(backups.first)) == damaged)
    }

    @Test("damaged saved settings preserve bytes and fail closed until explicit recovery")
    func damagedPreferences() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("preferences.json")
        let store = FileMintPreferencesStore(fileURL: file)
        #expect(!store.loadWithStatus().requiresRecovery)
        #expect(store.loadWithStatus().initialLoginItemChoice == true)
        #expect(!store.load().monitoredFolderURLs.isEmpty)

        let damaged = Data("{broken".utf8)
        try damaged.write(to: file)
        let result = store.loadWithStatus()
        #expect(result.requiresRecovery)
        #expect(result.initialLoginItemChoice == nil)
        #expect(result.preferences.monitoredFolderURLs.isEmpty)
        #expect(throws: FileMintPreferencesStoreError.self) { try store.save(.default) }
        #expect(try Data(contentsOf: file) == damaged)

        var recovered = FileMintPreferences.default
        recovered.monitoredFolderURLs = [root]
        try store.save(recovered, recoveringInvalidFile: true)
        #expect(store.load() == recovered)
        let backups = try FileManager.default.contentsOfDirectory(atPath: root.path)
            .filter { $0.hasPrefix("preferences-recovery-") }
        #expect(backups.count == 1)
        if let backup = backups.first {
            #expect(try Data(contentsOf: root.appendingPathComponent(backup)) == damaged)
        }
    }

    @Test("New File location defaults to submenu and survives an explicit main-menu choice")
    func newFileMenuPlacement() throws {
        #expect(FileMintPreferences.default.newFileMenuPlacement == .submenu)
        for field in ["", ",\"newFileMenuPlacement\":\"unknown\"",
                      ",\"newFileMenuPlacement\":null", ",\"newFileMenuPlacement\":false"] {
            let data = Data("{\"language\":\"zh-Hans\",\"showMenuBar\":false\(field)}".utf8)
            let restored = try FileMintPreferencesStore.decode(data)
            #expect(restored.newFileMenuPlacement == .submenu)
            #expect(restored.language == .chinese && !restored.showMenuBar)
        }
        var value = FileMintPreferences.default
        value.newFileMenuPlacement = .main
        value.templates[0].isEnabled = false
        let saved = try JSONDecoder().decode(FileMintPreferences.self, from: JSONEncoder().encode(value))
        #expect(saved.newFileMenuPlacement == .main)
        #expect(saved.templates == value.templates)
    }

    @Test("appearance defaults and malformed values follow the system without resetting preferences")
    func appearanceMigration() throws {
        #expect(FileMintPreferences.default.appearance == .system)
        for value in [nil, "\"sepia\"", "null", "false", "42", "[]", "{}"] as [String?] {
            let field = value.map { ",\"appearance\":\($0)" } ?? ""
            let data = Data("{\"language\":\"en\",\"showMenuBar\":false,\"launchAtLogin\":false,\"revealAfterCreation\":false\(field)}".utf8)
            let preferences = try FileMintPreferencesStore.decode(data)
            #expect(preferences.appearance == .system)
            #expect(preferences.language == .english)
            #expect(!preferences.showMenuBar && !preferences.launchAtLogin && !preferences.revealAfterCreation)
        }
    }

    @Test("all appearance choices survive store reload and settings import", arguments: AppAppearance.allCases)
    func appearancePersistence(appearance: AppAppearance) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("preferences.json")
        let store = FileMintPreferencesStore(fileURL: file)
        var preferences = FileMintPreferences.default
        preferences.appearance = appearance
        preferences.language = .chinese
        preferences.showMenuBar = false
        preferences.monitoredFolderBookmarks = ["/fixture": Data([1, 2, 3])]
        preferences.templates[0].isEnabled = false
        try store.save(preferences)
        #expect(FileMintPreferencesStore(fileURL: file).load() == preferences)
        #expect(try FileMintPreferencesStore.decode(Data(contentsOf: file)) == preferences)
    }

    @Test("missing or invalid accent colors preserve the saved appearance and other preferences")
    func accentColorMigration() throws {
        #expect(FileMintPreferences.default.accentColor == .mint)
        for value in [nil, "\"sepia\"", "\"custom\"", "null", "false", "42", "[]", "{}"] as [String?] {
            let field = value.map { ",\"accentColor\":\($0)" } ?? ""
            let data = Data("{\"appearance\":\"dark\",\"language\":\"zh-Hans\",\"showMenuBar\":false\(field)}".utf8)
            let preferences = try FileMintPreferencesStore.decode(data)
            #expect(preferences.accentColor == .mint)
            #expect(preferences.appearance == .dark && preferences.language == .chinese)
            #expect(!preferences.showMenuBar)
        }
    }

    @Test("invalid custom RGB values preserve valid presets and other settings")
    func invalidCustomAccentColor() throws {
        for invalid in ["null", "-1", "16777216", "42.5", "\"#FFCC00\"", "{}"] {
            for choice in ["custom", "blue"] {
                let data = Data("{\"accentColor\":\"\(choice)\",\"customAccentRGB\":\(invalid),\"appearance\":\"dark\"}".utf8)
                let preferences = try FileMintPreferencesStore.decode(data)
                #expect(preferences.customAccentRGB == nil)
                #expect(preferences.accentColor == (choice == "custom" ? .mint : .blue))
                #expect(preferences.appearance == .dark)
            }
        }
    }

    @Test("every accent survives a store reload and full settings import", arguments: AppAccentColor.allCases)
    func accentColorPersistence(accentColor: AppAccentColor) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("preferences.json")
        let store = FileMintPreferencesStore(fileURL: file)
        var preferences = FileMintPreferences.default
        if accentColor == .custom {
            let selected = preferences.selectCustomAccentColor(0xFA7929)
            #expect(selected)
        } else {
            preferences.accentColor = accentColor
        }
        preferences.appearance = .dark
        preferences.finderMenuIconStyle = .systemMonochrome
        try store.save(preferences)
        #expect(FileMintPreferencesStore(fileURL: file).load() == preferences)
        #expect(try FileMintPreferencesStore.decodeFile(at: file) == preferences)
    }

    @Test("switching to a preset retains the exact custom swatch for reuse")
    func rememberedCustomAccent() throws {
        var preferences = FileMintPreferences.default
        let selected = preferences.selectCustomAccentColor(0xFFEE19)
        #expect(selected)
        preferences.accentColor = .slate
        var restored = try FileMintPreferencesStore.decode(JSONEncoder().encode(preferences))
        #expect(restored.accentColor == .slate)
        #expect(restored.customAccentRGB == 0xFFEE19)
        let previous = restored
        let acceptedInvalidColor = restored.selectCustomAccentColor(0x1000000)
        #expect(!acceptedInvalidColor)
        #expect(restored == previous)
        restored.accentColor = .custom
        #expect(try FileMintPreferencesStore.decode(JSONEncoder().encode(restored)) == restored)
    }

    @Test("home menus follow different usernames and relocated home directories")
    func dynamicHomeScope() {
        for path in ["/Users/alex", "/Volumes/People/改名用户"] {
            let home = URL(fileURLWithPath: path, isDirectory: true)
            let defaults = DefaultFolders.urls(homeDirectory: home)
            #expect(defaults.first == home)
            #expect(FileMenuDestination.directory(target: home, isContainer: true,
                targetIsDirectory: false, monitoredFolders: defaults) == home)
            #expect(FileMenuDestination.directory(target: home.appendingPathComponent("note.txt"), isContainer: false,
                targetIsDirectory: false, monitoredFolders: defaults) == home)
            let legacy = Array(defaults.dropFirst())
            #expect(DefaultFolders.migratingHomeScope(legacy, homeDirectory: home) == defaults)
            #expect(DefaultFolders.migratingHomeScope([legacy[0]], homeDirectory: home) == [legacy[0]])
        }
    }

    @Test("old default folders gain home once while saved removals and restricted scopes survive")
    func homeScopeMigration() throws {
        let home = DefaultFolders.resolvedUserHomeDirectory(fileManager: .default)
        var preferences = FileMintPreferences.default
        preferences.monitoredFolderURLs = Array(DefaultFolders.urls(homeDirectory: home).dropFirst())
        preferences.monitoredFolderBookmarks[preferences.monitoredFolderURLs[0].path] = Data([1, 2, 3])
        preferences.language = .chinese
        preferences.showMenuBar = false
        var old = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(preferences)) as? [String: Any])
        old.removeValue(forKey: "folderScopeVersion")
        var migrated = try JSONDecoder().decode(FileMintPreferences.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(migrated.monitoredFolderURLs.first == home)
        #expect(migrated.monitoredFolderBookmarks == preferences.monitoredFolderBookmarks)
        #expect(migrated.language == .chinese && !migrated.showMenuBar)
        old["folderScopeVersion"] = 1
        #expect(try FileMintPreferencesStore.decode(JSONSerialization.data(withJSONObject: old)).monitoredFolderURLs.first == home)
        for version in ["2", NSNull(), -1, 0, false, 3] as [Any] {
            old["folderScopeVersion"] = version
            let narrow = try FileMintPreferencesStore.decode(JSONSerialization.data(withJSONObject: old))
            #expect(narrow.monitoredFolderURLs == preferences.monitoredFolderURLs)
            #expect(try FileMintPreferencesStore.decode(JSONEncoder().encode(narrow)).monitoredFolderURLs == preferences.monitoredFolderURLs)
        }
        old.removeValue(forKey: "folderScopeVersion")
        migrated.monitoredFolderURLs.removeAll { $0 == home }
        let removed = try JSONDecoder().decode(FileMintPreferences.self, from: JSONEncoder().encode(migrated))
        #expect(removed.monitoredFolderURLs == preferences.monitoredFolderURLs)
        old["monitoredFolderURLs"] = [preferences.monitoredFolderURLs[0].absoluteString]
        let restricted = try JSONDecoder().decode(FileMintPreferences.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(restricted.monitoredFolderURLs == [preferences.monitoredFolderURLs[0]])
    }

    @Test("startup and menu bar default on while explicit off survives persistence")
    func defaultsAndSavedChoices() throws {
        let defaults = FileMintPreferences.default
        #expect(defaults.launchAtLogin)
        #expect(defaults.showMenuBar)
        #expect(!defaults.hasAttemptedLoginItemSetup)
        var saved = defaults
        saved.launchAtLogin = false
        saved.showMenuBar = false
        saved.hasAttemptedLoginItemSetup = true
        saved.language = .english
        let copy = try JSONDecoder().decode(FileMintPreferences.self, from: JSONEncoder().encode(saved))
        #expect(!copy.launchAtLogin && !copy.showMenuBar)
        #expect(copy.hasAttemptedLoginItemSetup)
        #expect(copy.language == .english)
    }

    @Test("older settings gain new switches without losing explicit language")
    func migration() throws {
        let data = Data("{\"language\":\"zh-Hans\",\"revealAfterCreation\":false}".utf8)
        let preferences = try JSONDecoder().decode(FileMintPreferences.self, from: data)
        #expect(preferences.launchAtLogin && preferences.showMenuBar)
        #expect(preferences.language == .chinese)
        #expect(!preferences.revealAfterCreation)
    }

    @Test("default login registration runs only once from an installed app")
    func initialRegistration() {
        #expect(LoginItemPolicy.shouldRegisterInitially(wantsEnabled: true, attempted: false, status: .notRegistered, installed: true))
        #expect(!LoginItemPolicy.shouldRegisterInitially(wantsEnabled: true, attempted: true, status: .notRegistered, installed: true))
        #expect(!LoginItemPolicy.shouldRegisterInitially(wantsEnabled: false, attempted: false, status: .notRegistered, installed: true))
        #expect(!LoginItemPolicy.shouldRegisterInitially(wantsEnabled: true, attempted: false, status: .enabled, installed: true))
        #expect(!LoginItemPolicy.shouldRegisterInitially(wantsEnabled: true, attempted: false, status: .requiresApproval, installed: true))
        #expect(!LoginItemPolicy.shouldRegisterInitially(wantsEnabled: true, attempted: false, status: .notRegistered, installed: false))
    }

    @Test("login and non-activating launches leave settings closed")
    func launchWindowPolicy() {
        let event = NSAppleEventDescriptor(eventClass: kCoreEventClass, eventID: kAEOpenApplication,
            targetDescriptor: nil, returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        #expect(!LoginItemPolicy.shouldShowSettingsOnLaunch(isDefault: true, event: nil))
        #expect(!LoginItemPolicy.shouldShowSettingsOnLaunch(isDefault: true, event: event))

        event.setParam(NSAppleEventDescriptor(boolean: true), forKeyword: AEKeyword(kAEApplicationActivationExpected))
        #expect(LoginItemPolicy.shouldShowSettingsOnLaunch(isDefault: true, event: event))
        #expect(!LoginItemPolicy.shouldShowSettingsOnLaunch(isDefault: false, event: event))

        event.setParam(NSAppleEventDescriptor(enumCode: keyAELaunchedAsLogInItem), forKeyword: keyAEPropData)
        #expect(!LoginItemPolicy.shouldShowSettingsOnLaunch(isDefault: true, event: event))
    }

    @Test("development and disk-image copies never become automatic login items")
    func installLocations() {
        let home = URL(fileURLWithPath: "/Users/example")
        for path in ["/Applications/FileMint.app", "/Users/example/Applications/FileMint.app"] {
            let url = URL(fileURLWithPath: path)
            #expect(!LoginItemPolicy.isInstalled(url, userHome: home, isDevelopmentBuild: true))
            #expect(LoginItemPolicy.isInstalled(url, userHome: home, isDevelopmentBuild: false))
        }
        #expect(LoginItemPolicy.isInstalled(URL(fileURLWithPath: "/Applications/FileMint.app"), userHome: home))
        #expect(LoginItemPolicy.isInstalled(URL(fileURLWithPath: "/Users/example/Applications/FileMint.app"), userHome: home))
        #expect(!LoginItemPolicy.isInstalled(URL(fileURLWithPath: "/Volumes/FileMint/FileMint.app"), userHome: home))
        #expect(!LoginItemPolicy.isInstalled(URL(fileURLWithPath: "/tmp/build/FileMint.app"), userHome: home))
    }

    @Test("system language resolves menu function labels and explicit choices win")
    func localizedMenu() {
        #expect(AppLanguage.system.resolved(preferredLanguages: ["zh-Hans-CN", "en-US"]) == .chinese)
        #expect(AppLanguage.system.resolved(preferredLanguages: ["en-GB", "zh-Hans"]) == .english)
        #expect(AppLanguage.system.resolved(preferredLanguages: ["fr-FR"]) == .english)
        #expect(AppLanguage.english.resolved(preferredLanguages: ["zh-Hant-TW"]) == .english)
        #expect(FileMintStrings.text(.newFile, language: .chinese) == "新建文件")
        #expect(FileMintStrings.text(.newFile, language: .english) == "New File")
        for key in [FileMintTextKey.launchAtLogin, .showMenuBar] {
            #expect(FileMintStrings.text(key, language: .chinese) != FileMintStrings.text(key, language: .english))
        }
    }

    @Test("settings navigation and moved behavior explanations are bilingual")
    func settingsNavigationCopy() {
        for key in [FileMintTextKey.settingsLabel, .creationSettings, .templatesAndTypes,
                    .finderAndFolders, .generalSettingsHint, .creationSettingsHint,
                    .finderFoldersHint, .interfaceLanguage, .startupAndAccess,
                    .appearance, .theme, .lightAppearance, .darkAppearance, .accentColor,
                    .mintAccent, .blueAccent, .purpleAccent, .amberAccent, .tealAccent, .indigoAccent,
                    .mossAccent, .coralAccent, .roseAccent, .slateAccent, .customAccent,
                    .chooseAccentColor, .accentHexCode, .applyAccentColor,
                    .viewUpdateSettings, .quickCreation, .newFileMenuPosition, .newFileMenuPositionHint,
                    .quickCollisionHint,
                    .afterCreationHint, .manageTemplates, .finderExtension, .menuFolders, .enabledTypes,
                    .fileAccess, .fileAccessHint, .directoryWriteAccess, .diskRootAccess, .diskRootAccessHint,
                    .authorizeDiskRoot, .diskRootAuthorized, .diskRootSelectionRequired,
                    .authorizeOtherDirectory, .removeDirectoryAccess] {
            let english = FileMintStrings.text(key, language: .english)
            let chinese = FileMintStrings.text(key, language: .chinese)
            #expect(english != key.rawValue && chinese != key.rawValue)
            #expect(!english.isEmpty && !chinese.isEmpty && english != chinese)
        }
        #expect(FileMintStrings.text(.quickCollisionHint, language: .english).contains("asks before replacing"))
        #expect(FileMintStrings.text(.quickCollisionHint, language: .chinese).contains("替换已有文件前询问"))
    }

    @Test("launch at login guidance describes background startup and manual launch for both global shortcuts",
          arguments: [AppLanguage.english, .chinese])
    func launchAtLoginGuidance(language: AppLanguage) {
        let hint = FileMintStrings.text(.launchAtLoginHint, language: language)
        let expectedPhrases = language == .chinese
            ? ["登录 macOS 时在后台启动 FileMint", "关闭此项后", "手动打开 FileMint", "文件抽屉", "快捷搜索"]
            : ["background at login", "If turned off", "open FileMint manually", "File Drawer", "Quick Search"]
        for phrase in expectedPhrases { #expect(hint.contains(phrase)) }
    }

    @Test("folder authorization guidance explains descendant coverage and removal in both languages",
          arguments: [AppLanguage.english, .chinese])
    func permissionGuidance(language: AppLanguage) {
        let scope = FileMintStrings.text(.directoryWriteAuthorizationHint, language: language)
        let removal = FileMintStrings.text(.directoryAccessRemovalHint, language: language)
        let folder = FileMintStrings.text(.folderAccessSaved, language: language)

        if language == .chinese {
            #expect(scope.contains("所选文件夹及其子文件夹") && scope.contains("读写授权"))
            #expect(removal.contains("后续操作") && removal.contains("其余授权"))
            #expect(folder.contains("文件夹") && folder.contains("已保存"))
        } else {
            #expect(scope.contains("selected folder and its subfolders") && scope.contains("read and write access"))
            #expect(removal.contains("future operations") && removal.contains("Other grants"))
            #expect(folder.contains("Folder") && folder.contains("saved"))
        }
        #expect(folder != FileMintStrings.text(.ready, language: language))
    }
}
