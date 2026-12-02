import SwiftUI
import UIKit

/// The poem editor: a text view that keeps the writer's line breaks, wraps long lines with a hanging indent,
/// and shows line numbers on the left and estimated syllable counts on the right.
struct PoemTextView: UIViewRepresentable {
    @Binding var text: String
    @Binding var selection: NSRange
    var showNumbers: Bool
    var showSyllables: Bool
    var overrides: [String: Int]
    /// Moves the line holding the cursor to the margin.
    var onMoveToMargin: () -> Void = {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> PoemUITextView {
        let v = PoemUITextView()
        v.delegate = context.coordinator
        v.text = text
        v.accessibilityLabel = "Poem"
        context.coordinator.textView = v
        v.inputAccessoryView = context.coordinator.makeKeyboardBar()
        apply(to: v)
        return v
    }

    func updateUIView(_ v: PoemUITextView, context: Context) {
        context.coordinator.parent = self
        if v.text != text {
            v.text = text
        }
        apply(to: v)
    }

    private func apply(to v: PoemUITextView) {
        v.gutter.showNumbers = showNumbers
        v.gutter.showSyllables = showSyllables
        v.gutter.overrides = overrides
        v.updateInsets(numbers: showNumbers, syllables: showSyllables)
        v.applyStyle()
        v.refreshGutter()
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: PoemTextView
        weak var textView: PoemUITextView?
        init(_ parent: PoemTextView) { self.parent = parent }

        /// Stanza break, Move line to margin and Done, above the keyboard.
        func makeKeyboardBar() -> UIToolbar {
            let bar = UIToolbar(frame: CGRect(x: 0, y: 0, width: 320, height: 44))
            bar.tintColor = Theme.accent
            let stanza = UIBarButtonItem(title: "Stanza break", style: .plain, target: self, action: #selector(stanzaBreak))
            stanza.accessibilityIdentifier = "keyboardStanza"
            let margin = UIBarButtonItem(title: "Line to margin", style: .plain, target: self, action: #selector(moveToMargin))
            margin.accessibilityIdentifier = "keyboardMargin"
            let doneItem = UIBarButtonItem(title: "Done", style: .done, target: self, action: #selector(finishEditing))
            doneItem.accessibilityIdentifier = "keyboardDone"
            bar.items = [stanza, margin, UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil), doneItem]
            bar.sizeToFit()
            return bar
        }

        @objc func stanzaBreak() { textView?.insertStanzaBreak() }
        @objc func moveToMargin() { parent.onMoveToMargin() }
        @objc func finishEditing() { textView?.resignFirstResponder() }

        func textViewDidChange(_ tv: UITextView) {
            parent.text = tv.text
            (tv as? PoemUITextView)?.applyStyle()
            (tv as? PoemUITextView)?.refreshGutter()
        }

        func textViewDidChangeSelection(_ tv: UITextView) {
            let r = tv.selectedRange
            DispatchQueue.main.async { [weak self] in
                guard let self, self.parent.selection != r else { return }
                self.parent.selection = r
            }
        }
    }
}

final class PoemUITextView: UITextView {
    let gutter: GutterView
    private let ownedStorage: NSTextStorage
    private var lastGutterSize: CGSize = .zero

    /// Builds its own TextKit 1 stack, so the gutter can read line positions from the layout manager.
    init() {
        let storage = NSTextStorage()
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: CGSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        layout.addTextContainer(container)
        ownedStorage = storage
        gutter = GutterView()
        super.init(frame: .zero, textContainer: container)
        configure()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func configure() {
        backgroundColor = .clear
        textColor = Theme.text
        adjustsFontForContentSizeCategory = true
        alwaysBounceVertical = true
        keyboardDismissMode = .interactive
        autocapitalizationType = .sentences
        smartQuotesType = .yes
        smartDashesType = .no
        gutter.textView = self
        gutter.isUserInteractionEnabled = false
        gutter.isAccessibilityElement = false
        addSubview(gutter)
    }

    var poemFont: UIFont { Theme.poemFont(.body) }

    func updateInsets(numbers: Bool, syllables: Bool) {
        let insets = UIEdgeInsets(top: 12, left: numbers ? 44 : 20, bottom: 60, right: syllables ? 40 : 20)
        if textContainerInset != insets { textContainerInset = insets }
    }

    /// Hanging indent and type for the whole poem. Changing attributes keeps the cursor where it is.
    func applyStyle() {
        let font = poemFont
        let para = NSMutableParagraphStyle()
        para.headIndent = font.pointSize * 1.2
        para.firstLineHeadIndent = 0
        para.lineSpacing = 4
        para.paragraphSpacing = 6
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: Theme.text, .paragraphStyle: para]
        typingAttributes = attrs
        let full = NSRange(location: 0, length: textStorage.length)
        guard full.length > 0 else { return }
        let selected = selectedRange
        textStorage.beginEditing()
        textStorage.setAttributes(attrs, range: full)
        textStorage.endEditing()
        selectedRange = selected
    }

    /// Starts a new stanza: a blank line, or just a new line if the cursor is already on a blank one.
    func insertStanzaBreak() {
        let ns = text as NSString
        let loc = min(selectedRange.location, ns.length)
        let line = ns.substring(with: ns.paragraphRange(for: NSRange(location: loc, length: 0)))
        insertText(PoemText.isBlank(line.trimmingCharacters(in: .newlines)) ? "\n" : "\n\n")
    }

    func refreshGutter() {
        layoutGutterFrame()
        gutter.setNeedsDisplay()
    }

    private func layoutGutterFrame() {
        let size = CGSize(width: bounds.width, height: max(contentSize.height, bounds.height))
        if gutter.frame.size != size { gutter.frame = CGRect(origin: .zero, size: size) }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let size = CGSize(width: bounds.width, height: max(contentSize.height, bounds.height))
        if size != lastGutterSize {
            lastGutterSize = size
            refreshGutter()
        }
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        applyStyle()
        refreshGutter()
    }
}

/// Draws line numbers and syllable counts beside each line's first visual row.
final class GutterView: UIView {
    weak var textView: PoemUITextView?
    var showNumbers = true
    var showSyllables = true
    var overrides: [String: Int] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        contentMode = .redraw
        isOpaque = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func draw(_ rect: CGRect) {
        guard let tv = textView, showNumbers || showSyllables else { return }
        let lm = tv.layoutManager
        lm.ensureLayout(for: tv.textContainer)
        let text = tv.text as NSString
        guard text.length > 0 else { return }
        let inset = tv.textContainerInset
        let size = UIFont.preferredFont(forTextStyle: .caption1).pointSize
        let right = NSMutableParagraphStyle()
        right.alignment = .right
        let left = NSMutableParagraphStyle()
        left.alignment = .left
        let numberAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: size, weight: .regular),
            .foregroundColor: Theme.textSecondary, .paragraphStyle: right,
        ]
        let countAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: size, weight: .medium),
            .foregroundColor: Theme.textSecondary, .paragraphStyle: left,
        ]
        let rowHeight = size * 1.4
        var number = 0
        text.enumerateSubstrings(in: NSRange(location: 0, length: text.length), options: [.byParagraphs]) { sub, range, _, _ in
            let line = sub ?? ""
            guard !PoemText.isBlank(line), range.length > 0 else { return }
            number += 1
            let glyph = lm.glyphIndexForCharacter(at: range.location)
            var frag = lm.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            frag.origin.y += inset.top
            let y = frag.minY + max(0, (frag.height - rowHeight) / 2)
            guard y + rowHeight >= rect.minY, y <= rect.maxY else { return }
            if self.showNumbers {
                ("\(number)" as NSString).draw(in: CGRect(x: 4, y: y, width: inset.left - 14, height: rowHeight),
                                               withAttributes: numberAttrs)
            }
            if self.showSyllables {
                let n = Syllables.count(line: line, overrides: self.overrides)
                ("\(n)" as NSString).draw(in: CGRect(x: self.bounds.width - inset.right + 8, y: y,
                                                     width: inset.right - 10, height: rowHeight),
                                          withAttributes: countAttrs)
            }
        }
    }
}
