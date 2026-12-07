import UIKit

enum PressStyle: String, CaseIterable, Identifiable {
    case letterpress, night, plain, sea, blush
    var id: String { rawValue }
    var title: String {
        switch self {
        case .letterpress: return "Letterpress"
        case .night: return "Night"
        case .plain: return "Plain"
        case .sea: return "Sea"
        case .blush: return "Blush"
        }
    }
    /// Plain is free in every format. Letterpress, Night, Sea and Blush come with the one-time unlock
    /// ($5.99, approved 2026-12-03).
    var needsUnlock: Bool { self != .plain }

    var ground: UIColor {
        switch self {
        case .letterpress: return UIColor(hex: 0xF6F3EC)
        case .night: return UIColor(hex: 0x1F2430)
        case .plain: return .white
        case .sea: return UIColor(hex: 0xE4EEF0)
        case .blush: return UIColor(hex: 0xF6E7E2)
        }
    }
    var ink: UIColor {
        switch self {
        case .night: return UIColor(hex: 0xF6F3EC)
        case .sea: return UIColor(hex: 0x12343B)
        case .blush: return UIColor(hex: 0x3A1F1A)
        default: return UIColor(hex: 0x1F2430)
        }
    }
    var secondary: UIColor {
        switch self {
        case .night: return UIColor(hex: 0xA7ADB8)
        case .sea: return UIColor(hex: 0x3F5F66)
        case .blush: return UIColor(hex: 0x6E4A42)
        default: return UIColor(hex: 0x5E6472)
        }
    }
    var rule: UIColor {
        switch self {
        case .letterpress: return UIColor(hex: 0xB3261E)
        case .night: return UIColor(hex: 0xE8675C)
        case .plain: return UIColor(hex: 0x1F2430)
        case .sea: return UIColor(hex: 0x2B7A8A)
        case .blush: return UIColor(hex: 0xB3261E)
        }
    }
}

/// The typeface on a pressed card. Newsreader is free; the others come with the unlock.
enum PressFont: String, CaseIterable, Identifiable {
    case newsreader, typewriter, sans
    var id: String { rawValue }
    var title: String {
        switch self {
        case .newsreader: return "Serif"
        case .typewriter: return "Typewriter"
        case .sans: return "Sans"
        }
    }
    var needsUnlock: Bool { self != .newsreader }

    func font(_ size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        switch self {
        case .newsreader:
            return Theme.serif(size, weight: weight)
        case .typewriter:
            let name = weight == .regular ? "AmericanTypewriter" : "AmericanTypewriter-Semibold"
            return UIFont(name: name, size: size * 0.94) ?? UIFont.monospacedSystemFont(ofSize: size * 0.9, weight: weight)
        case .sans:
            return UIFont.systemFont(ofSize: size * 0.95, weight: weight)
        }
    }
}

enum PressFormat: String, CaseIterable, Identifiable {
    case story, square, pdfPage
    var id: String { rawValue }
    var title: String {
        switch self {
        case .story: return "Story"
        case .square: return "Square"
        case .pdfPage: return "PDF page"
        }
    }
    /// The card's size in points. Images render at 2x free and 3x unlocked (a full 1080 by 1920 Story).
    var size: CGSize {
        switch self {
        case .story: return CGSize(width: 360, height: 640)
        case .square: return CGSize(width: 360, height: 360)
        case .pdfPage: return CGSize(width: 612, height: 792)
        }
    }
    var margins: UIEdgeInsets {
        switch self {
        case .story: return UIEdgeInsets(top: 64, left: 36, bottom: 44, right: 36)
        case .square: return UIEdgeInsets(top: 32, left: 32, bottom: 28, right: 32)
        case .pdfPage: return UIEdgeInsets(top: 72, left: 72, bottom: 60, right: 72)
        }
    }
    var largestPoemSize: CGFloat {
        switch self {
        case .story: return 22
        case .square: return 18
        case .pdfPage: return 15
        }
    }
    /// Lines aren't shrunk below this just to avoid wrapping; a longer line wraps with a hanging indent instead.
    var smallestUnwrappedSize: CGFloat {
        switch self {
        case .story: return 14
        case .square: return 12
        case .pdfPage: return 11
        }
    }
    /// Where the poem sits in the space it doesn't fill: 0 is top, 0.5 is centered.
    /// Images sit a little above center, like a printed broadside. PDF pages start at the top.
    var verticalPlacement: CGFloat { self == .pdfPage ? 0 : 0.4 }
    var isPDF: Bool { self == .pdfPage }
}

struct PressOptions: Equatable {
    var showName = true
    var showDate = true
    var showCredit = true
    var name = ""
    var font: PressFont = .newsreader
    var ornament: StanzaOrnament = .space
}

/// A printer's mark set on the blank line between stanzas. The poem's text keeps its plain blank line.
enum StanzaOrnament: String, CaseIterable, Identifiable {
    case space, dots, star, rule, fleuron
    var id: String { rawValue }
    var title: String { self == .space ? "Space only" : rawValue.capitalized }
    /// What's drawn on the stanza break, or nil for empty space.
    var glyph: String? {
        switch self {
        case .space: return nil
        case .dots: return "\u{00B7}   \u{00B7}   \u{00B7}"
        case .star: return "\u{273B}"
        case .rule: return "\u{2500}\u{2500}\u{2500}\u{2500}"
        case .fleuron: return "\u{2766}"
        }
    }
    static var current: StanzaOrnament {
        StanzaOrnament(rawValue: UserDefaults.standard.string(forKey: "stanzaOrnament") ?? "") ?? .space
    }
}

struct CardContent: Equatable {
    var title: String
    /// Lines in order; "" is a stanza break.
    var lines: [String]
    var firstWritten: Date
}

/// Lays out and draws a pressed card. Line breaks are kept exactly; a wrapped line gets a hanging indent.
enum PressCard {
    static let smallestPoemSize: CGFloat = 7
    static let credit = "Pressed with Lineation"

    struct Layout: Equatable {
        var poemSize: CGFloat
        var fits: Bool
    }

    static func dateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return "First written " + f.string(from: date)
    }

    static func poemString(_ lines: [String], size: CGFloat, color: UIColor,
                           font: PressFont = .newsreader, breathColor: UIColor? = nil,
                           ornament: StanzaOrnament = .space) -> NSAttributedString {
        let para = NSMutableParagraphStyle()
        para.headIndent = size * 1.2
        para.firstLineHeadIndent = 0
        para.lineHeightMultiple = 1.18
        para.lineBreakMode = .byWordWrapping
        let mark = ornament.glyph
        let text = lines.map { $0.trimmingCharacters(in: .whitespaces).isEmpty ? (mark ?? " ") : $0 }.joined(separator: "\n")
        let out = NSMutableAttributedString(string: text, attributes: [
            .font: font.font(size), .foregroundColor: color, .paragraphStyle: para,
        ])
        // Stanza marks sit centered and faint on the blank line, in the poem's own type size, so the layout barely moves.
        if let mark {
            let centered = NSMutableParagraphStyle()
            centered.setParagraphStyle(para)
            centered.alignment = .center
            centered.headIndent = 0
            var location = 0
            for line in lines {
                let length = (line.trimmingCharacters(in: .whitespaces).isEmpty ? mark : line).utf16.count
                if line.trimmingCharacters(in: .whitespaces).isEmpty {
                    let r = NSRange(location: location, length: length)
                    out.addAttributes([.paragraphStyle: centered, .foregroundColor: breathColor ?? color.withAlphaComponent(0.45)], range: r)
                }
                location += length + 1
            }
        }
        // Breath marks print faintly.
        let ns = text as NSString
        var search = NSRange(location: 0, length: ns.length)
        while search.length > 0 {
            let r = ns.range(of: Breath.mark, options: [], range: search)
            if r.location == NSNotFound { break }
            out.addAttribute(.foregroundColor, value: breathColor ?? color.withAlphaComponent(0.45), range: r)
            search = NSRange(location: r.location + r.length, length: ns.length - r.location - r.length)
        }
        return out
    }

    static func titleString(_ title: String, size: CGFloat, color: UIColor, font: PressFont = .newsreader) -> NSAttributedString {
        let para = NSMutableParagraphStyle()
        para.lineBreakMode = .byWordWrapping
        return NSAttributedString(string: title, attributes: [
            .font: font.font(size, weight: .medium), .foregroundColor: color, .paragraphStyle: para,
        ])
    }

    static func height(_ s: NSAttributedString, width: CGFloat) -> CGFloat {
        guard s.length > 0 else { return 0 }
        return ceil(s.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                   options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height)
    }

    static func widestLine(_ lines: [String], size: CGFloat, font pressFont: PressFont = .newsreader) -> CGFloat {
        let font = pressFont.font(size)
        return lines.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
    }

    static func footerLines(_ content: CardContent, options: PressOptions) -> [(String, Bool)] {
        var out: [(String, Bool)] = []
        let name = options.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if options.showName, !name.isEmpty { out.append((name, true)) }
        if options.showDate { out.append((dateText(content.firstWritten), false)) }
        return out
    }

    static func footerHeight(_ content: CardContent, options: PressOptions, scale k: CGFloat) -> CGFloat {
        let lines = footerLines(content, options: options)
        var h: CGFloat = 0
        if !lines.isEmpty { h += 14 * k + CGFloat(lines.count) * 17 * k }
        if options.showCredit { h += 16 * k }
        return h
    }

    /// The largest poem size that fits the card, down to the smallest readable size.
    /// A PDF runs onto as many pages as the poem needs, so it always fits.
    static func layout(_ content: CardContent, format: PressFormat, options: PressOptions) -> Layout {
        if format == .pdfPage { return Layout(poemSize: pdfPoemSize(content, options: options), fits: true) }
        let size = format.size
        let m = format.margins
        let width = size.width - m.left - m.right
        let k = size.width / 360
        let available = size.height - m.top - m.bottom - footerHeight(content, options: options, scale: k)
        // Largest size at which every line fits on one line, so the writer's line breaks read as written.
        var s = format.largestPoemSize
        while s > format.smallestUnwrappedSize && widestLine(content.lines, size: s, font: options.font) > width {
            s -= 0.5
        }
        while s >= smallestPoemSize {
            let title = titleString(content.title, size: s * 1.6, color: .black, font: options.font)
            let titleH = height(title, width: width)
            let gap = content.title.isEmpty ? 0 : s * 1.2
            let poemH = height(poemString(content.lines, size: s, color: .black, font: options.font, ornament: options.ornament), width: width)
            if titleH + gap + poemH <= available { return Layout(poemSize: s, fits: true) }
            s -= 0.5
        }
        return Layout(poemSize: smallestPoemSize, fits: false)
    }

    /// Draws a Story or Square card, or the first page of a PDF, into the current UIKit graphics context.
    static func draw(_ content: CardContent, style: PressStyle, format: PressFormat, options: PressOptions) {
        if format == .pdfPage {
            drawPDFPage(0, of: pdfLayout(content, options: options), content: content, style: style, options: options)
            return
        }
        let size = format.size
        let m = format.margins
        let width = size.width - m.left - m.right
        let k = size.width / 360
        style.ground.setFill()
        UIRectFill(CGRect(origin: .zero, size: size))

        let lay = layout(content, format: format, options: options)
        let footerTop = size.height - m.bottom - footerHeight(content, options: options, scale: k)
        let title = titleString(content.title, size: lay.poemSize * 1.6, color: style.ink, font: options.font)
        let titleH = content.title.isEmpty ? 0 : height(title, width: width)
        let gap = content.title.isEmpty ? 0 : lay.poemSize * 1.2
        let poem = poemString(content.lines, size: lay.poemSize, color: style.ink, font: options.font, breathColor: style.secondary,
                              ornament: options.ornament)
        let poemH = height(poem, width: width)
        let spare = max(0, footerTop - m.top - titleH - gap - poemH - 16 * k)
        var y = m.top + (lay.fits ? spare * format.verticalPlacement : 0)
        if !content.title.isEmpty {
            title.draw(with: CGRect(x: m.left, y: y, width: width, height: titleH + 2),
                       options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
            y += titleH + gap
        }
        poem.draw(with: CGRect(x: m.left, y: y, width: width, height: max(0, footerTop - y)),
                  options: [.usesLineFragmentOrigin, .usesFontLeading, .truncatesLastVisibleLine], context: nil)
        drawFooter(content, style: style, options: options, scale: k, x: m.left, y: footerTop, width: width)
    }

    /// The rule, the writer's name, the first-written date and the credit line.
    static func drawFooter(_ content: CardContent, style: PressStyle, options: PressOptions,
                           scale k: CGFloat, x: CGFloat, y: CGFloat, width: CGFloat) {
        var fy = y
        let lines = footerLines(content, options: options)
        if !lines.isEmpty {
            style.rule.setFill()
            UIRectFill(CGRect(x: x, y: fy, width: width, height: 2 * k))
            fy += 12 * k
            for (text, strong) in lines {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: (strong ? 13 : 12) * k, weight: strong ? .semibold : .regular),
                    .foregroundColor: strong ? style.ink : style.secondary,
                ]
                (text as NSString).draw(at: CGPoint(x: x, y: fy), withAttributes: attrs)
                fy += 17 * k
            }
        }
        if options.showCredit {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 10 * k, weight: .regular), .foregroundColor: style.secondary,
            ]
            (credit as NSString).draw(at: CGPoint(x: x, y: fy + 2 * k), withAttributes: attrs)
        }
    }

    // MARK: Multi-page PDF

    /// Pages of a PDF: each page holds blocks of lines (a stanza, or part of one that's longer than a page).
    struct PDFLayout: Equatable {
        var poemSize: CGFloat
        var pages: [[[String]]]
    }

    static let pageNumberSpace: CGFloat = 28

    /// Largest size at which every line fits unwrapped on a page. A PDF never shrinks to fit its height.
    static func pdfPoemSize(_ content: CardContent, options: PressOptions) -> CGFloat {
        let f = PressFormat.pdfPage
        let width = f.size.width - f.margins.left - f.margins.right
        var s = f.largestPoemSize
        while s > f.smallestUnwrappedSize && widestLine(content.lines, size: s, font: options.font) > width { s -= 0.5 }
        return s
    }

    /// Splits press lines into stanzas at the "" stanza breaks.
    static func stanzas(_ lines: [String]) -> [[String]] {
        var out: [[String]] = [[]]
        for l in lines {
            if PoemText.isBlank(l) {
                if !(out.last?.isEmpty ?? true) { out.append([]) }
            } else {
                out[out.count - 1].append(l)
            }
        }
        return out.filter { !$0.isEmpty }
    }

    /// Lays the poem across pages. Stanzas stay together when they fit on a page; a stanza longer than a
    /// page continues on the next. The name and date follow the last line, on a new page if needed.
    static func pdfLayout(_ content: CardContent, options: PressOptions) -> PDFLayout {
        let f = PressFormat.pdfPage
        let m = f.margins
        let width = f.size.width - m.left - m.right
        let s = pdfPoemSize(content, options: options)
        let usable = f.size.height - m.top - m.bottom - pageNumberSpace
        let titleH: CGFloat = content.title.isEmpty ? 0
            : height(titleString(content.title, size: s * 1.6, color: .black, font: options.font), width: width) + s * 1.2
        let gap = s * 1.4
        func h(_ lines: [String]) -> CGFloat { height(poemString(lines, size: s, color: .black, font: options.font), width: width) }

        var pages: [[[String]]] = [[]]
        var y = titleH
        for stanza in stanzas(content.lines) {
            var remaining = stanza
            while !remaining.isEmpty {
                let lead = pages[pages.count - 1].isEmpty ? 0 : gap
                let whole = h(remaining)
                if y + lead + whole <= usable {
                    pages[pages.count - 1].append(remaining)
                    y += lead + whole
                    remaining = []
                } else if whole <= usable && !pages[pages.count - 1].isEmpty {
                    // The stanza fits on a page of its own: start it on the next page.
                    pages.append([])
                    y = 0
                } else {
                    // Longer than a page: take the lines that fit and continue on the next page.
                    var take = 0
                    while take < remaining.count && y + lead + h(Array(remaining[0...take])) <= usable { take += 1 }
                    if take == 0 {
                        if pages[pages.count - 1].isEmpty { take = 1 } else { pages.append([]); y = 0; continue }
                    }
                    let part = Array(remaining[0..<take])
                    pages[pages.count - 1].append(part)
                    y += lead + h(part)
                    remaining = Array(remaining[take...])
                    if !remaining.isEmpty { pages.append([]); y = 0 }
                }
            }
        }
        let footerH = footerHeight(content, options: options, scale: 1)
        if footerH > 0 && y + 28 + footerH > usable + pageNumberSpace { pages.append([]) }
        return PDFLayout(poemSize: s, pages: pages)
    }

    static func drawPDFPage(_ index: Int, of layout: PDFLayout, content: CardContent, style: PressStyle, options: PressOptions) {
        let f = PressFormat.pdfPage
        let m = f.margins
        let width = f.size.width - m.left - m.right
        let s = layout.poemSize
        style.ground.setFill()
        UIRectFill(CGRect(origin: .zero, size: f.size))
        var y = m.top
        if index == 0 && !content.title.isEmpty {
            let title = titleString(content.title, size: s * 1.6, color: style.ink, font: options.font)
            let th = height(title, width: width)
            title.draw(with: CGRect(x: m.left, y: y, width: width, height: th + 2),
                       options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
            y += th + s * 1.2
        }
        let blocks = layout.pages[safe: index] ?? []
        for (i, block) in blocks.enumerated() {
            if i > 0 {
                // Blocks on one page are separate stanzas: the stanza mark sits centered in the gap.
                if let mark = options.ornament.glyph {
                    let para = NSMutableParagraphStyle()
                    para.alignment = .center
                    let a = NSAttributedString(string: mark, attributes: [
                        .font: UIFont.systemFont(ofSize: s * 0.8), .foregroundColor: style.secondary, .paragraphStyle: para,
                    ])
                    let mh = height(a, width: width)
                    a.draw(with: CGRect(x: m.left, y: y + (s * 1.4 - mh) / 2, width: width, height: mh + 2),
                           options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
                }
                y += s * 1.4
            }
            let text = poemString(block, size: s, color: style.ink, font: options.font, breathColor: style.secondary)
            let bh = height(text, width: width)
            text.draw(with: CGRect(x: m.left, y: y, width: width, height: bh + 2),
                      options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
            y += bh
        }
        if index == layout.pages.count - 1 {
            drawFooter(content, style: style, options: options, scale: 1, x: m.left, y: y + 28, width: width)
        }
        if layout.pages.count > 1 {
            let para = NSMutableParagraphStyle()
            para.alignment = .center
            let label = "\(index + 1) of \(layout.pages.count)" as NSString
            label.draw(in: CGRect(x: m.left, y: f.size.height - m.bottom + 12, width: width, height: 16), withAttributes: [
                .font: UIFont.systemFont(ofSize: 10), .foregroundColor: style.secondary, .paragraphStyle: para,
            ])
        }
    }

    static func image(_ content: CardContent, style: PressStyle, format: PressFormat,
                      options: PressOptions, scale: CGFloat) -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = scale
        f.opaque = true
        return UIGraphicsImageRenderer(size: format.size, format: f).image { _ in
            draw(content, style: style, format: format, options: options)
        }
    }

    /// A PDF with as many pages as the poem needs.
    static func pdf(_ content: CardContent, style: PressStyle, options: PressOptions) -> Data {
        let layout = pdfLayout(content, options: options)
        let bounds = CGRect(origin: .zero, size: PressFormat.pdfPage.size)
        return UIGraphicsPDFRenderer(bounds: bounds).pdfData { ctx in
            for i in layout.pages.indices {
                ctx.beginPage()
                drawPDFPage(i, of: layout, content: content, style: style, options: options)
            }
        }
    }
}
