import CoreText
import SwiftUI
import UIKit

/// Newsreader (Open Font License), bundled, for poems and pressed cards. The interface uses the system font.
enum Fonts {
    static let regularName = "Newsreader16pt-Regular"
    static let italicName = "Newsreader16pt-Italic"
    private static let wghtAxis = 0x7767_6874 // 'wght'
    private static let opszAxis = 0x6F70_737A // 'opsz'

    static func register() {
        for name in ["Newsreader", "Newsreader-Italic"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    /// Newsreader at a size, weight (200 to 800) and optical size matched to the point size.
    /// Falls back to the system serif if the font isn't available.
    static func newsreader(_ size: CGFloat, weight: CGFloat = 400, italic: Bool = false) -> UIFont {
        guard let base = UIFont(name: italic ? italicName : regularName, size: size) else {
            let f = UIFont.systemFont(ofSize: size, weight: weight >= 600 ? .semibold : (weight >= 500 ? .medium : .regular))
            var d = f.fontDescriptor.withDesign(.serif) ?? f.fontDescriptor
            if italic, let i = d.withSymbolicTraits(.traitItalic) { d = i }
            return UIFont(descriptor: d, size: size)
        }
        let axes: [Int: CGFloat] = [wghtAxis: weight, opszAxis: min(max(size, 6), 72)]
        let desc = base.fontDescriptor.addingAttributes([
            UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): axes,
        ])
        return UIFont(descriptor: desc, size: size)
    }

    /// Newsreader sized for a Dynamic Type text style.
    static func newsreader(style: UIFont.TextStyle, weight: CGFloat = 400, italic: Bool = false) -> UIFont {
        let size = UIFont.preferredFont(forTextStyle: style).pointSize
        return newsreader(size, weight: weight, italic: italic)
    }

    static func uiStyle(_ style: Font.TextStyle) -> UIFont.TextStyle {
        switch style {
        case .largeTitle: return .largeTitle
        case .title: return .title1
        case .title2: return .title2
        case .title3: return .title3
        case .headline: return .headline
        case .subheadline: return .subheadline
        case .callout: return .callout
        case .footnote: return .footnote
        case .caption: return .caption1
        case .caption2: return .caption2
        default: return .body
        }
    }
}

extension Font {
    /// The poem typeface (Newsreader) for a Dynamic Type style.
    static func poem(_ style: Font.TextStyle, weight: CGFloat = 400, italic: Bool = false) -> Font {
        Font(Fonts.newsreader(style: Fonts.uiStyle(style), weight: weight, italic: italic) as CTFont)
    }

    /// The poem typeface at a fixed size, for display type like the welcome wordmark.
    static func poem(size: CGFloat, weight: CGFloat = 400, italic: Bool = false) -> Font {
        Font(Fonts.newsreader(size, weight: weight, italic: italic) as CTFont)
    }
}
