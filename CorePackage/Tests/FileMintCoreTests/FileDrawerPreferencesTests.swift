import CoreGraphics
import FileMintCore
import Foundation
import Testing

@Suite("File drawer settings")
struct FileDrawerPreferencesTests {
    @Test("remember last location defaults on and the legacy display path survives migration")
    func openingPreferencesMigration() throws {
        let old = try JSONDecoder().decode(FileDrawerPreferences.self, from: Data(#"{"enabled":true}"#.utf8))
        #expect(old.remembersLastLocation && FileDrawerPreferences().remembersLastLocation)
        #expect(old.defaultDirectoryPath == nil)
        let legacy = try JSONDecoder().decode(FileDrawerPreferences.self, from: Data(#"{"rootDirectoryPath":"/Volumes/Example"}"#.utf8))
        #expect(legacy.remembersLastLocation && legacy.defaultDirectoryPath == "/Volumes/Example")
        var fixed = legacy
        fixed.remembersLastLocation = false
        let saved = try JSONEncoder().encode(fixed)
        #expect(try JSONDecoder().decode(FileDrawerPreferences.self, from: saved) == fixed)
        let invalid = try JSONDecoder().decode(FileDrawerPreferences.self,
            from: Data(#"{"rootDirectoryPath":"relative","remembersLastLocation":"false","enabled":true}"#.utf8))
        #expect(invalid.enabled && invalid.defaultDirectoryPath == nil && invalid.remembersLastLocation)
        let disk = try JSONDecoder().decode(FileDrawerPreferences.self, from: Data(#"{"rootDirectoryPath":"/","hasOfferedRootAccess":true}"#.utf8))
        #expect(disk.defaultDirectoryPath == "/")
    }
    @Test("new and legacy settings fit both axes and keep the optional drawer and automatic preview off")
    func defaultsAndMigration() throws {
        let legacy = try JSONDecoder().decode(FileMintPreferences.self, from: Data(#"{"showMenuBar":false}"#.utf8))
        #expect(!legacy.showMenuBar)
        for settings in [FileMintPreferences.default.fileDrawer, legacy.fileDrawer] {
            #expect(!settings.enabled && !settings.autoPreview)
            #expect(settings.showsShortcutHints)
            #expect(settings.viewMode == .list && settings.sort == .name && settings.sortAscending)
            #expect(!settings.foldersFirst)
            #expect(settings.position == .right && settings.glass)
            #expect(settings.minimumWidth == 320 && settings.maximumWidth == 640 && settings.width == 520)
            #expect(settings.fitsDisplayWidth && settings.fitsDisplayHeight && settings.height == 640)
            #expect(settings.minimumHeight == 480 && settings.maximumHeight == 1_100)
            #expect(settings.transparency == 0.3)
        }
    }

    @Test("drawer animations preserve saved choices and migrate independently of neighboring settings")
    func animationPreferences() throws {
        #expect(FileDrawerPreferences().animation == .genie)
        for drawer in [#"{"enabled":true,"side":"left"}"#,
                       #"{"animation":"future","enabled":true,"side":"left"}"#,
                       #"{"animation":12,"enabled":true,"side":"left"}"#] {
            let decoded = try JSONDecoder().decode(FileDrawerPreferences.self, from: Data(drawer.utf8))
            #expect(decoded.animation == .genie && decoded.enabled && decoded.position == .left)
        }
        for animation in FileDrawerPreferences.Animation.allCases {
            var settings = FileMintPreferences.default
            settings.fileDrawer.animation = animation
            let restored = try JSONDecoder().decode(FileMintPreferences.self, from: JSONEncoder().encode(settings))
            #expect(restored.fileDrawer == settings.fileDrawer)
        }
    }

    @Test("malformed sizing switches use adaptive defaults and retain saved dimensions")
    func malformedSizingModes() throws {
        let data = Data(#"{"fitsDisplayWidth":null,"width":580,"fitsDisplayHeight":"false","height":700}"#.utf8)
        let fallback = try JSONDecoder().decode(FileDrawerPreferences.self, from: data)
        #expect(fallback.fitsDisplayWidth && fallback.fitsDisplayHeight)
        #expect(fallback.width == 580 && fallback.height == 700)

        let fixed = Data(#"{"fitsDisplayWidth":false,"width":580,"fitsDisplayHeight":false,"height":700}"#.utf8)
        let saved = try JSONDecoder().decode(FileDrawerPreferences.self, from: fixed)
        #expect(!saved.fitsDisplayWidth && !saved.fitsDisplayHeight)
        #expect(saved.width == 580 && saved.height == 700)
    }

    @Test("migration adds the drawer shortcut without claiming a key for a disabled drawer")
    func shortcutMigration() throws {
        let previous = try JSONDecoder().decode(FileDrawerPreferences.self, from: Data(#"{"enabled":true}"#.utf8))
        #expect(previous.shortcut.isEnabled && previous.effectiveShortcut.effectiveCombination == .suggestedDrawer)
        #expect(FileDrawerPreferences().effectiveShortcut.effectiveCombination == nil)
        #expect(GlobalShortcut.suggestedDrawer == GlobalShortcut(keyCode: 2, modifiers: GlobalShortcut.control | GlobalShortcut.option))
        var saved = previous
        saved.shortcut = .init(isEnabled: false, combination: GlobalShortcut(keyCode: 27, modifiers: GlobalShortcut.command))
        let reloaded = try JSONDecoder().decode(FileDrawerPreferences.self, from: JSONEncoder().encode(saved))
        #expect(reloaded.enabled && reloaded.shortcut == saved.shortcut && reloaded.effectiveShortcut.effectiveCombination == nil)
        let malformed = try JSONDecoder().decode(FileDrawerPreferences.self, from: Data(#"{"enabled":true,"shortcut":"bad"}"#.utf8))
        #expect(malformed.enabled && malformed.effectiveShortcut.effectiveCombination == nil)
    }

    @Test("a corrupt group and malformed individual fields decode independently")
    func corruptValues() throws {
        let corrupt = Data(#"{"showMenuBar":false,"fileDrawer":"broken"}"#.utf8)
        let prefs = try JSONDecoder().decode(FileMintPreferences.self, from: corrupt)
        #expect(!prefs.showMenuBar && prefs.fileDrawer == FileDrawerPreferences())
        let mixed = Data(#"{"enabled":true,"autoPreview":42,"side":"center","glass":false,"minimumWidth":400,"maximumWidth":"bad","width":900,"transparency":4}"#.utf8)
        let settings = try JSONDecoder().decode(FileDrawerPreferences.self, from: mixed)
        #expect(settings.enabled && !settings.autoPreview && !settings.glass && settings.position == .right)
        #expect(settings.showsShortcutHints)
        let invalidView = try JSONDecoder().decode(FileDrawerPreferences.self, from:
            Data(#"{"viewMode":"bad","sort":"date","sortAscending":"bad","foldersFirst":"true","showsShortcutHints":null}"#.utf8))
        #expect(invalidView.viewMode == .list && invalidView.sort == .date && !invalidView.sortAscending)
        #expect(invalidView.showsShortcutHints && !invalidView.foldersFirst)
        #expect(settings.minimumWidth == 400 && settings.maximumWidth == 640 && settings.width == 640)
        #expect(settings.transparency == 0.3)
        let reversed = Data(#"{"minimumWidth":900,"maximumWidth":800,"side":"left"}"#.utf8)
        let invalidPair = try JSONDecoder().decode(FileDrawerPreferences.self, from: reversed)
        #expect(invalidPair.minimumWidth == 320 && invalidPair.maximumWidth == 640 && invalidPair.position == .left)
    }

    @Test("configured values round trip and a smaller display only limits the visible width")
    func persistedPreferences() throws {
        var prefs = FileMintPreferences.default
        prefs.fileDrawer.enabled = true
        prefs.fileDrawer.autoPreview = true
        prefs.fileDrawer.showsShortcutHints = false
        prefs.fileDrawer.sort = .kind
        prefs.fileDrawer.sortAscending = false
        prefs.fileDrawer.foldersFirst = true
        prefs.fileDrawer.viewMode = .compact
        prefs.fileDrawer.glass = false
        prefs.fileDrawer.transparency = 0.55
        prefs.fileDrawer.position = .left
        prefs.fileDrawer.minimumWidth = 400
        prefs.fileDrawer.maximumWidth = 800
        prefs.fileDrawer.width = 700
        let restored = try JSONDecoder().decode(FileMintPreferences.self, from: JSONEncoder().encode(prefs))
        #expect(restored.fileDrawer == prefs.fileDrawer)
        #expect(restored.fileDrawer.effectiveWidth(availableWidth: 200) == 200)
        #expect(restored.fileDrawer.effectiveWidth(availableWidth: 1500) == 700)
        prefs.fileDrawer.width = 50
        #expect(prefs.fileDrawer.effectiveWidth(availableWidth: 1000) == 400)
        prefs.fileDrawer.width = 900
        #expect(prefs.fileDrawer.effectiveWidth(availableWidth: 1000) == 800)
    }

    @Test("drawer centers on its target display and remembers explicit widths across display changes")
    func adaptiveFrame() throws {
        var prefs = FileDrawerPreferences()
        let laptop = CGRect(x: 0, y: 35, width: 1_440, height: 850)
        let external = CGRect(x: -2_560, y: -200, width: 2_560, height: 1_380)
        let narrow = CGRect(x: 1_440, y: 300, width: 290, height: 400)
        let regular = prefs.panelFrame(in: laptop)
        #expect(regular.width == 520 && regular.height == 612)
        #expect(regular.maxX == laptop.maxX - 6 && regular.midY == laptop.midY)
        prefs.position = .left
        let large = prefs.panelFrame(in: external)
        #expect(large.width == 640 && large.height > regular.height && large.height < external.height)
        #expect(large.minX == external.minX + 6 && abs(large.midY - external.midY) <= 0.5)
        let legacyCustom = try JSONDecoder().decode(FileDrawerPreferences.self, from: Data(#"{"width":580}"#.utf8))
        #expect(!legacyCustom.fitsDisplayWidth)
        #expect(legacyCustom.panelFrame(in: external).width == 580)
        #expect(legacyCustom.panelFrame(in: narrow).size == CGSize(width: 278, height: 388))
        #expect(legacyCustom.panelFrame(in: laptop).width == 580)
        let restored = try JSONDecoder().decode(FileDrawerPreferences.self, from: JSONEncoder().encode(legacyCustom))
        #expect(restored == legacyCustom)
    }

    @Test("saved positions use the existing settings key and keep their legacy values",
          arguments: FileDrawerPreferences.Position.allCases)
    func positionRoundTrip(position: FileDrawerPreferences.Position) throws {
        let data = Data(#"{"fileDrawer":{"side":"\#(position.rawValue)","width":580,"animation":"scale"}}"#.utf8)
        let settings = try JSONDecoder().decode(FileMintPreferences.self, from: data)
        #expect(settings.fileDrawer.position == position)
        #expect(settings.fileDrawer.width == 580 && !settings.fileDrawer.fitsDisplayWidth)
        #expect(settings.fileDrawer.animation == .scale)
        let encoded = try JSONEncoder().encode(settings)
        let json = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        let drawer = try #require(json["fileDrawer"] as? [String: Any])
        #expect(drawer["side"] as? String == position.rawValue)
        #expect(try JSONDecoder().decode(FileMintPreferences.self, from: encoded).fileDrawer == settings.fileDrawer)
    }

    @Test("eight alignments use the usable display origin and preserve the same dimensions")
    func allFrames() {
        let display = CGRect(x: -1_296, y: 35, width: 1_200, height: 900)
        let expected: [(FileDrawerPreferences.Position, CGPoint, CGFloat)] = [
            (.topLeft, CGPoint(x: -1_290, y: 429), 1),
            (.top, CGPoint(x: -896, y: 429), 2),
            (.topRight, CGPoint(x: -502, y: 429), -1),
            (.left, CGPoint(x: -1_290, y: 235), 1),
            (.right, CGPoint(x: -502, y: 235), -1),
            (.bottomLeft, CGPoint(x: -1_290, y: 41), 1),
            (.bottom, CGPoint(x: -896, y: 41), 2),
            (.bottomRight, CGPoint(x: -502, y: 41), -1)
        ]
        let small = CGRect(x: 300, y: -720, width: 180, height: 300)
        var prefs = FileDrawerPreferences()
        prefs.fitsDisplayWidth = false
        prefs.fitsDisplayHeight = false
        prefs.width = 400
        prefs.height = 500
        #expect(Set(expected.map { $0.0 }) == Set(FileDrawerPreferences.Position.allCases))
        for (position, origin, dragMultiplier) in expected {
            prefs.position = position
            #expect(prefs.panelFrame(in: display) == CGRect(origin: origin, size: CGSize(width: 400, height: 500)))
            #expect(prefs.panelFrame(in: small) == small.insetBy(dx: 6, dy: 6))
            #expect(position.widthDragMultiplier == dragMultiplier)
        }
        #expect(prefs.width == 400 && prefs.height == 500)
    }

    @Test("fixed height survives switching modes and display bounds independently of width")
    func heightMode() throws {
        let screen = CGRect(x: -1_500, y: -407, width: 1_200, height: 900)
        let small = CGRect(x: 340, y: 72, width: 720, height: 500)
        var prefs = FileDrawerPreferences()
        prefs.height = 711
        prefs.fitsDisplayHeight = false
        let fixed = prefs.panelFrame(in: screen)
        #expect(fixed.height == 711 && fixed.midY == screen.midY)
        let clamped = prefs.panelFrame(in: small)
        #expect(clamped.height == 488 && clamped.midY == small.midY && prefs.height == 711)
        prefs.fitsDisplayHeight = true
        let automatic = prefs.panelFrame(in: screen)
        #expect(automatic.height == 648 && automatic.midY == screen.midY && automatic.width == fixed.width)
        let saved = try JSONDecoder().decode(FileDrawerPreferences.self, from: JSONEncoder().encode(prefs))
        #expect(saved.fitsDisplayWidth && saved.fitsDisplayHeight && saved.height == 711)
        prefs.fitsDisplayHeight = false
        #expect(prefs.panelFrame(in: screen) == fixed)
        let invalid = try JSONDecoder().decode(FileDrawerPreferences.self, from:
            Data(#"{"fitsDisplayHeight":false,"height":-100,"width":580}"#.utf8))
        #expect(!invalid.fitsDisplayHeight && invalid.height == 640 && invalid.width == 580)
        let old = try JSONDecoder().decode(FileDrawerPreferences.self, from: Data(#"{"fitsDisplayWidth":false}"#.utf8))
        #expect(old.fitsDisplayHeight && old.height == 640 && !old.fitsDisplayWidth)
    }

    @Test("custom height limits bound both sizing modes, preserving legacy tall windows")
    func heightRange() throws {
        let screen = CGRect(x: -700, y: -240, width: 1_100, height: 1_000)
        var p = FileDrawerPreferences()
        p.minimumHeight = 570
        p.maximumHeight = 680
        #expect(p.panelFrame(in: screen).height == 680)
        p.minimumHeight = 800
        p.maximumHeight = 940
        #expect(p.panelFrame(in: screen).height == 800)
        p.fitsDisplayHeight = false
        p.height = 880
        #expect(p.panelFrame(in: screen).height == 880)
        let short = CGRect(x: 700, y: 50, width: 900, height: 640)
        #expect(p.panelFrame(in: short).height == 628 && p.panelFrame(in: short).midY == short.midY)
        #expect(try JSONDecoder().decode(FileDrawerPreferences.self, from: JSONEncoder().encode(p)) == p)
        let legacy = try JSONDecoder().decode(FileDrawerPreferences.self, from: Data(#"{"fitsDisplayHeight":false,"height":2000,"width":605}"#.utf8))
        #expect(legacy.minimumHeight == 480 && legacy.maximumHeight == 2_000 && legacy.height == 2_000)
        #expect(legacy.panelFrame(in: CGRect(x: 0, y: 0, width: 1200, height: 2200)).height == 2_000)
        let reversed = try JSONDecoder().decode(FileDrawerPreferences.self, from: Data(#"{"minimumHeight":970,"maximumHeight":600,"width":605}"#.utf8))
        #expect(reversed.minimumHeight == 480 && reversed.maximumHeight == 1_100 && reversed.width == 605)
        let partial = try JSONDecoder().decode(FileDrawerPreferences.self, from: Data(#"{"minimumHeight":"invalid","maximumHeight":700,"height":810}"#.utf8))
        #expect(partial.minimumHeight == 480 && partial.maximumHeight == 700 && partial.height == 700)
    }
}
