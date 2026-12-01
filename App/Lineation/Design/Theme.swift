import SwiftUI
import UIKit

/// Colors and type from docs/design-system/tokens.json.
enum Theme {
    static func dynamic(_ light: UInt32, _ dark: UInt32) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) }
    }

    static let ground = dynamic(0xF6F3EC, 0x161A22)
    static let surface = dynamic(0xFFFFFF, 0x1F2430)
    static let groundDeep = dynamic(0xECE7DC, 0x10131A)
    static let text = dynamic(0x1F2430, 0xECE6D8)
    static let textSecondary = dynamic(0x5E6472, 0xA7ADB8)
    static let rule = dynamic(0xDDD7CA, 0x2E3442)
    static let controlBorder = dynamic(0x8A8478, 0x6B7280)
    static let accent = dynamic(0xB3261E, 0xE8675C)
    /// Filled buttons. White text on it passes contrast in both modes.
    static let accentFill = dynamic(0xB3261E, 0xC0392B)
    static let onAccent = UIColor.white
    static let highlight = dynamic(0xF3D9D6, 0x4A2522)

    /// The serif used for poems, sized by Dynamic Type.
    static func poemFont(_ style: UIFont.TextStyle = .body, weight: UIFont.Weight = .regular) -> UIFont {
        let base = UIFont.preferredFont(forTextStyle: style)
        let sized = UIFont.systemFont(ofSize: base.pointSize, weight: weight)
        let desc = sized.fontDescriptor.withDesign(.serif) ?? sized.fontDescriptor
        return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: desc, size: base.pointSize))
    }

    /// A fixed-size serif, for pressed cards.
    static func serif(_ size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        let f = UIFont.systemFont(ofSize: size, weight: weight)
        return UIFont(descriptor: f.fontDescriptor.withDesign(.serif) ?? f.fontDescriptor, size: size)
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

extension Color {
    static let lnGround = Color(uiColor: Theme.ground)
    static let lnSurface = Color(uiColor: Theme.surface)
    static let lnGroundDeep = Color(uiColor: Theme.groundDeep)
    static let lnText = Color(uiColor: Theme.text)
    static let lnSecondary = Color(uiColor: Theme.textSecondary)
    static let lnRule = Color(uiColor: Theme.rule)
    static let lnBorder = Color(uiColor: Theme.controlBorder)
    static let lnAccent = Color(uiColor: Theme.accent)
    static let lnOnAccent = Color.white
    static let lnAccentFill = Color(uiColor: Theme.accentFill)
    static let lnHighlight = Color(uiColor: Theme.highlight)
}

/// A pill-shaped choice used for filters and editor toggles.
struct ChipStyle: ButtonStyle {
    var selected: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .foregroundStyle(selected ? Color.lnGround : Color.lnText)
            .background(Capsule().fill(selected ? Color.lnText : Color.clear))
            .overlay(Capsule().strokeBorder(selected ? Color.lnText : Color.lnBorder, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Capsule())
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .padding(.horizontal, 20)
            .frame(minHeight: 48)
            .frame(maxWidth: .infinity)
            .foregroundStyle(Color.lnOnAccent)
            .background(Capsule().fill(Color.lnAccentFill))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
