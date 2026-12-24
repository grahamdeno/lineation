import SwiftUI
import UIKit

/// What the editor shows beside and within the poem.
struct EditorDisplay: Equatable {
    var lineNumbers = true
    var syllables = true
    var rhymes = false
    var sound = false
    /// 5 numbers every fifth line, as printed editions do; 1 numbers every line.
    var numberEvery = 5
    /// A fixed poem size chosen by the writer, or nil to follow the system text size.
    var poemSize: Double? = nil
    /// The sans typeface for the poem, for readers who find it easier.
    var sans = false
    /// Sizes the poem so its longest line fits on one row (within limits).
    var fitLongest = false
    /// While typing, stanzas other than the one with the cursor are dimmed.
    var focusStanza = false
    /// The word whose rhymes are showing, underlined in the poem.
    var marked: NSRange? = nil
}

/// A line that has just come back into the poem, so it can be shown arriving.
struct LineFlash: Equatable {
    let id = UUID()
    let range: NSRange
}

/// A change to the Margin that goes with a change to the poem's text, so one undo takes back both.
struct MarginUndo: Equatable {
    let id = UUID()
    let undo: () -> Void
    let redo: () -> Void
    static func == (a: MarginUndo, b: MarginUndo) -> Bool { a.id == b.id }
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
    /// Opens the Press (Command-P on a hardware keyboard).
    var onPress: () -> Void = {}
    /// The Margin change that goes with the latest text change made outside the text view, if any.
    var marginUndo: MarginUndo? = nil
    /// Tapping a syllable count opens the correction sheet for that line.
    var onCountTap: (String) -> Void = { _ in }
    /// Lines waiting in the Margin, and whether its panel is open: the keyboard bar offers it when it's closed.
    var marginCount = 0
    var marginOpen = false
    var onToggleMargin: () -> Void = {}
    /// A line put back from the Margin: it's shown arriving in its place.
    var flash: LineFlash? = nil
    /// While the Rhymes sheet is open, the word at the cursor follows the cursor.
    var followWords = false
    var onWordAtCursor: (String, NSRange) -> Void = { _, _ in }
    /// Scrolling: true when moving down through the poem (the bottom bar steps aside), false going back up.
    var onScrollDown: (Bool) -> Void = { _ in }
    /// Return pressed three times at the end of the poem.
    var onTripleReturn: () -> Void = {}
    /// A drop is about to land in the poem (a margin line dragged into place).
    var onDrop: () -> Void = {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> PoemUITextView {
        let v = PoemUITextView()
        v.delegate = context.coordinator
        v.textDropDelegate = context.coordinator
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
            // Changes made outside the text view (margin, put back, rhymes) go through the text view's own
            // replace call, so each one is a single step that shake or three-finger undo can take back.
            context.coordinator.applyingExternal = true
            let pair = marginUndo.flatMap { $0.id == context.coordinator.lastMarginUndo ? nil : $0 }
            if let pair { context.coordinator.lastMarginUndo = pair.id }
            if let pair, let um = v.undoManager {
                // The text change and the Margin change are one step: undo takes back both, redo puts back both.
                um.beginUndoGrouping()
                v.replaceDiff(to: text)
                context.coordinator.registerMargin(um, undo: pair.undo, redo: pair.redo)
                um.endUndoGrouping()
            } else {
                v.replaceDiff(to: text)
            }
            context.coordinator.applyingExternal = false
        }
        apply(to: v)
        context.coordinator.updateMarginItem(count: marginCount, open: marginOpen)
        context.coordinator.keyboardAside(followWords)
        if let flash, flash.id != context.coordinator.lastFlash {
            context.coordinator.lastFlash = flash.id
            DispatchQueue.main.async { v.flashLine(flash.range) }
        }
        if focusRequest != context.coordinator.lastFocusRequest {
            context.coordinator.lastFocusRequest = focusRequest
            DispatchQueue.main.async { _ = v.becomeFirstResponder() }
        }
    }

    private func apply(to v: PoemUITextView) {
        v.display = display
        v.overrides = overrides
        v.onMargin = onMoveToMargin
        v.onPress = onPress
        v.onCountTap = onCountTap
        v.updateInsets()
        v.applyStyle()
        v.refreshGutter()
    }

    final class Coordinator: NSObject, UITextViewDelegate, UITextDropDelegate {
        var parent: PoemTextView
        weak var textView: PoemUITextView?
        var lastFocusRequest = 0
        /// True while the text view is catching up with a change made elsewhere, so it isn't written back.
        var applyingExternal = false
        var lastMarginUndo: UUID?
        var lastFlash: UUID?
        private var lastOffset: CGFloat = 0
        private var lastWord: NSRange?
        private var lastBoundsHeight: CGFloat = 0

        func scrollViewDidScroll(_ sv: UIScrollView) {
            let y = sv.contentOffset.y
            let h = sv.bounds.height
            defer { lastOffset = y; lastBoundsHeight = h }
            guard sv.isDragging || sv.isDecelerating else { return }
            // A short poem never hides the bar, and a change of height (the bar itself moving) is not a scroll.
            guard sv.contentSize.height > h + 80, abs(h - lastBoundsHeight) < 1 else { return }
            if UIAccessibility.isSwitchControlRunning { return }
            if y <= 4 { parent.onScrollDown(false); return }
            if y - lastOffset > 6 { parent.onScrollDown(true) } else if lastOffset - y > 6 { parent.onScrollDown(false) }
        }

        func textDroppableView(_ view: UIView & UITextDroppable, willPerformDrop drop: UITextDropRequest) {
            parent.onDrop()
        }

        /// Registers the Margin half of a step; each time it runs it registers the opposite, so redo works too.
        func registerMargin(_ um: UndoManager, undo: @escaping () -> Void, redo: @escaping () -> Void) {
            um.registerUndo(withTarget: self) { [weak um] c in
                undo()
                if let um { c.registerMargin(um, undo: redo, redo: undo) }
            }
        }
        init(_ parent: PoemTextView) {
            self.parent = parent
            self.lastFocusRequest = parent.focusRequest
        }

        private var bar: UIToolbar?
        private var marginItem: UIBarButtonItem?
        private var shownMargin: (Int, Bool)?

        /// Set aside · Rhymes · More · (Margin · n) · Done. Setting a line aside is Lineation's own idea, so it
        /// comes first; a stanza break is Return twice, or in More.
        func makeKeyboardBar() -> UIToolbar {
            let bar = UIToolbar(frame: CGRect(x: 0, y: 0, width: 320, height: 44))
            bar.tintColor = Theme.accent
            self.bar = bar
            layoutBar(marginCount: 0, open: false)
            bar.sizeToFit()
            return bar
        }

        private var keyboardIsAside = false

        /// While the Rhymes sheet is open the keyboard steps aside, so the words aren't hidden behind it. The poem
        /// keeps its cursor, so a tap on another word still moves the sheet to that word; closing the sheet brings
        /// the keyboard back.
        func keyboardAside(_ aside: Bool) {
            guard let tv = textView, aside != keyboardIsAside else { return }
            keyboardIsAside = aside
            // After this view update: the keyboard's own notifications change the editor's state.
            DispatchQueue.main.async { [weak self, weak tv] in
                guard let self, let tv, self.keyboardIsAside == aside else { return }
                tv.inputView = aside ? UIView() : nil
                tv.inputAccessoryView = aside ? nil : self.bar
                tv.reloadInputViews()
            }
        }

        func updateMarginItem(count: Int, open: Bool) {
            if let s = shownMargin, s.0 == count, s.1 == open { return }
            layoutBar(marginCount: count, open: open)
        }

        private func layoutBar(marginCount: Int, open: Bool) {
            shownMargin = (marginCount, open)
            let aside = UIBarButtonItem(title: "Set aside", style: .plain, target: self, action: #selector(setAside))
            aside.accessibilityLabel = "Set this line aside in the Margin"
            aside.accessibilityIdentifier = "keyboardSetAside"
            let words = UIBarButtonItem(title: "Rhymes", style: .plain, target: self, action: #selector(wordsForCursor))
            words.accessibilityLabel = "Rhymes and sound-alikes for this word"
            words.accessibilityIdentifier = "keyboardWords"
            let more = UIBarButtonItem(title: "More", image: nil, primaryAction: nil, menu: UIMenu(children: [
                UIAction(title: "Move up", image: UIImage(systemName: "arrow.up")) { [weak self] _ in self?.textView?.moveLine(by: -1) },
                UIAction(title: "Move down", image: UIImage(systemName: "arrow.down")) { [weak self] _ in self?.textView?.moveLine(by: 1) },
                UIAction(title: "Join with next line", image: UIImage(systemName: "arrow.turn.down.left")) { [weak self] _ in self?.joinLine() },
                UIAction(title: "Breath mark", image: UIImage(systemName: "pause")) { [weak self] _ in self?.breathMark() },
                UIAction(title: "Stanza break", image: UIImage(systemName: "text.insert")) { [weak self] _ in self?.stanzaBreak() },
                UIAction(title: "Undo", image: UIImage(systemName: "arrow.uturn.backward")) { [weak self] _ in self?.textView?.undoManager?.undo() },
            ]))
            more.accessibilityIdentifier = "keyboardMore"
            let doneItem = UIBarButtonItem(title: "Done", style: .plain, target: self, action: #selector(finishEditing))
            doneItem.accessibilityIdentifier = "keyboardDone"
            let flex = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
            var items = [aside, words, more, flex]
            if marginCount > 0 && !open {
                let m = UIBarButtonItem(title: "Margin \u{00B7} \(marginCount)", style: .plain, target: self, action: #selector(toggleMargin))
                m.accessibilityLabel = "Show the Margin, \(marginCount) \(marginCount == 1 ? "line" : "lines")"
                m.accessibilityIdentifier = "keyboardMargin"
                items.append(m)
                marginItem = m
            } else {
                marginItem = nil
            }
            items.append(doneItem)
            bar?.setItems(items, animated: false)
        }

        @objc func setAside() { textView?.setLineAside() }
        @objc func toggleMargin() { parent.onToggleMargin() }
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
            tv.replaceDiff(to: result.body, cursor: result.cursor)
        }

        func textViewDidChange(_ tv: UITextView) {
            if !applyingExternal, parent.text != tv.text {
                // Return three times at the very end: a new poem may be starting.
                if tv.text.hasSuffix("\n\n\n"), tv.selectedRange.location == (tv.text as NSString).length,
                   !parent.text.hasSuffix("\n\n\n"), !PoemText.isBlank(tv.text) {
                    parent.onTripleReturn()
                }
                parent.text = tv.text
            }
            (tv as? PoemUITextView)?.applyStyle()
            (tv as? PoemUITextView)?.refreshGutter()
        }

        func textViewDidBeginEditing(_ tv: UITextView) {
            if let p = tv as? PoemUITextView, p.display.focusStanza { p.applyStyle() }
            (tv as? PoemUITextView)?.updateCurrentLineBand()
        }

        func textViewDidEndEditing(_ tv: UITextView) {
            (tv as? PoemUITextView)?.updateCurrentLineBand()
            // After the keyboard has gone, so every stanza is shown at full strength again.
            if let p = tv as? PoemUITextView, p.display.focusStanza { DispatchQueue.main.async { p.applyStyle() } }
        }

        func textViewDidChangeSelection(_ tv: UITextView) {
            (tv as? PoemUITextView)?.updateCurrentLineBand()
            // Current stanza: restyle only when the cursor moves into another stanza.
            if let p = tv as? PoemUITextView, p.display.focusStanza, p.isFirstResponder,
               PoemUITextView.stanzaRange(in: p.text, at: p.selectedRange.location)?.location != p.focusedStanza?.location {
                p.applyStyle()
            }
            if !parent.followWords { lastWord = nil }
            if parent.followWords, let p = tv as? PoemUITextView, let w = p.wordAtSelection(), w.1 != lastWord {
                lastWord = w.1
                let found = w
                DispatchQueue.main.async { [weak self] in
                    // Only while the sheet is still open (not after Replace closed it).
                    guard let self, self.parent.followWords else { return }
                    self.parent.onWordAtCursor(found.0, found.1)
                }
            }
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

    /// Copy and Cut from the poem stay on this iPhone: never sent to other devices through Universal Clipboard.
    override func copy(_ sender: Any?) {
        guard let r = selectedTextRange, let t = text(in: r), !t.isEmpty else { return super.copy(sender) }
        UIPasteboard.general.setItems([["public.utf8-plain-text": t]], options: [.localOnly: true])
    }

    override func cut(_ sender: Any?) {
        guard let r = selectedTextRange, let t = text(in: r), !t.isEmpty else { return super.cut(sender) }
        UIPasteboard.general.setItems([["public.utf8-plain-text": t]], options: [.localOnly: true])
        replace(r, withText: "")
        delegate?.textViewDidChange?(self)
    }
    /// "First line", shown in an empty poem so a new writer knows where the poem goes.
    private let placeholder = UILabel()
    private let ownedStorage: NSTextStorage
    private var lastGutterSize: CGSize = .zero
    var display = EditorDisplay()
    var overrides: [String: Int] = [:]
    var onMargin: () -> Void = {}
    var onPress: () -> Void = {}
    var onCountTap: (String) -> Void = { _ in }
    /// While a line is being dragged by its number: which line, and where it would land.
    private var dragFrom: Int?
    /// The carried line, lifted off the page and following the finger.
    private var dragGhost: UIView?
    private var dragGrab: CGFloat = 0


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
        // Gutter gestures sit on the text view itself, admitted only for touches that start in a gutter column
        // beside a line. (Clear views laid over the gutter kept taps in the poem from focusing it; see roadmap 6e.)
        addGutterGesturesOnTextView()
    }

    // MARK: The gutter: tap a number to select its line, hold and drag it to move the line, swipe it left to
    // set the line aside; tap a count to correct it. Every one of these is also a word in More and a VoiceOver action.

    /// No extra views. The recognizers sit on the text view itself, and a
    /// separate delegate lets them see a touch only when it starts in a shown gutter column beside a line.
    private lazy var gutterDelegate = GutterGestureDelegate(textView: self)

    private func addGutterGesturesOnTextView() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(gutterTap(_:)))
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(gutterDrag(_:)))
        hold.minimumPressDuration = 0.3
        let swipe = UISwipeGestureRecognizer(target: self, action: #selector(gutterSwipe(_:)))
        swipe.direction = .left
        for g in [tap, hold, swipe] as [UIGestureRecognizer] {
            g.delegate = gutterDelegate
            gutterDelegate.own.append(g)
            addGestureRecognizer(g)
        }
    }

    /// Used by the gutter delegate: is this point in a shown gutter column, beside a line?
    func gutterTouchAllowed(at p: CGPoint) -> Bool {
        strip(at: p) != nil && lineLocation(atY: p.y) != nil
    }




    private enum Strip { case numbers, counts }

    private func strip(at point: CGPoint) -> Strip? {
        if display.lineNumbers, point.x < textContainerInset.left - 4 { return .numbers }
        // The counts' tap area reaches a little into the page, so it's an easier target.
        if display.syllables, point.x > bounds.width - textContainerInset.right - 6 { return .counts }
        return nil
    }

    /// The character location of the line at a height in the text, or nil below the last line.
    private func lineLocation(atY y: CGFloat) -> Int? {
        let p = CGPoint(x: 4, y: y - textContainerInset.top)
        guard (text as NSString).length > 0 else { return nil }
        // Above the first line or below the last, there is no line: gestures there do nothing.
        layoutManager.ensureLayout(for: textContainer)
        let used = layoutManager.usedRect(for: textContainer)
        guard p.y >= 0, p.y <= used.maxY else { return nil }
        let glyph = layoutManager.glyphIndex(for: p, in: textContainer)
        return layoutManager.characterIndexForGlyph(at: glyph)
    }

    @objc private func gutterTap(_ g: UITapGestureRecognizer) {
        let p = g.location(in: self)
        guard let s = strip(at: p), let loc = lineLocation(atY: p.y) else { return }
        let r = PoemEditing.lineRange(in: text, at: loc)
        switch s {
        case .numbers:
            _ = becomeFirstResponder()
            selectedRange = r
        case .counts:
            let line = (text as NSString).substring(with: r)
            if !PoemText.isBlank(line) { onCountTap(line) }
        }
    }

    @objc private func gutterSwipe(_ g: UISwipeGestureRecognizer) {
        let p = g.location(in: self)
        guard strip(at: p) == .numbers, let loc = lineLocation(atY: p.y) else { return }
        selectedRange = NSRange(location: loc, length: 0)
        setLineAside()
    }

    @objc private func gutterDrag(_ g: UILongPressGestureRecognizer) {
        let p = g.location(in: self)
        switch g.state {
        case .began:
            guard strip(at: p) == .numbers, let loc = lineLocation(atY: p.y) else { return }
            dragFrom = PoemEditing.lineIndex(in: text, at: loc)
            // While a line is carried, the poem doesn't scroll under the finger.
            panGestureRecognizer.isEnabled = false
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            liftLine(at: loc, finger: p.y)
            gutter.dragY = p.y
            gutter.setNeedsDisplay()
        case .changed:
            guard dragFrom != nil else { return }
            if let ghost = dragGhost { ghost.center.y = p.y - dragGrab }
            openGap(at: p.y)
            gutter.dragY = p.y
            gutter.setNeedsDisplay()
        case .ended:
            defer { endDrag() }
            guard let from = dragFrom else { return }
            // Dropped above the poem: it becomes the first line. Below: the last.
            let to: Int
            if p.y < textContainerInset.top {
                to = 0
            } else {
                to = lineLocation(atY: p.y).map { PoemEditing.lineIndex(in: text, at: $0) }
                    ?? (text.components(separatedBy: "\n").count - 1)
            }
            guard let result = PoemEditing.moveLine(text, from: from, to: to) else { return }
            replaceDiff(to: result.body, cursor: result.location)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            UIAccessibility.post(notification: .announcement, argument: "Line moved")
        default:
            endDrag()
        }
    }

    private var gapLine: Int?

    /// The lines around the drop point part, so the writer sees where the line will land.
    private func openGap(at y: CGFloat) {
        let target: Int? = lineLocation(atY: y).map { PoemEditing.lineIndex(in: text, at: $0) }
        guard target != gapLine else { return }
        gapLine = target
        applyStyle()
        guard let target, target != dragFrom else { return }
        let lines = text.components(separatedBy: "\n")
        guard lines.indices.contains(target) else { return }
        let start = lines.prefix(target).reduce(0) { $0 + ($1 as NSString).length + 1 }
        let r = NSRange(location: start, length: (lines[target] as NSString).length)
        guard r.location + r.length <= textStorage.length else { return }
        let para = ((textStorage.attribute(.paragraphStyle, at: min(r.location, max(0, textStorage.length - 1)), effectiveRange: nil)
                     as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle) ?? NSMutableParagraphStyle()
        // The line lands after the target when moving down, before it when moving up: the gap opens there.
        if let from = dragFrom, target > from {
            para.paragraphSpacing = poemFont.lineHeight * 0.9
        } else {
            para.paragraphSpacingBefore = poemFont.lineHeight * 0.9
        }
        let range = r.length > 0 ? r : NSRange(location: r.location, length: min(1, textStorage.length - r.location))
        if range.length > 0 { textStorage.addAttribute(.paragraphStyle, value: para, range: range) }
    }

    /// At the accessibility text sizes the gutters hide, so the line being written gets a light band instead,
    /// matching "Line n · about N syllables (estimate)" under the title.
    private var bandShown = false
    private lazy var currentLineBand: UIView = {
        let v = UIView()
        // Its own colour, so assonance shading and the Put back flash still show on this line.
        v.backgroundColor = Theme.lineBand
        v.layer.cornerRadius = 4
        v.isUserInteractionEnabled = false
        v.isHidden = true
        insertSubview(v, at: 0)
        return v
    }()

    func updateCurrentLineBand() {
        // While writing, the line under the cursor carries a light band at every size (artboards 1 and 3): it is
        // the line Set aside, Rhymes and More act on.
        let show = isFirstResponder && selectedRange.length == 0 && !PoemText.isBlank(text)
        guard show else {
            if bandShown { currentLineBand.isHidden = true; bandShown = false }
            return
        }
        let r = PoemEditing.lineRange(in: text, at: selectedRange.location)
        layoutManager.ensureLayout(forCharacterRange: r)
        var rect: CGRect
        if r.length == 0 {
            rect = caretRect(for: selectedTextRange?.start ?? beginningOfDocument)
        } else {
            let glyphs = layoutManager.glyphRange(forCharacterRange: r, actualCharacterRange: nil)
            rect = layoutManager.boundingRect(forGlyphRange: glyphs, in: textContainer)
            rect.origin.y += textContainerInset.top
        }
        rect.origin.x = textContainerInset.left - 4
        rect.size.width = bounds.width - textContainerInset.left - textContainerInset.right + 8
        rect.origin.y -= 2
        rect.size.height += 4
        currentLineBand.frame = rect
        currentLineBand.isHidden = false
        bandShown = true
        if subviews.first !== currentLineBand { sendSubviewToBack(currentLineBand) }
    }

    /// A line put back from the Margin arrives: a band of highlight drifts up into its place and fades.
    func flashLine(_ range: NSRange) {
        guard range.location + range.length <= (text as NSString).length, window != nil else { return }
        layoutManager.ensureLayout(for: textContainer)
        let glyphs = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        var rect = layoutManager.boundingRect(forGlyphRange: glyphs, in: textContainer)
        rect.origin.x = textContainerInset.left - 4
        rect.size.width = bounds.width - textContainerInset.left - textContainerInset.right + 8
        rect.origin.y += textContainerInset.top - 2
        rect.size.height += 4
        let band = UIView(frame: rect)
        band.backgroundColor = Theme.highlight
        band.layer.cornerRadius = 4
        band.isUserInteractionEnabled = false
        insertSubview(band, at: 0)
        let reduce = UIAccessibility.isReduceMotionEnabled
        if !reduce { band.transform = CGAffineTransform(translationX: 0, y: 28) }
        UIView.animate(withDuration: reduce ? 0.2 : 0.35, delay: 0, options: [.curveEaseOut]) {
            band.transform = .identity
        } completion: { _ in
            UIView.animate(withDuration: 0.8, delay: 0.6) { band.alpha = 0 } completion: { _ in band.removeFromSuperview() }
        }
    }

    /// Lifts a copy of the line off the page, with a shadow, so the writer sees what they're carrying.
    private func liftLine(at loc: Int, finger y: CGFloat) {
        let r = PoemEditing.lineRange(in: text, at: loc)
        guard r.length > 0 else { return }
        layoutManager.ensureLayout(for: textContainer)
        let glyphs = layoutManager.glyphRange(forCharacterRange: r, actualCharacterRange: nil)
        var rect = layoutManager.boundingRect(forGlyphRange: glyphs, in: textContainer)
        rect.origin.x += textContainerInset.left
        rect.origin.y += textContainerInset.top
        rect = rect.insetBy(dx: -6, dy: -3)
        guard let snap = resizableSnapshotView(from: rect, afterScreenUpdates: false, withCapInsets: .zero) else { return }
        let ghost = UIView(frame: rect)
        ghost.backgroundColor = Theme.surface
        ghost.layer.cornerRadius = 6
        ghost.layer.shadowColor = UIColor.black.cgColor
        ghost.layer.shadowOpacity = 0.18
        ghost.layer.shadowRadius = 10
        ghost.layer.shadowOffset = CGSize(width: 0, height: 6)
        ghost.isUserInteractionEnabled = false
        snap.frame = ghost.bounds
        ghost.addSubview(snap)
        addSubview(ghost)
        dragGhost = ghost
        dragGrab = y - ghost.center.y
        if !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.15) { ghost.transform = CGAffineTransform(scaleX: 1.03, y: 1.03) }
        }
    }

    private func endDrag() {
        if let ghost = dragGhost {
            UIView.animate(withDuration: 0.15, animations: { ghost.alpha = 0 }, completion: { _ in ghost.removeFromSuperview() })
        }
        dragGhost = nil
        if gapLine != nil { gapLine = nil; applyStyle() }
        panGestureRecognizer.isEnabled = true
        dragFrom = nil
        gutter.dragY = nil
        gutter.setNeedsDisplay()
    }

    /// The default poem size: 19 points at the default text size, scaled with Dynamic Type. With the gutters
    /// at 30 and 38 points, a ten-syllable line fits on one row of a 393-point screen.
    static let defaultPoemSize: CGFloat = 19

    /// The poem's size: the writer's fixed size, the size that fits the longest line, or the default.
    var poemFont: UIFont {
        let size: CGFloat
        let scaled: Bool
        if display.fitLongest {
            size = fittedSize()
            scaled = false
        } else if let fixed = display.poemSize {
            size = CGFloat(fixed)
            scaled = false
        } else {
            size = Self.defaultPoemSize
            scaled = true
        }
        // The writing page stops growing at the first accessibility size (artboard 1). Clamped here because
        // scaledValue(for:) alone follows the system size, not this view's.
        let system = traitCollection.preferredContentSizeCategory
        let category: UIContentSizeCategory = system > .accessibilityMedium ? .accessibilityMedium : system
        let wanted = scaled
            ? UIFontMetrics(forTextStyle: .body).scaledValue(
                for: size, compatibleWith: UITraitCollection(preferredContentSizeCategory: category))
            : size
        // At the accessibility sizes, small enough that no word breaks across rows.
        let fitted = category.isAccessibilityCategory ? wordsFit(wanted) : wanted
        return display.sans ? UIFont.systemFont(ofSize: fitted) : Fonts.newsreader(fitted)
    }

    /// The size, made smaller only if a single word would otherwise be wider than the line and break in two.
    private var wordsFitCache: (key: String, size: CGFloat)?

    private func wordsFit(_ size: CGFloat) -> CGFloat {
        let key = "\(size)|\(bounds.width)|\(display.sans)|\(text.hashValue)"
        if let c = wordsFitCache, c.key == key { return c.size }
        let fitted = measureWordsFit(size)
        wordsFitCache = (key, fitted)
        return fitted
    }

    private func measureWordsFit(_ size: CGFloat) -> CGFloat {
        // A wrapped row starts at the hanging indent, so a word must fit in the narrower width.
        let avail = bounds.width - textContainerInset.left - textContainerInset.right - textContainer.lineFragmentPadding * 2
            - min(size * 1.2, 28)
        guard avail > 40, !text.isEmpty else { return size }
        let font = display.sans ? UIFont.systemFont(ofSize: size) : Fonts.newsreader(size)
        // Very long runs (a pasted web address) are left to wrap rather than shrinking the whole poem.
        let widest = text.split(whereSeparator: { $0 == " " || $0 == "\n" }).filter { $0.count <= 20 }
            .map { (String($0) as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        guard widest > avail else { return size }
        return max(12, floor(size * avail / widest * 0.97))
    }

    /// The largest size from 14 to 30 points at which the longest line fits on one row.
    private func fittedSize() -> CGFloat {
        let inset = textContainerInset
        let width = bounds.width - inset.left - inset.right - textContainer.lineFragmentPadding * 2
        guard width > 40 else { return Self.defaultPoemSize }
        // Measured with the real font at each size (Newsreader changes shape with its optical size).
        let lines = text.components(separatedBy: "\n").filter { !$0.isEmpty }
        guard !lines.isEmpty else { return Self.defaultPoemSize }
        var size: CGFloat = 30
        while size > 14 {
            let font = display.sans ? UIFont.systemFont(ofSize: size) : Fonts.newsreader(size)
            let widest = lines.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
            if widest <= width - 2 { break }
            size -= 1
        }
        return size
    }

    /// The same change the writer could make by typing, made through `replace`, so it can be undone.
    /// Only the part that differs is replaced, which keeps the cursor and scroll position steady.
    func replaceDiff(to new: String, cursor: Int? = nil) {
        let old = text as NSString
        let n = new as NSString
        guard !old.isEqual(to: new) else { return }
        let shorter = min(old.length, n.length)
        var p = 0
        while p < shorter, old.character(at: p) == n.character(at: p) { p += 1 }
        // Never split a surrogate pair.
        if p > 0, p < old.length, UTF16.isTrailSurrogate(old.character(at: p)) { p -= 1 }
        var sfx = 0
        while sfx < shorter - p, old.character(at: old.length - 1 - sfx) == n.character(at: n.length - 1 - sfx) { sfx += 1 }
        if sfx > 0, old.length - sfx < old.length, UTF16.isTrailSurrogate(old.character(at: old.length - sfx)) { sfx -= 1 }
        let oldLen = max(0, old.length - p - sfx)
        let insert = n.substring(with: NSRange(location: p, length: max(0, n.length - p - sfx)))
        guard let start = position(from: beginningOfDocument, offset: p),
              let end = position(from: start, offset: oldLen),
              let range = textRange(from: start, to: end) else {
            text = new
            return
        }
        replace(range, withText: insert)
        if let cursor { selectedRange = NSRange(location: min(cursor, (text as NSString).length), length: 0) }
        // Make sure the poem hears about it; the coordinator ignores changes it already has.
        delegate?.textViewDidChange?(self)
    }

    /// Moves the line holding the cursor up or down one line, as one undoable step.
    func moveLine(by step: Int) {
        guard let result = PoemEditing.moveLine(text, at: selectedRange.location, by: step) else { return }
        replaceDiff(to: result.body, cursor: result.cursor)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        UIAccessibility.post(notification: .announcement, argument: step < 0 ? "Line moved up" : "Line moved down")
    }

    override var keyCommands: [UIKeyCommand]? {
        let stanza = UIKeyCommand(title: "Stanza break", action: #selector(keyStanza), input: "\r", modifierFlags: .command)
        let margin = UIKeyCommand(title: "Set line aside in the Margin", action: #selector(keyMargin), input: "m", modifierFlags: [.command, .shift])
        let up = UIKeyCommand(title: "Move line up", action: #selector(keyUp), input: UIKeyCommand.inputUpArrow, modifierFlags: [.command, .alternate])
        let down = UIKeyCommand(title: "Move line down", action: #selector(keyDown), input: UIKeyCommand.inputDownArrow, modifierFlags: [.command, .alternate])
        let press = UIKeyCommand(title: "Press", action: #selector(keyPress), input: "p", modifierFlags: .command)
        for k in [stanza, up, down] { k.wantsPriorityOverSystemBehavior = true }
        return [stanza, margin, up, down, press]
    }

    @objc private func keyStanza() { insertStanzaBreak() }
    @objc private func keyMargin() { setLineAside() }
    @objc private func keyUp() { moveLine(by: -1) }
    @objc private func keyDown() { moveLine(by: 1) }
    @objc private func keyPress() { onPress() }

    override var accessibilityCustomActions: [UIAccessibilityCustomAction]? {
        get {
            [
                UIAccessibilityCustomAction(name: "Set line aside in the Margin") { [weak self] _ in self?.setLineAside(); return true },
                UIAccessibilityCustomAction(name: "Move line up") { [weak self] _ in self?.moveLine(by: -1); return true },
                UIAccessibilityCustomAction(name: "Move line down") { [weak self] _ in self?.moveLine(by: 1); return true },
            ]
        }
        set { }
    }

    /// Gutter columns grow with the text size, so numbers never clip at large sizes.
    /// Capped so that at the largest accessibility sizes the margins don't crowd out the poem itself.
    static var gutterUnit: CGFloat { min(UIFont.preferredFont(forTextStyle: .caption1).pointSize, 20) }

    func updateInsets() {
        let u = Self.gutterUnit
        // Build 1014: narrower gutters (30 and 38 points at the default size), so the poem gets the width.
        var right: CGFloat = display.syllables ? 12 + u * 2.2 : 16
        if display.rhymes { right += u * 2.0 }
        let left: CGFloat = display.lineNumbers ? max(30, u * 1.9 + 8) : 20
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
        // Line pitch 1.35, measured from baseline to baseline.
        para.minimumLineHeight = font.pointSize * 1.35
        para.maximumLineHeight = font.pointSize * 1.35
        para.paragraphSpacing = 4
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
        // The word whose rhymes are showing is underlined, so the writer sees which word it is.
        if let m = display.marked, m.location + m.length <= full.length, m.length > 0 {
            textStorage.addAttributes([.underlineStyle: NSUnderlineStyle.thick.rawValue, .underlineColor: Theme.accent], range: m)
        }
        // Current stanza: while typing, the other stanzas step back.
        focusedStanza = nil
        if display.focusStanza, isFirstResponder, let stanza = Self.stanzaRange(in: text, at: selected.location) {
            focusedStanza = stanza
            let dim = Theme.poemInk.withAlphaComponent(0.3)
            if stanza.location > 0 {
                textStorage.addAttribute(.foregroundColor, value: dim, range: NSRange(location: 0, length: stanza.location))
            }
            let end = stanza.location + stanza.length
            if end < full.length {
                textStorage.addAttribute(.foregroundColor, value: dim, range: NSRange(location: end, length: full.length - end))
            }
        }
        textStorage.endEditing()
        selectedRange = selected
    }

    /// The stanza last given focus, so a cursor move inside it doesn't restyle the poem.
    private(set) var focusedStanza: NSRange?

    /// The stanza (lines between blank lines) holding `location`.
    static func stanzaRange(in body: String, at location: Int) -> NSRange? {
        let ns = body as NSString
        guard ns.length > 0 else { return nil }
        var start = PoemEditing.lineRange(in: body, at: location)
        if PoemText.isBlank(ns.substring(with: start)) { return nil }
        while start.location > 0 {
            let prev = PoemEditing.lineRange(in: body, at: start.location - 1)
            if PoemText.isBlank(ns.substring(with: prev)) { break }
            start = NSRange(location: prev.location, length: start.location + start.length - prev.location)
        }
        var end = start.location + start.length
        while end < ns.length {
            let next = PoemEditing.lineRange(in: body, at: end + 1)
            if next.location <= end || PoemText.isBlank(ns.substring(with: next)) { break }
            end = next.location + next.length
        }
        return NSRange(location: start.location, length: end - start.location)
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
        // Line height is 1.35 em with the extra space above the text, so the prompt sits where the first line will.
        let lead = max(0, poemFont.pointSize * 1.35 - poemFont.lineHeight)
        placeholder.frame = CGRect(x: x, y: inset.top + lead, width: width, height: placeholder.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height)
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
        if isFirstResponder || bandShown { updateCurrentLineBand() }
        let size = CGSize(width: bounds.width, height: max(contentSize.height, bounds.height))
        if size != lastGutterSize {
            // "Fit my longest line" depends on the width, so it's measured again when the width changes.
            if display.fitLongest, size.width != lastGutterSize.width { applyStyle() }
            lastGutterSize = size
            refreshGutter()
        }
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        applyStyle()
        refreshGutter()
    }

    /// Sets the cursor's line aside in the Margin. The line visibly lifts and drifts down toward the Margin
    /// (under Reduce Motion it fades), then the Margin takes it.
    func setLineAside() {
        let loc = min(selectedRange.location, (text as NSString).length)
        let r = PoemEditing.lineRange(in: text, at: loc)
        if r.length > 0, window != nil {
            layoutManager.ensureLayout(for: textContainer)
            let glyphs = layoutManager.glyphRange(forCharacterRange: r, actualCharacterRange: nil)
            var rect = layoutManager.boundingRect(forGlyphRange: glyphs, in: textContainer)
            rect.origin.x += textContainerInset.left
            rect.origin.y += textContainerInset.top
            rect = rect.insetBy(dx: -4, dy: -2)
            if let ghost = resizableSnapshotView(from: rect, afterScreenUpdates: false, withCapInsets: .zero) {
                ghost.frame = rect
                ghost.isUserInteractionEnabled = false
                addSubview(ghost)
                let reduce = UIAccessibility.isReduceMotionEnabled
                let travel = max(80, bounds.maxY - rect.maxY)
                UIView.animate(withDuration: reduce ? 0.25 : 0.45, delay: 0, options: [.curveEaseIn]) {
                    ghost.alpha = 0
                    if !reduce { ghost.transform = CGAffineTransform(translationX: 0, y: travel).scaledBy(x: 0.92, y: 0.92) }
                } completion: { _ in ghost.removeFromSuperview() }
            }
        }
        onMargin()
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
            var spoken = Syllables.canCount(line.text)
                ? "Line \(line.number), about \(Syllables.count(line: line.text, overrides: self.overrides)) syllables"
                : "Line \(line.number)"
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
    /// While a line is dragged by its number, a plum line shows where it will land.
    var dragY: CGFloat?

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
        if let y = dragY {
            Theme.accent.setFill()
            UIRectFill(CGRect(x: 6, y: y - 1, width: bounds.width - 12, height: 2))
        }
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
            // Sit the small numbers on the poem line's baseline, as a printed edition does.
            let pf = tv.poemFont
            let baseline = frag.minY + pf.ascender + max(0, pf.pointSize * 1.35 - pf.lineHeight)
            let y = baseline - UIFont.monospacedDigitSystemFont(ofSize: size, weight: .regular).ascender
            guard y + rowHeight >= rect.minY, y <= rect.maxY else { continue }
            if display.lineNumbers, display.numberEvery <= 1 || line.number == 1 || line.number % display.numberEvery == 0 {
                ("\(line.number)" as NSString).draw(in: CGRect(x: 2, y: y, width: inset.left - 8, height: rowHeight),
                                                    withAttributes: numberAttrs)
            }
            var x = bounds.width - inset.right + 6
            if display.syllables {
                // "≈" marks every count as an estimate. Lines with no English words get a dash, never a wrong number.
                let label = Syllables.canCount(line.text) ? "\u{2248}\(Syllables.count(line: line.text, overrides: tv.overrides))" : "\u{2013}"
                (label as NSString).draw(in: CGRect(x: x, y: y, width: size * 2.4, height: rowHeight), withAttributes: countAttrs)
                x += size * 2.5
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


/// Decides which touches the gutter recognizers on the poem's text view may take part in.
final class GutterGestureDelegate: NSObject, UIGestureRecognizerDelegate {
    weak var textView: PoemUITextView?
    var own: [UIGestureRecognizer] = []
    init(textView: PoemUITextView) { self.textView = textView }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let tv = textView else { return false }
        return tv.gutterTouchAllowed(at: touch.location(in: tv))
    }

    /// A touch that starts in the gutter belongs to the gutter: other gestures (text selection, the editor's
    /// close gesture) wait for ours to fail. Scrolling is left alone.
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        guard let tv = textView else { return false }
        return !own.contains(where: { $0 === other }) && other !== tv.panGestureRecognizer
    }
}
