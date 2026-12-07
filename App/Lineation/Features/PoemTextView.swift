import SwiftUI
import UIKit

/// What the editor shows beside and within the poem.
struct EditorDisplay: Equatable {
    var lineNumbers = true
    var syllables = true
    var rhymes = false
    var sound = false
}

/// The poem editor: a text view that keeps the writer's line breaks, wraps long lines with a hanging indent,
/// and shows line numbers, estimated syllable counts and rhyme letters in the margins.
struct PoemTextView: UIViewRepresentable {
    @Binding var text: String
    @Binding var selection: NSRange
    var display: EditorDisplay
    var overrides: [String: Int]
    /// Changing this number puts the cursor in the poem and raises the keyboard.
    var focusRequest: Int = 0
    /// Moves the line holding the cursor to the margin.
    var onMoveToMargin: () -> Void = {}
    /// Opens rhymes and sound-alikes for a word, with its range in the text.
    var onWords: (String, NSRange) -> Void = { _, _ in }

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
        if focusRequest != context.coordinator.lastFocusRequest {
            context.coordinator.lastFocusRequest = focusRequest
            DispatchQueue.main.async { _ = v.becomeFirstResponder() }
        }
    }

    private func apply(to v: PoemUITextView) {
        v.display = display
        v.overrides = overrides
        v.updateInsets()
        v.applyStyle()
        v.refreshGutter()
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: PoemTextView
        weak var textView: PoemUITextView?
        var lastFocusRequest = 0
        init(_ parent: PoemTextView) {
            self.parent = parent
            self.lastFocusRequest = parent.focusRequest
        }

        func makeKeyboardBar() -> UIToolbar {
            let bar = UIToolbar(frame: CGRect(x: 0, y: 0, width: 320, height: 44))
            bar.tintColor = Theme.accent
            let stanza = UIBarButtonItem(title: "Stanza", style: .plain, target: self, action: #selector(stanzaBreak))
            stanza.accessibilityLabel = "Stanza break"
            stanza.accessibilityIdentifier = "keyboardStanza"
            let words = UIBarButtonItem(title: "Rhymes", style: .plain, target: self, action: #selector(wordsForCursor))
            words.accessibilityLabel = "Rhymes and sound-alikes for this word"
            words.accessibilityIdentifier = "keyboardWords"
            let more = UIBarButtonItem(title: "More", image: nil, primaryAction: nil, menu: UIMenu(children: [
                UIAction(title: "Breath mark", image: UIImage(systemName: "pause")) { [weak self] _ in self?.breathMark() },
                UIAction(title: "Join with next line", image: UIImage(systemName: "arrow.turn.down.left")) { [weak self] _ in self?.joinLine() },
                UIAction(title: "Move line to margin", image: UIImage(systemName: "text.badge.minus")) { [weak self] _ in self?.parent.onMoveToMargin() },
            ]))
            more.accessibilityIdentifier = "keyboardMore"
            let doneItem = UIBarButtonItem(title: "Done", style: .done, target: self, action: #selector(finishEditing))
            doneItem.accessibilityIdentifier = "keyboardDone"
            let flex = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
            bar.items = [stanza, words, more, flex, doneItem]
            bar.sizeToFit()
            return bar
        }

        @objc func stanzaBreak() { textView?.insertStanzaBreak() }
        @objc func breathMark() { textView?.insertText(" \(Breath.mark) ") }
        @objc func finishEditing() { textView?.resignFirstResponder() }

        @objc func wordsForCursor() {
            guard let tv = textView, let found = tv.wordAtSelection() else { return }
            parent.onWords(found.0, found.1)
        }

        func joinLine() {
            guard let tv = textView,
                  let result = PoemEditing.joinWithNextLine(tv.text, at: tv.selectedRange.location) else { return }
            tv.text = result.body
            tv.selectedRange = NSRange(location: result.cursor, length: 0)
            textViewDidChange(tv)
        }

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

        /// Long-pressing a word and choosing "Rhymes and sounds" opens the word strip.
        func textView(_ tv: UITextView, editMenuForTextIn range: NSRange, suggestedActions: [UIMenuElement]) -> UIMenu? {
            let ns = tv.text as NSString
            guard range.length > 0, range.location + range.length <= ns.length else { return UIMenu(children: suggestedActions) }
            let picked = ns.substring(with: range).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !picked.isEmpty, !picked.contains(" "), !picked.contains("\n") else { return UIMenu(children: suggestedActions) }
            let action = UIAction(title: "Rhymes and sounds") { [weak self] _ in self?.parent.onWords(picked, range) }
            return UIMenu(children: [action] + suggestedActions)
        }
    }
}

final class PoemUITextView: UITextView {
    let gutter: GutterView
    /// "First line", shown in an empty poem so a new writer knows where the poem goes.
    private let placeholder = UILabel()
    private let ownedStorage: NSTextStorage
    private var lastGutterSize: CGSize = .zero
    var display = EditorDisplay()
    var overrides: [String: Int] = [:]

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
        textColor = Theme.poemInk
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
        placeholder.text = "First line"
        placeholder.textColor = Theme.textSecondary
        placeholder.adjustsFontForContentSizeCategory = true
        placeholder.isAccessibilityElement = false
        addSubview(placeholder)
        accessibilityCustomRotors = [linesRotor()]
    }

    var poemFont: UIFont { Theme.poemFont(.body) }

    /// Gutter columns grow with the text size, so numbers never clip at large sizes.
    /// Capped so that at the largest accessibility sizes the margins don't crowd out the poem itself.
    static var gutterUnit: CGFloat { min(UIFont.preferredFont(forTextStyle: .caption1).pointSize, 20) }

    func updateInsets() {
        let u = Self.gutterUnit
        var right: CGFloat = 16
        if display.syllables { right += u * 2.2 }
        if display.rhymes { right += u * 2.0 }
        let left: CGFloat = display.lineNumbers ? max(44, u * 2.6 + 14) : 20
        let insets = UIEdgeInsets(top: 12, left: left, bottom: 60, right: right)
        if textContainerInset != insets { textContainerInset = insets }
    }

    /// Hanging indent and type for the whole poem, plus sound highlights and faint breath marks.
    /// Changing attributes keeps the cursor where it is.
    func applyStyle() {
        let font = poemFont
        let para = NSMutableParagraphStyle()
        // The hanging indent stays readable but is capped, so very large text still gets most of the width.
        para.headIndent = min(font.pointSize * 1.2, 28)
        para.firstLineHeadIndent = 0
        para.lineSpacing = 4
        para.paragraphSpacing = 6
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: Theme.poemInk, .paragraphStyle: para]
        typingAttributes = attrs
        let full = NSRange(location: 0, length: textStorage.length)
        guard full.length > 0 else { return }
        let selected = selectedRange
        let ns = text as NSString
        textStorage.beginEditing()
        textStorage.setAttributes(attrs, range: full)
        // Breath marks are faint.
        var search = NSRange(location: 0, length: ns.length)
        while search.length > 0 {
            let r = ns.range(of: Breath.mark, options: [], range: search)
            if r.location == NSNotFound { break }
            textStorage.addAttribute(.foregroundColor, value: Theme.textSecondary, range: r)
            let next = r.location + r.length
            search = NSRange(location: next, length: ns.length - next)
        }
        if display.sound {
            ns.enumerateSubstrings(in: full, options: [.byParagraphs]) { sub, range, _, _ in
                for g in SoundPatterns.groups(in: sub ?? "") {
                    for r in g.ranges {
                        let target = NSRange(location: range.location + r.location, length: r.length)
                        switch g.kind {
                        case .alliteration:
                            self.textStorage.addAttributes([.underlineStyle: NSUnderlineStyle.thick.rawValue,
                                                            .underlineColor: Theme.accent], range: target)
                        case .assonance:
                            self.textStorage.addAttribute(.backgroundColor, value: Theme.highlight, range: target)
                        }
                    }
                }
            }
        }
        textStorage.endEditing()
        selectedRange = selected
    }

    func refreshGutter() {
        layoutGutterFrame()
        gutter.setNeedsDisplay()
        layoutPlaceholder()
    }

    private func layoutPlaceholder() {
        placeholder.isHidden = !text.isEmpty
        guard text.isEmpty else { return }
        placeholder.font = poemFont
        let inset = textContainerInset
        let x = inset.left + textContainer.lineFragmentPadding
        let width = max(0, bounds.width - x - inset.right)
        placeholder.frame = CGRect(x: x, y: inset.top, width: width, height: placeholder.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height)
    }

    override var accessibilityHint: String? {
        get { text.isEmpty ? "Empty. Type the first line of the poem." : super.accessibilityHint }
        set { super.accessibilityHint = newValue }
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

    /// Starts a new stanza: a blank line, or just a new line if the cursor is already on a blank one.
    func insertStanzaBreak() {
        let ns = text as NSString
        let loc = min(selectedRange.location, ns.length)
        let line = ns.substring(with: ns.paragraphRange(for: NSRange(location: loc, length: 0)))
        insertText(PoemText.isBlank(line.trimmingCharacters(in: .newlines)) ? "\n" : "\n\n")
    }

    /// The selected word, or the word touching the cursor.
    func wordAtSelection() -> (String, NSRange)? {
        let ns = text as NSString
        if selectedRange.length > 0, selectedRange.location + selectedRange.length <= ns.length {
            let w = ns.substring(with: selectedRange).trimmingCharacters(in: .whitespacesAndNewlines)
            if !w.isEmpty, !w.contains(" ") { return (w, selectedRange) }
        }
        guard let pos = selectedTextRange?.start else { return nil }
        let found = tokenizer.rangeEnclosingPosition(pos, with: .word, inDirection: .storage(.backward))
            ?? tokenizer.rangeEnclosingPosition(pos, with: .word, inDirection: .storage(.forward))
        guard let found, let word = text(in: found), !word.isEmpty else { return nil }
        let loc = offset(from: beginningOfDocument, to: found.start)
        let len = offset(from: found.start, to: found.end)
        return (word, NSRange(location: loc, length: len))
    }

    /// VoiceOver: a "Lines" rotor that moves line by line and says the line number, syllables and rhyme letter.
    private func linesRotor() -> UIAccessibilityCustomRotor {
        UIAccessibilityCustomRotor(name: "Lines") { [weak self] predicate in
            guard let self else { return nil }
            let lines = self.numberedLineRanges()
            guard !lines.isEmpty else { return nil }
            var currentLoc = -1
            if let r = predicate.currentItem.targetRange {
                currentLoc = self.offset(from: self.beginningOfDocument, to: r.start)
            }
            let idx: Int?
            if predicate.searchDirection == .next {
                idx = lines.firstIndex { $0.range.location > currentLoc }
            } else {
                idx = currentLoc < 0 ? lines.indices.last : lines.lastIndex { $0.range.location < currentLoc }
            }
            guard let i = idx,
                  let start = self.position(from: self.beginningOfDocument, offset: lines[i].range.location),
                  let end = self.position(from: start, offset: lines[i].range.length),
                  let textRange = self.textRange(from: start, to: end) else { return nil }
            let line = lines[i]
            var spoken = "Line \(line.number), about \(Syllables.count(line: line.text, overrides: self.overrides)) syllables"
            if self.display.rhymes, let letter = RhymeScheme.letters(for: lines.map(\.text)).letters[safe: i], !letter.isEmpty {
                spoken += ", rhyme \(letter)"
            }
            let announcement = NSAttributedString(string: spoken, attributes: [.accessibilitySpeechQueueAnnouncement: true])
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                UIAccessibility.post(notification: .announcement, argument: announcement)
            }
            return UIAccessibilityCustomRotorItemResult(targetElement: self, targetRange: textRange)
        }
    }

    struct NumberedLine {
        var number: Int
        var text: String
        var range: NSRange
    }

    func numberedLineRanges() -> [NumberedLine] {
        let ns = text as NSString
        var out: [NumberedLine] = []
        ns.enumerateSubstrings(in: NSRange(location: 0, length: ns.length), options: [.byParagraphs]) { sub, range, _, _ in
            let line = sub ?? ""
            guard !PoemText.isBlank(line), range.length > 0 else { return }
            out.append(NumberedLine(number: out.count + 1, text: line, range: range))
        }
        return out
    }
}

/// Draws line numbers, syllable counts and rhyme letters beside each line's first visual row.
final class GutterView: UIView {
    weak var textView: PoemUITextView?

    static let rhymeColors: [UIColor] = [
        Theme.dynamic(0x0B6E8A, 0x6CC4DE), Theme.dynamic(0x8A5A00, 0xE0A64A), Theme.dynamic(0x6B3FA0, 0xC4A3F0),
        Theme.dynamic(0x2E6B30, 0x8FD18F), Theme.dynamic(0xB3261E, 0xF08A81), Theme.dynamic(0x0B4F94, 0x8AB8F0),
    ]

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        contentMode = .redraw
        isOpaque = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func draw(_ rect: CGRect) {
        guard let tv = textView else { return }
        let display = tv.display
        guard display.lineNumbers || display.syllables || display.rhymes else { return }
        let lm = tv.layoutManager
        lm.ensureLayout(for: tv.textContainer)
        let lines = tv.numberedLineRanges()
        guard !lines.isEmpty else { return }
        let inset = tv.textContainerInset
        let size = PoemUITextView.gutterUnit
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
        let rhyme = display.rhymes ? RhymeScheme.letters(for: lines.map(\.text)) : nil
        var colorFor: [String: UIColor] = [:]
        if let rhyme {
            for letter in rhyme.letters where rhyme.shared.contains(letter) && colorFor[letter] == nil {
                colorFor[letter] = Self.rhymeColors[colorFor.count % Self.rhymeColors.count]
            }
        }
        let rowHeight = size * 1.4
        for (i, line) in lines.enumerated() {
            let glyph = lm.glyphIndexForCharacter(at: line.range.location)
            var frag = lm.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            frag.origin.y += inset.top
            let y = frag.minY + max(0, (frag.height - rowHeight) / 2)
            guard y + rowHeight >= rect.minY, y <= rect.maxY else { continue }
            if display.lineNumbers {
                ("\(line.number)" as NSString).draw(in: CGRect(x: 4, y: y, width: inset.left - 14, height: rowHeight),
                                                    withAttributes: numberAttrs)
            }
            var x = bounds.width - inset.right + 8
            if display.syllables {
                let n = Syllables.count(line: line.text, overrides: tv.overrides)
                ("\(n)" as NSString).draw(in: CGRect(x: x, y: y, width: size * 2.1, height: rowHeight), withAttributes: countAttrs)
                x += size * 2.2
            }
            if let rhyme, let letter = rhyme.letters[safe: i], !letter.isEmpty {
                let shared = rhyme.shared.contains(letter)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: size, weight: shared ? .bold : .regular),
                    .foregroundColor: colorFor[letter] ?? Theme.textSecondary, .paragraphStyle: left,
                ]
                (letter as NSString).draw(in: CGRect(x: x, y: y, width: size * 2.0, height: rowHeight), withAttributes: attrs)
            }
        }
    }
}
