import AppKit

/// The four original named presets use FileMintPalette's exact sRGB pairs from
/// App/FileMint/DesignSystem.swift. Theme selection is local to the running lab.
enum PrototypeTheme: String, CaseIterable {
    case mint, blue, purple, amber

    var title: String {
        switch self {
        case .mint: "薄荷绿"
        case .blue: "海蓝"
        case .purple: "柔紫"
        case .amber: "琥珀"
        }
    }

    private typealias Pair = (light: UInt32, dark: UInt32)

    private var colors: (accent: Pair, selection: Pair, strong: Pair) {
        switch self {
        case .mint: ((0x3A8067, 0x98CBB0), (0xE1ECE4, 0x354B3E), (0x244D3B, 0xB5DDC3))
        case .blue: ((0x285E9D, 0x9DBFEC), (0xDFEAF8, 0x30445E), (0x1D426D, 0xADC9EF))
        case .purple: ((0x694898, 0xC9AFE9), (0xEDE5F7, 0x463654), (0x503472, 0xD2B9F0))
        case .amber: ((0x93521E, 0xEDB784), (0xF6E8D9, 0x503D2D), (0x723D15, 0xF2C59C))
        }
    }

    private func adaptive(_ pair: Pair) -> NSColor {
        NSColor(name: nil) { appearance in
            let rgb = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? pair.dark : pair.light
            return NSColor(srgbRed: CGFloat(rgb >> 16) / 255,
                           green: CGFloat((rgb >> 8) & 255) / 255, blue: CGFloat(rgb & 255) / 255, alpha: 1)
        }
    }

    var accent: NSColor { adaptive(colors.accent) }
    var selection: NSColor { adaptive(colors.selection) }
    var strong: NSColor { adaptive(colors.strong) }

    var swatchImage: NSImage {
        let image = NSImage(size: NSSize(width: 14, height: 14), flipped: false) { rect in
            self.accent.setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 2, dy: 2)).fill()
            return true
        }
        image.cacheMode = .never
        return image
    }

    /// Keep the 36×28 silhouette of FileMintStyle.folderGlyph. Its tab, face and
    /// edge derive their tones from the selected theme in the drawing appearance.
    var folderImage: NSImage {
        let image = NSImage(size: NSSize(width: 36, height: 28), flipped: false) { _ in
            let dark = NSAppearance.currentDrawing().bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            guard let accent = self.accent.usingColorSpace(.sRGB),
                  let selection = self.selection.usingColorSpace(.sRGB) else { return false }
            func tone(_ fraction: CGFloat) -> NSColor {
                accent.blended(withFraction: fraction, of: selection) ?? accent
            }
            let tab = NSBezierPath()
            tab.move(to: .init(x: 1, y: 2))
            tab.line(to: .init(x: 1, y: 25))
            tab.curve(to: .init(x: 3, y: 27), controlPoint1: .init(x: 1, y: 26), controlPoint2: .init(x: 2, y: 27))
            tab.line(to: .init(x: 14, y: 27))
            tab.line(to: .init(x: 17, y: 23))
            tab.line(to: .init(x: 34, y: 23))
            tab.line(to: .init(x: 35, y: 2))
            tab.close()
            tone(dark ? 0.64 : 0.22).setFill()
            tab.fill()

            let front = NSBezierPath(roundedRect: NSRect(x: 0.7, y: 1, width: 34.6, height: 20.5),
                                     xRadius: 2.8, yRadius: 2.8)
            NSGradient(starting: tone(dark ? 0.24 : 0.80), ending: tone(0.48))?.draw(in: front, angle: -65)
            accent.withAlphaComponent(0.72).setStroke()
            front.lineWidth = 0.7
            front.stroke()
            return true
        }
        image.cacheMode = .never
        return image
    }
}
