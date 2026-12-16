import SwiftUI
import UIKit

/// Poem lines set the way the editor sets them: a line that wraps continues indented under itself (a hanging
/// indent), and nothing is ever reflowed. Used everywhere a poem line appears outside the editor.
struct HangingText: UIViewRepresentable {
    /// One entry per line of the poem. An empty string is a stanza break.
    var lines: [Line]
    var style: UIFont.TextStyle = .body
    /// 0 shows every row; otherwise rows past this count are cut at a word break with an ellipsis.
    var maxRows = 0

    struct Line: Hashable {
        var text: String
        var italic = false
        /// A removed line: struck through, in the secondary gray.
        var removed = false
        /// An added line: on the highlight color.
        var added = false
        var color: UIColor? = nil
    }

    init(lines: [Line], style: UIFont.TextStyle = .body, maxRows: Int = 0) {
        self.lines = lines
        self.style = style
        self.maxRows = maxRows
    }

    init(_ texts: [String], style: UIFont.TextStyle = .body, italic: Bool = false, maxRows: Int = 0) {
        self.init(lines: texts.map { Line(text: $0, italic: italic) }, style: style, maxRows: maxRows)
    }

    func makeUIView(context: Context) -> UILabel {
        let label = UILabel()
        label.numberOfLines = maxRows
        label.adjustsFontForContentSizeCategory = true
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return label
    }

    func updateUIView(_ label: UILabel, context: Context) {
        label.numberOfLines = maxRows
        label.attributedText = Self.attributed(lines, style: style, truncates: maxRows > 0)
        label.lineBreakMode = maxRows > 0 ? .byTruncatingTail : .byWordWrapping
        label.accessibilityLabel = lines.map { line in
            line.removed ? "Removed: \(line.text)" : (line.added ? "Added: \(line.text)" : line.text)
        }.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UILabel, context: Context) -> CGSize? {
        let width = proposal.width ?? 320
        let fit = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: ceil(fit.height))
    }

    static func attributed(_ lines: [Line], style: UIFont.TextStyle, truncates: Bool = false) -> NSAttributedString {
        let out = NSMutableAttributedString()
        for (i, line) in lines.enumerated() {
            let font = Fonts.newsreader(style: style, italic: line.italic)
            let para = NSMutableParagraphStyle()
            let indent = min(font.pointSize * 1.2, 28)
            para.headIndent = indent
            para.firstLineHeadIndent = 0
            para.lineBreakMode = truncates ? .byTruncatingTail : .byWordWrapping
            para.lineBreakStrategy = .standard
            para.paragraphSpacing = line.text.isEmpty ? 0 : font.pointSize * 0.15
            var attrs: [NSAttributedString.Key: Any] = [
                .font: font, .paragraphStyle: para,
                .foregroundColor: line.removed ? Theme.textSecondary : (line.color ?? Theme.poemInk),
            ]
            if line.removed { attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
            if line.added { attrs[.backgroundColor] = Theme.highlight }
            // A stanza break is a short blank row, not a full line of space.
            let text = line.text.isEmpty ? " " : line.text
            if line.text.isEmpty { attrs[.font] = Fonts.newsreader(style: .caption2) }
            out.append(NSAttributedString(string: text + (i < lines.count - 1 ? "\n" : ""), attributes: attrs))
        }
        return out
    }
}
