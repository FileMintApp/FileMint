import AppKit
import SwiftUI
import FileMintCore

enum FileMintStyle {
    static func adaptive(_ light: UInt32, _ dark: UInt32) -> NSColor {
        NSColor(name: nil) { appearance in
            let value = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return srgbColor(value)
        }
    }

    static func srgbColor(_ rgb: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((rgb >> 16) & 255) / 255,
                green: CGFloat((rgb >> 8) & 255) / 255, blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }

    static func srgbValue(_ color: NSColor) -> UInt32? {
        guard let value = color.usingColorSpace(.sRGB) else { return nil }
        let channels = [value.redComponent, value.greenComponent, value.blueComponent]
        guard channels.allSatisfy(\.isFinite) else { return nil }
        return channels.reduce(0) { result, channel in
            (result << 8) | UInt32(min(255, max(0, (channel * 255).rounded())))
        }
    }

    static let backgroundNS = adaptive(0xF7FAF9, 0x191E22)
    static let surfaceNS = adaptive(0xFFFFFF, 0x252B30)
    static let hoverNS = adaptive(0xEBF1F2, 0x343C43)
    static let inkNS = adaptive(0x14212B, 0xF2F6F7)
    static let mutedNS = adaptive(0x50616B, 0xB6C4CA)
    static let background = Color(nsColor: backgroundNS)
    static let surface = Color(nsColor: surfaceNS)
    static let ink = Color(nsColor: inkNS)
    static let muted = Color(nsColor: mutedNS)
    static let sidebar = Color(nsColor: adaptive(0xF0F5F5, 0x20262B))
    static let soft = Color(nsColor: hoverNS)
    static let lineNS = adaptive(0xD8E3E3, 0x424C54)
    static let line = Color(nsColor: lineNS)
    static let radius: CGFloat = 15
    static let rowRadius: CGFloat = 10
    static let searchRadius: CGFloat = 15
    static let shadow = Color(nsColor: adaptive(0x123D42, 0x000000))

    static func outlineWidth(focused: Bool, increased: Bool) -> CGFloat {
        focused ? (increased ? 2 : 1.5) : (increased ? 1 : 0.7)
    }

    @MainActor static func drawFieldOutline(in bounds: NSRect, radius: CGFloat, accent: NSColor?) {
        let increased = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        let width = outlineWidth(focused: accent != nil, increased: increased)
        let inset = width / 2
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: inset, dy: inset),
                                xRadius: radius - inset, yRadius: radius - inset)
        path.lineWidth = width
        (accent ?? (increased ? mutedNS : lineNS)).setStroke()
        path.stroke()
    }

    /// The same format mark is used in settings, search, the drawer and the native draft.
    static func documentGlyph(_ suffix: String) -> NSImage {
        let format = String(suffix.prefix(5)).uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
        let colors: (badge: UInt32, paper: UInt32) = switch format {
        case "MD", "TXT", "PAGES": (0x08765D, 0xBDF6E0)
        case "JS", "JSON", "YAML", "CSV", "HTML": (0x925219, 0xFFE2AA)
        case "PDF", "DOC", "DOCX": (0xB74446, 0xFFD2CE)
        case "PNG", "JPG", "JPEG", "HEIC", "WEBP": (0x6354AF, 0xDDD5FF)
        case "SWIFT", "CSS", "TS", "PY": (0x246AA3, 0xC6EBFF)
        default: (0x60717C, 0xDEE4E8)
        }
        return NSImage(size: NSSize(width: 32, height: 36), flipped: false) { _ in
            let paper = NSBezierPath()
            paper.move(to: .init(x: 3, y: 5))
            paper.curve(to: .init(x: 6.5, y: 1.5), controlPoint1: .init(x: 3, y: 2.5), controlPoint2: .init(x: 4, y: 1.5))
            paper.line(to: .init(x: 25.5, y: 1.5))
            paper.curve(to: .init(x: 29, y: 5), controlPoint1: .init(x: 28, y: 1.5), controlPoint2: .init(x: 29, y: 2.5))
            paper.line(to: .init(x: 29, y: 26))
            paper.line(to: .init(x: 20, y: 34.5))
            paper.line(to: .init(x: 6.5, y: 34.5))
            paper.curve(to: .init(x: 3, y: 31), controlPoint1: .init(x: 4, y: 34.5), controlPoint2: .init(x: 3, y: 33.5))
            paper.close()
            let badge = srgbColor(colors.badge)
            let tint = srgbColor(colors.paper)
            NSGradient(starting: .white, ending: tint)?.draw(in: paper, angle: -55)
            badge.withAlphaComponent(0.42).setStroke()
            paper.lineWidth = 0.7
            paper.stroke()
            let fold = NSBezierPath()
            fold.move(to: .init(x: 20, y: 34.5))
            fold.line(to: .init(x: 20, y: 26))
            fold.line(to: .init(x: 29, y: 26))
            fold.close()
            badge.blended(withFraction: 0.64, of: tint)?.setFill()
            fold.fill()
            if !format.isEmpty {
                let attributes: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: format.count <= 4 ? 7.5 : 6.5, weight: .bold),
                    .foregroundColor: NSColor.white
                ]
                let label = format as NSString
                let size = label.size(withAttributes: attributes)
                let rect = NSRect(x: 16 - size.width / 2 - 2.5, y: 8, width: size.width + 5, height: 11)
                badge.setFill()
                NSBezierPath(roundedRect: rect, xRadius: 3, yRadius: 3).fill()
                label.draw(at: .init(x: 16 - size.width / 2, y: rect.midY - size.height / 2), withAttributes: attributes)
            }
            return true
        }
    }

    private typealias FolderColors = (tab: NSColor, top: NSColor, bottom: NSColor, edge: NSColor)

    static func folderGlyph(accent: NSColor, selection: NSColor) -> NSImage {
        let image = drawFolder {
            let dark = NSAppearance.currentDrawing().bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let accent = accent.usingColorSpace(.sRGB) ?? accent
            let selection = selection.usingColorSpace(.sRGB) ?? selection
            func tone(_ fraction: CGFloat) -> NSColor {
                accent.blended(withFraction: fraction, of: selection) ?? accent
            }
            let highlight = accent.blended(withFraction: dark ? 0.2 : 0.58, of: .white) ?? selection
            return (tone(dark ? 0.68 : 0.04), highlight, tone(dark ? 0.42 : 0.14), accent.withAlphaComponent(0.68))
        }
        image.cacheMode = .never
        return image
    }

    private static func drawFolder(colors: @escaping () -> FolderColors) -> NSImage {
        NSImage(size: NSSize(width: 36, height: 28), flipped: false) { _ in
            let colors = colors()
            let tab = NSBezierPath()
            tab.move(to: .init(x: 1, y: 2))
            tab.line(to: .init(x: 1, y: 25))
            tab.curve(to: .init(x: 3, y: 27), controlPoint1: .init(x: 1, y: 26), controlPoint2: .init(x: 2, y: 27))
            tab.line(to: .init(x: 14, y: 27))
            tab.line(to: .init(x: 17, y: 23))
            tab.line(to: .init(x: 34, y: 23))
            tab.line(to: .init(x: 35, y: 2))
            tab.close()
            colors.tab.setFill()
            tab.fill()
            NSColor.white.withAlphaComponent(0.9).setFill()
            NSBezierPath(roundedRect: NSRect(x: 4, y: 16, width: 28, height: 5.5), xRadius: 1.5, yRadius: 1.5).fill()
            let front = NSBezierPath(roundedRect: NSRect(x: 0.7, y: 1, width: 34.6, height: 18.7), xRadius: 3.5, yRadius: 3.5)
            NSGradient(starting: colors.top, ending: colors.bottom)?.draw(in: front, angle: -65)
            colors.edge.setStroke()
            front.lineWidth = 0.7
            front.stroke()
            return true
        }
    }
}

final class FileMintPalette: Sendable {
    let accentNS: NSColor
    let selectionNS: NSColor
    let strongNS: NSColor
    let onStrongNS: NSColor

    // Swift 6.1–6.3 require the backing storage itself to be actor-isolated.
    @MainActor private var cachedFolderGlyph: NSImage?

    @MainActor var folderGlyph: NSImage {
        if let cachedFolderGlyph { return cachedFolderGlyph }
        let image = FileMintStyle.folderGlyph(accent: accentNS, selection: selectionNS)
        cachedFolderGlyph = image
        return image
    }

    // Decorations can be brighter than the selection fill without changing control contrast.
    private static let mintGlow = FileMintStyle.adaptive(0xC8F6E7, 0x16413C)
    var glowNS: NSColor { self === Self.mint ? Self.mintGlow : selectionNS }
    var glow: Color { Color(nsColor: glowNS) }
    var accent: Color { Color(nsColor: accentNS) }
    var selection: Color { Color(nsColor: selectionNS) }
    var strong: Color { Color(nsColor: strongNS) }
    var onStrong: Color { Color(nsColor: onStrongNS) }

    private init(accent: (UInt32, UInt32), selection: (UInt32, UInt32),
                 strong: (UInt32, UInt32), onStrongDark: UInt32) {
        accentNS = FileMintStyle.adaptive(accent.0, accent.1)
        selectionNS = FileMintStyle.adaptive(selection.0, selection.1)
        strongNS = FileMintStyle.adaptive(strong.0, strong.1)
        onStrongNS = FileMintStyle.adaptive(0xFFFFFF, onStrongDark)
    }

    private convenience init(rgb: UInt32) {
        let light = AppAccentPalette(rgb: rgb, dark: false)
        let dark = AppAccentPalette(rgb: rgb, dark: true)
        self.init(accent: (light.accent, dark.accent), selection: (light.selection, dark.selection),
                  strong: (light.strong, dark.strong), onStrongDark: dark.onStrong)
    }

    static let mint = FileMintPalette(accent: (0x3A8067, 0x98CBB0), selection: (0xE1ECE4, 0x354B3E),
                                    strong: (0x244D3B, 0xB5DDC3), onStrongDark: 0x1C3325)
    private static let blue = FileMintPalette(accent: (0x285E9D, 0x9DBFEC), selection: (0xDFEAF8, 0x30445E),
                                             strong: (0x1D426D, 0xADC9EF), onStrongDark: 0x192E48)
    private static let purple = FileMintPalette(accent: (0x694898, 0xC9AFE9), selection: (0xEDE5F7, 0x463654),
                                               strong: (0x503472, 0xD2B9F0), onStrongDark: 0x37254C)
    private static let amber = FileMintPalette(accent: (0x93521E, 0xEDB784), selection: (0xF6E8D9, 0x503D2D),
                                              strong: (0x723D15, 0xF2C59C), onStrongDark: 0x472B14)
    private static let teal = FileMintPalette(rgb: 0x087D86)
    private static let indigo = FileMintPalette(rgb: 0x4654AC)
    private static let moss = FileMintPalette(rgb: 0x5D721C)
    private static let coral = FileMintPalette(rgb: 0xBD503C)
    private static let rose = FileMintPalette(rgb: 0xAD3D74)
    private static let slate = FileMintPalette(rgb: 0x536B83)

    static func resolve(_ choice: AppAccentColor, customRGB: UInt32? = nil) -> FileMintPalette {
        switch choice {
        case .mint: .mint
        case .blue: .blue
        case .purple: .purple
        case .amber: .amber
        case .teal: .teal
        case .indigo: .indigo
        case .moss: .moss
        case .coral: .coral
        case .rose: .rose
        case .slate: .slate
        case .custom: customRGB.map { FileMintPalette(rgb: $0) } ?? .mint
        }
    }
}

/// The active accent is derived from the main app's committed preferences.
@MainActor
final class FileMintTheme: ObservableObject {
    static let shared = FileMintTheme()
    @Published private(set) var palette = FileMintPalette.mint
    private(set) var accentColor: AppAccentColor = .mint
    private var customRGB: UInt32?

    private init() {}

    func apply(_ preferences: FileMintPreferences) {
        let choice = preferences.accentColor
        let rgb = choice == .custom ? preferences.customAccentRGB : nil
        guard accentColor != choice || customRGB != rgb else { return }
        accentColor = choice
        customRGB = rgb
        palette = FileMintPalette.resolve(choice, customRGB: rgb)
    }
}

private struct FileMintPaletteKey: EnvironmentKey {
    static let defaultValue = FileMintPalette.mint
}

extension EnvironmentValues {
    var fileMintPalette: FileMintPalette {
        get { self[FileMintPaletteKey.self] }
        set { self[FileMintPaletteKey.self] = newValue }
    }
}

@MainActor
private struct FileMintThemeModifier: ViewModifier {
    @ObservedObject private var theme = FileMintTheme.shared

    func body(content: Content) -> some View {
        let palette = theme.palette
        content.environment(\.fileMintPalette, palette).tint(palette.accent)
            .textFieldStyle(MintTextFieldStyle())
    }
}

private struct MintTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<_Label>) -> some View {
        configuration.textFieldStyle(.plain).modifier(MintTextFieldFrame())
    }
}

private struct MintTextFieldFrame: ViewModifier {
    nonisolated init() {}

    @Environment(\.controlSize) private var size
    @Environment(\.isEnabled) private var enabled
    @FocusState private var editing: Bool

    func body(content: Content) -> some View {
        let focused = editing && enabled
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        content.focused($editing)
            .padding(.horizontal, 6).padding(.vertical, size == .large ? 6 : 4)
            .background(FileMintStyle.surface, in: shape)
            .overlay(MintFieldOutline(focused: focused, radius: 8))
    }
}

struct MintFieldOutline: View {
    @Environment(\.fileMintPalette) private var palette
    @Environment(\.controlActiveState) private var active
    @Environment(\.colorSchemeContrast) private var contrast
    let focused: Bool
    let radius: CGFloat

    var body: some View {
        let editing = focused && active == .key
        let increased = contrast == .increased
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .strokeBorder(editing ? palette.accent : increased ? FileMintStyle.muted : FileMintStyle.line,
                          lineWidth: FileMintStyle.outlineWidth(focused: editing, increased: increased))
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Keep AppKit's field editor, search buttons and scroll view intact. Only the
/// focus indication changes, and it never extends past the control's bounds.
final class MintFocusOutline: NSView {
    private let radius: CGFloat
    private var accent: NSColor?

    static func install(on control: NSView, radius: CGFloat = 6) {
        control.focusRingType = .none
        let indicator = MintFocusOutline(frame: control.bounds, radius: radius)
        indicator.autoresizingMask = [.width, .height]
        indicator.setAccessibilityElement(false)
        control.addSubview(indicator)
    }

    private init(frame: NSRect, radius: CGFloat) {
        self.radius = radius
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) { nil }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let center = NotificationCenter.default
        center.removeObserver(self)
        guard let window else { return }
        // A field can take focus before the first editing notification.
        for name in [NSWindow.didUpdateNotification, NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            center.addObserver(self, selector: #selector(refresh), name: name, object: window)
        }
        // NSScrollView tiles its own subviews and can leave an autoresizing
        // overlay at its initial zero size. Follow the viewport, not the text.
        if let scroll = superview as? NSScrollView {
            center.addObserver(self, selector: #selector(fitViewport), name: NSView.frameDidChangeNotification, object: scroll)
            fitViewport()
        }
        refresh()
    }

    @objc private func fitViewport() {
        if let superview { frame = superview.bounds }
    }

    @objc private func refresh() {
        let next = isFocused ? FileMintTheme.shared.palette.accentNS : nil
        if next != accent { accent = next; needsDisplay = true }
    }

    private var isFocused: Bool {
        guard let window, window.isKeyWindow, let responder = window.firstResponder else { return false }
        if let scroll = superview as? NSScrollView, let text = scroll.documentView as? NSTextView {
            return text.isEditable && responder === text
        }
        guard let control = superview as? NSControl, control.isEnabled else { return false }
        return responder === control || responder === control.currentEditor()
    }

    override func draw(_ dirtyRect: NSRect) {
        // Bezeled controls supply their own neutral edge. Text editors have
        // a borderless scroll view, so the same path draws both states.
        guard accent != nil || superview is NSScrollView else { return }
        let corner = superview is NSSearchField ? bounds.height / 2 : radius
        FileMintStyle.drawFieldOutline(in: bounds, radius: corner, accent: accent)
    }
}

/// A stationary wash behind the heading. The base stays opaque for readability.
struct MintCanvas: View {
    @Environment(\.fileMintPalette) private var palette
    @Environment(\.colorSchemeContrast) private var contrast
    var base = FileMintStyle.background
    var body: some View {
        base.overlay {
            if contrast != .increased {
                RadialGradient(colors: [palette.glow.opacity(0.84), palette.glow.opacity(0)],
                               center: UnitPoint(x: 0.25, y: 0), startRadius: 0, endRadius: 300)
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct MintSymbolTile: View {
    @Environment(\.fileMintPalette) private var palette
    let symbol: String
    let size: CGFloat

    var body: some View {
        let color = palette.strong
        let shape = RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
        Image(systemName: symbol)
            .font(.system(size: size * 0.51, weight: .semibold))
            .foregroundStyle(color).frame(width: size, height: size)
            .background {
                shape.fill(FileMintStyle.surface)
                    .shadow(color: FileMintStyle.shadow.opacity(0.10), radius: size * 0.08, y: size * 0.06)
                    .overlay(shape.fill(LinearGradient(colors: [color.opacity(0.04), color.opacity(0.17)],
                        startPoint: .topLeading, endPoint: .bottomTrailing)))
                    .overlay(shape.strokeBorder(color.opacity(0.16), lineWidth: 0.7))
            }
            .accessibilityHidden(true)
    }
}

struct MintKeycap: View {
    let text: String
    var compact = false

    var body: some View {
        Text(verbatim: text).font(.system(size: 10, weight: .medium, design: .monospaced))
            .foregroundStyle(FileMintStyle.muted)
            .padding(.horizontal, compact ? 3 : 5).frame(height: compact ? 16 : 20)
            .background {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(FileMintStyle.surface)
                    .shadow(color: FileMintStyle.line, radius: 0, y: 1)
            }
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(FileMintStyle.line, lineWidth: 0.7))
            .accessibilityHidden(true)
    }
}

struct MintButtonStyle: ButtonStyle {
    var primary = false
    @Environment(\.fileMintPalette) private var palette
    @Environment(\.isEnabled) private var enabled
    @Environment(\.isFocused) private var focused
    @Environment(\.controlActiveState) private var windowState
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        let increased = contrast == .increased
        let border = increased ? FileMintStyle.muted : FileMintStyle.line
        let active = focused && enabled && windowState == .key
        let edge = primary ? (hovered && enabled ? palette.onStrong.opacity(0.4) : Color.clear) : border
        configuration.label.font(.system(size: 12, weight: primary ? .semibold : .medium))
            .padding(.horizontal, 11).padding(.vertical, 5).frame(minHeight: 28)
            .foregroundStyle(configuration.role == .destructive ? Color.red : primary ? palette.onStrong : FileMintStyle.ink)
            .background {
                Capsule().fill(primary ? palette.strong : hovered && enabled ? FileMintStyle.soft : FileMintStyle.surface)
                    .shadow(color: FileMintStyle.shadow.opacity(primary ? 0.16 : 0.08), radius: 2, y: 1)
            }
            .overlay(Capsule().strokeBorder(
                active ? (primary ? palette.onStrong : palette.accent) : edge,
                lineWidth: FileMintStyle.outlineWidth(focused: active || primary, increased: increased))
                .allowsHitTesting(false))
            .contentShape(Capsule())
            .opacity(enabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
            .onHover { hovered = $0 }
    }
}

/// Settings lists render their focus indicator on the current row.
struct MintRowFocusEffect: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(macOS 14.0, *) {
            content.focusEffectDisabled()
        } else {
            content
        }
    }
}

struct MintSelectionOutline: View {
    @Environment(\.fileMintPalette) private var palette
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.controlActiveState) private var windowState
    let selected: Bool
    let focused: Bool
    let radius: CGFloat

    var body: some View {
        let active = focused && windowState == .key
        if selected || active {
            let increased = contrast == .increased
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(palette.accent.opacity(active || increased ? 1 : 0.28),
                              lineWidth: FileMintStyle.outlineWidth(focused: active, increased: increased))
                .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

struct MintSelectionRowStyle: ButtonStyle {
    @Environment(\.fileMintPalette) private var palette
    let selected: Bool
    @Environment(\.isFocused) private var focused
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(selected ? palette.selection : hovered ? FileMintStyle.soft : Color.clear,
                        in: RoundedRectangle(cornerRadius: FileMintStyle.rowRadius, style: .continuous))
            .overlay(MintSelectionOutline(selected: selected, focused: focused, radius: FileMintStyle.rowRadius))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .onHover { hovered = $0 }
    }
}

extension View {
    @MainActor func fileMintTheme() -> some View {
        modifier(FileMintThemeModifier())
    }

    func settingsMenu(width: CGFloat? = 180) -> some View {
        self.labelsHidden().pickerStyle(.menu).controlSize(.small).tint(.primary)
            .fixedSize().frame(width: width, alignment: .trailing)
    }

    func mintSurface(padding: CGFloat = 14) -> some View {
        self.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            .mintContainer()
    }

    /// Apply shadows to the surface only, never to text, controls or scrollers.
    func mintContainer() -> some View {
        let shape = RoundedRectangle(cornerRadius: FileMintStyle.radius, style: .continuous)
        return background {
            shape.fill(FileMintStyle.surface)
                .shadow(color: FileMintStyle.shadow.opacity(0.065), radius: 5, y: 2)
        }
        .overlay(shape.strokeBorder(FileMintStyle.line, lineWidth: 0.7).allowsHitTesting(false))
    }

    func mintPopover() -> some View {
        let shape = RoundedRectangle(cornerRadius: FileMintStyle.radius, style: .continuous)
        return background {
            MintCanvas(base: FileMintStyle.surface)
                .clipShape(shape)
                .shadow(color: .black.opacity(0.20), radius: 9, y: 3)
        }
        .overlay(shape.strokeBorder(FileMintStyle.line).allowsHitTesting(false))
    }

    func mintPill() -> some View {
        background {
            Capsule().fill(FileMintStyle.surface)
                .shadow(color: FileMintStyle.shadow.opacity(0.09), radius: 2, y: 1)
        }
        .overlay(Capsule().strokeBorder(FileMintStyle.line, lineWidth: 0.7).allowsHitTesting(false))
    }
}

struct MintPanelHeading: View {
    let title: String
    var subtitle: String? = nil
    let symbol: String
    var group: String? = nil
    @Environment(\.fileMintPalette) private var palette

    var body: some View {
        HStack(spacing: 12) {
            MintSymbolTile(symbol: symbol, size: group == nil ? 40 : 46)
            VStack(alignment: .leading, spacing: 4) {
                if let group {
                    Text(group).font(.system(size: 11, weight: .semibold)).foregroundStyle(palette.strong)
                }
                Text(title).font(.system(size: 25, weight: .bold)).tracking(-0.55)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle).font(.system(size: 12)).foregroundStyle(FileMintStyle.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

struct SettingsSectionTitle: View {
    let title: String
    var body: some View {
        Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(FileMintStyle.ink)
            .accessibilityAddTraits(.isHeader)
    }
}

struct SettingsInsertionIndicator: View {
    @Environment(\.fileMintPalette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            Circle().frame(width: 8, height: 8)
            Rectangle().frame(height: 2)
        }
        .foregroundStyle(palette.accent)
        .padding(.horizontal, 12)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// A functional preference group shared by settings pages, not a persistence layer.
struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SettingsSectionTitle(title: title)
            VStack(alignment: .leading, spacing: 8) { content }.mintSurface(padding: 12)
        }
    }
}

struct SmallSettingsSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(isOn: configuration.$isOn) { configuration.label }
            .toggleStyle(.switch).controlSize(.small)
    }
}

struct PreferenceRow<Control: View>: View {
    let title: String
    var detail: String? = nil
    @ViewBuilder var control: Control
    var body: some View {
        HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.system(size: 13))
                if let detail { Text(detail).font(.system(size: 11)).foregroundStyle(FileMintStyle.muted).fixedSize(horizontal: false, vertical: true) }
            }.frame(maxWidth: .infinity, alignment: .leading)
            control
        }.padding(.vertical, 2)
    }
}

struct FinderMenuSection<Content: View>: View {
    let language: AppLanguage
    @ViewBuilder var content: Content
    var body: some View {
        SettingsSection(title: language.resolved() == .chinese ? "Finder 菜单" : "Finder Menu") { content }
    }
}

struct CreationPlacementPicker: View {
    @Binding var selection: CreationMenuPlacement
    let language: AppLanguage
    let label: String
    var body: some View {
        Picker(label, selection: $selection) {
            Text(language.resolved() == .chinese ? "隐藏" : "Hidden").tag(CreationMenuPlacement.hidden)
            Text(FileMintStrings.text(.toolMainMenu, language: language)).tag(CreationMenuPlacement.main)
            Text(language.resolved() == .chinese ? "二级菜单" : "Submenu").tag(CreationMenuPlacement.submenu)
        }.settingsMenu(width: language.resolved() == .chinese ? 106 : 124).accessibilityLabel(label)
    }
}

extension CreationMenuAction {
    func detail(_ language: AppLanguage) -> String {
        let pair: (String, String)
        switch self {
        case .newFile: pair = ("Choose a name, format and content before creating.", "填写文件名、格式和内容后创建")
        case .clipboardText: pair = ("Read clipboard text once and confirm before creating.", "读取一次剪贴板文字，确认后创建")
        case .clipboardImage: pair = ("Save one clipboard image as PNG or JPEG.", "将剪贴板中的单张图片保存为 PNG 或 JPEG")
        }
        return language.resolved() == .chinese ? pair.1 : pair.0
    }
}

enum InterfaceText {
    case fileCreation, preferences, localOnly, useTools, menuSettings, finderTip, preview, original
    case parameters, keepOriginal, previewMissing, allImages, outputSize, start, more, chooseImages
    case resourceSubtitle, generalSubtitle, creationSubtitle, typesSubtitle, foldersSubtitle, filesSubtitle
    case interface, enabledFinder, disabledFinder, selectedImages, textResult, reduceWithoutUpscale
    case busy, pixelWidth, pixelHeight, fitting, inFinder, menuBarHint, menuEnabled, prepared
    func text(_ language: AppLanguage) -> String {
        let pair: (String, String) = switch self {
        case .fileCreation: ("File Creation", "文件创建")
        case .preferences: ("Preferences", "偏好设置")
        case .localOnly: ("Processed on your Mac", "只在你的 Mac 上处理")
        case .useTools: ("Use Tools", "使用工具")
        case .menuSettings: ("Finder Menu Settings", "Finder 菜单设置")
        case .finderTip: ("Select images in Finder and choose Resource Tools from the context menu.", "也可以在 Finder 中选中图片，右键选择「资源工具」直接开始。")
        case .preview: ("Preview", "预览")
        case .original: ("Original", "原图")
        case .parameters: ("Options", "处理参数")
        case .keepOriginal: ("Originals stay unchanged", "原文件始终保留")
        case .previewMissing: ("Preview unavailable", "暂时无法预览")
        case .allImages: ("Images", "图片列表")
        case .outputSize: ("Output dimensions", "输出尺寸")
        case .start: ("Process images", "处理图片")
        case .more: ("Details and limits", "更多说明与限制")
        case .chooseImages: ("Choose images to process", "选择要处理的图片")
        case .resourceSubtitle: ("Process images and choose which tools appear in Finder.", "在本机处理图像，并选择 Finder 中可用的操作。")
        case .generalSubtitle: ("Set the appearance, startup behavior and global shortcuts.", "设置外观、应用启动方式和全局快捷键。")
        case .creationSubtitle: ("Choose Finder actions, how to handle duplicates and what happens after creation.", "设置 Finder 新建入口、重名处理方式和创建后的动作。")
        case .typesSubtitle: ("Set up templates, filename rules and initial content.", "管理模板、文件名规则和初始内容。")
        case .foldersSubtitle: ("Choose where FileMint appears in Finder.", "选择 FileMint 菜单在 Finder 中的显示位置。")
        case .filesSubtitle: ("Configure Finder actions for selected files and folders.", "配置所选文件和文件夹的 Finder 操作。")
        case .interface: ("Interface", "界面")
        case .enabledFinder: ("Finder extension enabled", "Finder 扩展已启用")
        case .disabledFinder: ("Set up Finder extension", "设置 Finder 扩展")
        case .selectedImages: ("Selected images", "选中的图片")
        case .textResult: ("Recognized text", "识别结果")
        case .reduceWithoutUpscale: ("Keeps proportions. Never enlarges the original.", "保持比例，不放大原图。")
        case .busy: ("Finish or close the current operation first.", "请先完成或关闭当前操作。")
        case .pixelWidth: ("Common width (px)", "统一宽度（像素）")
        case .pixelHeight: ("Common height (px)", "统一高度（像素）")
        case .fitting: ("Centered on a transparent square", "居中适配透明方形")
        case .inFinder: ("Show in Finder", "在 Finder 中显示")
        case .menuBarHint: ("Quick access to creation and settings.", "随时新建文件，快速打开设置。")
        case .menuEnabled: ("Show Resource Tools in Finder", "在 Finder 中显示资源工具")
        case .prepared: ("Ready when you are.", "准备好了，随手新建。")
        }
        return language.resolved() == .chinese ? pair.1 : pair.0
    }
}
