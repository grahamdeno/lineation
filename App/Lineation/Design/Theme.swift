import SwiftUI
import UIKit

/// Colors and type from docs/design-system/tokens.json.
enum Theme {
    static func dynamic(_ light: UInt32, _ dark: UInt32) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) }
    }

    // Plum ink (chosen 2026-12-07): graphite neutrals, near-black buttons, and plum as the color of the poems.

    /// The page. In light mode it can follow the time of day (dawn, day, dusk, night), in grays only.
    static let ground = UIColor { t in
        if t.userInterfaceStyle == .dark { return UIColor(hex: 0x0E0F11) }
        return UIColor(hex: PaperTime.lightGround(at: Date()))
    }
    static let surface = dynamic(0xFFFFFF, 0x191A1D)
    static let groundDeep = dynamic(0xEBEBED, 0x08090B)
    static let text = dynamic(0x111214, 0xEDEDEF)
    /// With Increase Contrast on, secondary text, rules and control edges get stronger.
    static func contrasted(_ light: UInt32, _ dark: UInt32, high hl: UInt32, _ hd: UInt32) -> UIColor {
        UIColor { t in
            let high = t.accessibilityContrast == .high
            if t.userInterfaceStyle == .dark { return UIColor(hex: high ? hd : dark) }
            return UIColor(hex: high ? hl : light)
        }
    }
    static let textSecondary = contrasted(0x5D5F64, 0xA2A4AA, high: 0x3F4146, 0xC4C6CC)
    static let rule = contrasted(0xE3E3E5, 0x2A2B2F, high: 0x9A9CA1, 0x6E7076)
    static let controlBorder = contrasted(0x7A7C82, 0x6E7076, high: 0x4A4C52, 0xA2A4AA)
    /// Accent text and marks: plum.
    static let accent = dynamic(0x4F2463, 0xA891D6)
    /// Filled buttons: near-black by day, a mid plum at night (3:1 against the page, white text 5.6:1).
    static let accentFill = dynamic(0x17171A, 0x8552A3)
    static let onAccent = UIColor.white
    static let highlight = dynamic(0xEDE4F2, 0x3A2A45)
    /// The poems themselves are set in plum ink.
    static let poemInk = dynamic(0x4A1C5C, 0xD8C6EA)

    /// The poem typeface (Newsreader), sized by Dynamic Type.
    static func poemFont(_ style: UIFont.TextStyle = .body, weight: UIFont.Weight = .regular) -> UIFont {
        Fonts.newsreader(style: style, weight: weight == .medium ? 500 : (weight == .semibold ? 600 : 400))
    }

    /// The poem typeface at a fixed size, for pressed cards and titles.
    static func serif(_ size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        Fonts.newsreader(size, weight: weight == .medium ? 500 : (weight == .semibold ? 600 : (weight == .bold ? 700 : 400)))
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
    static let lnInk = Color(uiColor: Theme.poemInk)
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
            .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Color.lnText : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(selected ? Color.lnText : Color.lnBorder, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 8))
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
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.lnAccentFill))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// A word used as a button: at least 44 by 44 points to tap, whatever the text size.
struct TextActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Cover colors for notebooks: muted cloth tones, so the one accent stays the only color that means "act".
/// A cover is decoration; the notebook's name is always shown with it.
enum NotebookCover: String, CaseIterable, Identifiable {
    case stone, slate, moss, sea, plum, ink
    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    /// Reads a stored cover name. Linen and Ochre (build 1007) became Stone and Sea when browns were dropped.
    static func named(_ name: String) -> NotebookCover? {
        switch name {
        case "linen": return .stone
        case "ochre": return .sea
        default: return NotebookCover(rawValue: name)
        }
    }

    var color: Color {
        switch self {
        case .stone: return Color(uiColor: Theme.dynamic(0xB9BBC0, 0x7D8086))
        case .slate: return Color(uiColor: Theme.dynamic(0x6F7D8C, 0x8A98A8))
        case .moss: return Color(uiColor: Theme.dynamic(0x6E7F5B, 0x8FA27A))
        case .sea: return Color(uiColor: Theme.dynamic(0x4E7C7A, 0x6FA29F))
        case .plum: return Color(uiColor: Theme.dynamic(0x6A3A7C, 0x9C78B0))
        case .ink: return Color(uiColor: Theme.dynamic(0x24262B, 0x5E6270))
        }
    }
}

/// The light-mode page steps through four grays across the day, if the writer leaves it on. Never a tint.
enum PaperTime {
    static var enabled: Bool { UserDefaults.standard.object(forKey: "paperFollowsDay") as? Bool ?? true }

    enum Step: String { case dawn, day, dusk, night }

    static func step(at date: Date, calendar: Calendar = .current) -> Step {
        switch calendar.component(.hour, from: date) {
        case 5..<9: return .dawn
        case 9..<17: return .day
        case 17..<20: return .dusk
        default: return .night
        }
    }

    static func lightGround(at date: Date) -> UInt32 {
        guard enabled else { return 0xF6F6F6 }
        switch step(at: date) {
        case .dawn: return 0xF8F8F7
        case .day: return 0xF6F6F6
        case .dusk: return 0xF0F0F2
        case .night: return 0xEBEBEE
        }
    }
}
