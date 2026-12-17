import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct PressRequest: Identifiable {
    let id = UUID()
    let whole: CardContent
    /// The lines the writer had selected, if any. The Press offers both.
    let selection: CardContent?
}

struct EditorView: View {
    /// Set by quick capture: the next time this poem opens, the cursor goes straight into the poem.
    @MainActor static var focusPoemFor: UUID?

    @Bindable var poem: Poem
    @Environment(\.modelContext) private var context
    @AppStorage("showSyllables") private var showSyllables = true
    @AppStorage("showLineNumbers") private var showLineNumbers = true
    @AppStorage("pressHintDismissed") private var pressHintDismissed = false
    @AppStorage("showRhymes") private var showRhymes = false
    @AppStorage("showSound") private var showSound = false
    @AppStorage("numberEveryLine") private var numberEveryLine = false
    /// 0 follows the system text size; otherwise a fixed size in points.
    @AppStorage("poemTextSize") private var poemTextSize = 0.0
    @AppStorage("poemSans") private var poemSans = false
    /// "Fit my longest line": the poem is sized so its longest line fits on one row.
    @AppStorage("poemFitLongest") private var poemFitLongest = false
    /// Current stanza: while typing, the other stanzas are dimmed.
    @AppStorage("poemFocusStanza") private var poemFocusStanza = false
    /// A pasted poem whose short first line could be its title.
    @State private var titleOffer: Toast?
    /// The Rhymes sheet; while open at half height it follows the cursor.
    @State private var wordsOpen = false
    /// A line just put back, shown arriving in its place.
    @State private var flash: LineFlash?
    /// The bottom bar steps aside while the writer scrolls down through a long poem.
    @State private var barHidden = false
    /// Return three times at the end of the poem: offer a new poem.
    @State private var newPoemOffer: Toast?
    /// A margin line was just dropped into the poem.
    @State private var dropping = false
    /// The margin line being dragged, by its place in the Margin.
    @State private var draggedMargin: (index: Int, line: String)?
    @Environment(\.undoManager) private var undoManager
    @Environment(\.scenePhase) private var scenePhase
    /// The body right after the paste, so any later change withdraws the offer.
    @State private var titleOfferBody: String?
    /// At the accessibility text sizes the gutters are off unless the writer turns them on there.
    @AppStorage("showLineNumbersLarge") private var showLineNumbersLarge = false
    @AppStorage("showSyllablesLarge") private var showSyllablesLarge = false
    @AppStorage("tipMarginSeen") private var marginTipSeen = false
    @AppStorage("versionsNoticeSeen") private var versionsNoticeSeen = false
    @State private var marginTipShown = false
    @State private var versionNotice = false
    @State private var epigraph: Epigraphs.Epigraph?
    @State private var leaving = false
    /// The poem already had lines when it was opened (the press hint waits for a return visit).
    @State private var openedWithLines = false
    @State private var lastLineCount = 0
    @State private var cuttingLine = false
    /// The writer has put the cursor somewhere in the poem, so Put back can return a line there.
    @State private var cursorPlaced = false
    @State private var marginUndo: MarginUndo?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Query(filter: #Predicate<Notebook> { $0.deletedAt == nil }, sort: \Notebook.createdAt) private var notebooks: [Notebook]
    @State private var wordRequest: WordRequest?
    @State private var showScansion = false
    @State private var showFormGuide = false
    @ObservedObject private var overrides = SyllableOverrides.shared
    @State private var selection = NSRange(location: 0, length: 0)
    @State private var press: PressRequest?
    @State private var fixLine: String?
    @State private var keyboardUp = false
    @State private var showMargin = false
    @State private var reading = false
    @State private var showVersions = false
    @FocusState private var titleFocused: Bool
    /// Bumped to move the cursor into the poem (after Return in the title).
    @State private var bodyFocus = 0
    /// The last line discarded from the margin, so it can be brought back.
    @State private var discarded: (line: String, index: Int)?
    @AppStorage("tipGutterSeen") private var gutterTipSeen = false
    @State private var gutterTipShown = false
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Accessibility text sizes.
    private var big: Bool { typeSize.isAccessibilitySize }
    private var hideTips: Bool { UserDefaults.standard.bool(forKey: "LNHideTips") }

    private var versionCount: Int { poem.versions.count }
    private var lineCount: Int { PoemText.lineCount(poem.body) }

    /// The status line. Saving is silent; it says only what's useful. At the largest text sizes, where the
    /// gutters are off, it gives the cursor's line and its estimated syllables instead.
    private var status: String {
        guard lineCount > 0 else { return "" }
        if big && !showSyllablesLarge {
            let line = PoemEditing.line(in: poem.body, at: selection.location)
            let index = PoemEditing.lineIndex(in: poem.body, at: selection.location)
            // Numbered as the gutter numbers them: blank lines (stanza breaks) aren't counted.
            let number = poem.body.components(separatedBy: "\n").prefix(index + 1).filter { !PoemText.isBlank($0) }.count
            if !PoemText.isBlank(line), Syllables.canCount(line) {
                let n = Syllables.count(line: line, overrides: overrides.counts)
                return "Line \(max(1, number)) \u{00B7} about \(n) syllables (estimate)"
            }
        }
        let stanzas = PoemText.stanzaCount(poem.body)
        var parts = ["\(lineCount) \(lineCount == 1 ? "line" : "lines")"]
        if stanzas > 1 { parts.append("\(stanzas) stanzas") }
        return parts.joined(separator: " \u{00B7} ")
    }

    private var gutterNumbers: Bool { big ? showLineNumbersLarge : showLineNumbers }
    private var gutterCounts: Bool { big ? showSyllablesLarge : showSyllables }

    private var showHint: Bool {
        // At the largest text sizes the hint would crowd out the poem; Press is always in the toolbar.
        !pressHintDismissed && poem.pressedAt == nil && openedWithLines && lineCount >= 4 && !keyboardUp
            && !typeSize.isAccessibilitySize
    }

    var body: some View {
        // Artboard 1, largest text: the writing page grows to the first accessibility size and no further, so a
        // ten-syllable line takes about two rows, the title and its count stay on one line each, and the bar
        // keeps its buttons side by side. Screens opened from it (Reading, Press, Rhymes...) still grow fully.
        sheets(mainContent.dynamicTypeSize(...DynamicTypeSize.accessibility1))
    }

    /// Split from the body so the compiler can check each part in reasonable time.
    private func sheets(_ content: some View) -> some View {
        content
        .fullScreenCover(isPresented: $reading) { ReadingView(poem: poem) }
        .navigationDestination(isPresented: $showVersions) { VersionsView(poem: poem) }
        .sheet(item: $press) { req in
            PressView(request: req, poem: poem)
        }
        .sheet(isPresented: $wordsOpen, onDismiss: { wordRequest = nil }) {
            if let req = wordRequest {
                WordsView(word: req.word, note: req.note) { replacement in replaceWord(req, with: replacement) }
                    .presentationDetents([.medium, .large])
                    // At half height the poem stays usable, and the sheet follows the word at the cursor.
                    .presentationBackgroundInteraction(.enabled(upThrough: .medium))
            }
        }
        .sheet(isPresented: $showScansion) {
            ScansionView(lines: PoemText.lines(poem.body).filter { !$0.isStanzaBreak }.map(\.text),
                         overrides: overrides.counts)
        }
        .sheet(isPresented: $showFormGuide) {
            if let form = poem.poemForm {
                FormGuideView(form: form, poem: poem, overrides: overrides.counts)
            }
        }
        .sheet(item: Binding(get: { fixLine.map { FixLine(line: $0) } }, set: { fixLine = $0?.line })) { item in
            FixSyllablesView(line: item.line)
                .presentationDetents([.medium, .large])
        }
    }

    private var mainContent: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                titleField
                // At the largest sizes the status hides while typing, unless it's carrying the line's count.
                if !(big && keyboardUp && gutterCounts) && (lineCount > 0 || !notebooks.isEmpty) {
                    statusLine
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            // The title and status always keep their height; the poem gives way first, never the title.
            .fixedSize(horizontal: false, vertical: true)

            notes
            if let e = epigraph { epigraphView(e) }
            if showGutterTip && poem.poemForm == nil { gutterLabels }
            poemView

            if showMargin && (!poem.ghostLines.isEmpty || discarded != nil) {
                // The Margin slides up from the bar; under Reduce Motion it fades.
                margin.transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }

            if !keyboardUp && !(barHidden && !voiceOver) {
                bottomBar.transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .background(Color.lnGround)
        .overlay(alignment: .bottom) {
            if let offer = newPoemOffer {
                ToastView(toast: offer) { newPoemOffer = nil }
                    .id(offer.id)
                    .padding(.bottom, keyboardUp ? 8 : 72)
                    .transition(.opacity)
            } else if let offer = titleOffer {
                ToastView(toast: offer) {
                    titleOffer = nil
                    titleOfferBody = nil
                }
                .id(offer.id)
                .padding(.bottom, keyboardUp ? 8 : 72)
                .transition(.opacity)
            } else if versionNotice {
                ToastView(toast: Toast(message: "Earlier version saved", actionTitle: "See") { showVersions = true }) {
                    versionNotice = false
                }
                .padding(.bottom, keyboardUp ? 8 : 72)
                .transition(.opacity)
            }
        }
        .animation(Motion.quick, value: versionNotice)
        .animation(Motion.quick, value: titleOffer?.id)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Read") { reading = true }
                    .disabled(lineCount == 0)
                    .accessibilityIdentifier("openReading")
                    .accessibilityHint(lineCount == 0 ? "Write a line first" : "Shows the poem full screen, whole or one line at a time")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Press") { openPress() }
                    .font(.headline)
                    .disabled(lineCount == 0)
                    .accessibilityIdentifier("openPress")
                    .accessibilityHint(lineCount == 0 ? "Write a line first, then press it" : "Typeset this poem as an image or PDF to share")
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            withAnimation(Motion.quick) { keyboardUp = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(Motion.quick) { keyboardUp = false }
        }
        .onChange(of: poem.body) { old, new in
            // Several lines pasted into an empty, untitled poem: offer the short first line as the title.
            if titleOfferBody != nil, new != titleOfferBody { titleOffer = nil; titleOfferBody = nil }
            // A margin line dragged into the poem has left the Margin.
            if dropping {
                dropping = false
                landDroppedMarginLine(old: old, new: new)
            }
            if newPoemOffer != nil { newPoemOffer = nil }
            if PoemText.isBlank(old), PoemText.isBlank(poem.title), new.contains("\n") {
                let p = PoemImport.poem(pasted: new)
                if !p.title.isEmpty, !p.body.isEmpty { offerTitle(p.title) }
            }
            poem.updatedAt = .now
            VersionKeeper.save(poem, in: context, force: false)
            // The gutter key has done its job once the writer has typed.
            if gutterTipShown { withAnimation(Motion.quick) { gutterTipSeen = true } }
            // The first time a whole line is deleted by hand, mention the Margin once.
            let now = lineCount
            if now < lastLineCount, !cuttingLine, !marginTipSeen, !hideTips { marginTipShown = true }
            lastLineCount = now
            cuttingLine = false
        }
        .onChange(of: selection) { cursorPlaced = true }
        .onChange(of: versionCount) {
            // Shown while the writer is here; a version saved on leaving waits for the next visit.
            if versionCount >= 2, !versionsNoticeSeen, !leaving {
                versionsNoticeSeen = true
                versionNotice = true
            }
        }
        .onChange(of: poem.title) {
            // Return in the title moves to the poem instead of starting a second title line.
            if poem.title.contains("\n") {
                poem.title = poem.title.components(separatedBy: .newlines).joined(separator: " ")
                    .trimmingCharacters(in: .whitespaces)
                titleFocused = false
                bodyFocus += 1
            }
            poem.updatedAt = .now
        }
        .task {
            epigraph = Epigraphs.get(poem.id)
            if versionCount >= 2, !versionsNoticeSeen {
                versionsNoticeSeen = true
                versionNotice = true
            }
            lastLineCount = lineCount
            openedWithLines = lineCount > 0
            if Self.focusPoemFor == poem.id {
                // Quick capture: straight to the line.
                Self.focusPoemFor = nil
                do { try await Task.sleep(for: .milliseconds(450)) } catch { return }
                // Under the lock, the keyboard waits until the writer has unlocked.
                while AppLock.shared.locked {
                    do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
                }
                // A writer who tapped the title meanwhile keeps it: their letters go where they tapped.
                guard !titleFocused else { return }
                bodyFocus += 1
                return
            }
            // A new poem opens ready to type on its first line; most poems are titled last.
            guard PoemText.isBlank(poem.title), PoemText.isBlank(poem.body) else { return }
            do { try await Task.sleep(for: .milliseconds(450)) } catch { return }
            // Under the lock, the keyboard waits until the writer has unlocked.
            while AppLock.shared.locked {
                do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
            }
            guard !titleFocused else { return }
            bodyFocus += 1
        }
        .onChange(of: showGutterTip, initial: true) { if showGutterTip { gutterTipShown = true } }
        .onAppear { leaving = false }
        // Left mid-poem: reopening Lineation within five minutes comes back here.
        .onChange(of: scenePhase) {
            if scenePhase == .background {
                ResumePoem.leftOpen(poem.id)
                // Leaving the app keeps a draft, as leaving the poem does: the version before the next edit is
                // never lost to a closed app.
                VersionKeeper.save(poem, in: context, force: true)
                try? context.save()
            }
            // Back in the app with the poem still open: nothing to resume.
            if scenePhase == .active { ResumePoem.clear() }
        }
        .onDisappear {
            if gutterTipShown { gutterTipSeen = true }
            if marginTipShown { marginTipSeen = true }
            leave()
        }
    }

    /// One note above the poem at a time, so the poem never starts a third of the way down. A chosen form's
    /// bar comes first; tips wait until it's gone.
    @ViewBuilder private var notes: some View {
        if let form = poem.poemForm { formBar(form) }
        else if showMarginTip { marginTip }
        else if showSound && !keyboardUp { soundLegend }
        else if showHint { pressHint }
    }

    private var poemView: some View {
        PoemTextView(text: $poem.body, selection: $selection,
                     display: EditorDisplay(lineNumbers: gutterNumbers, syllables: gutterCounts,
                                            rhymes: showRhymes, sound: showSound,
                                            numberEvery: numberEveryLine ? 1 : 5,
                                            poemSize: poemTextSize > 0 ? poemTextSize : nil,
                                            sans: poemSans, fitLongest: poemFitLongest,
                                            focusStanza: poemFocusStanza,
                                            marked: wordsOpen ? wordRequest?.range : nil),
                     overrides: overrides.counts,
                     focusRequest: bodyFocus,
                     onMoveToMargin: cutLine,
                     onWords: { word, range in openWords(word, range) },
                     onPress: { if lineCount > 0 { openPress() } },
                     marginUndo: marginUndo,
                     onCountTap: { line in fixLine = line },
                     marginCount: poem.ghostLines.count,
                     marginOpen: showMargin,
                     onToggleMargin: { withAnimation(Motion.quick) { showMargin = true } },
                     flash: flash,
                     followWords: wordsOpen,
                     onWordAtCursor: { word, range in openWords(word, range) },
                     onScrollDown: { down in
                         if down != barHidden { withAnimation(Motion.quick) { barHidden = down } }
                     },
                     onTripleReturn: { offerNewPoem() },
                     onDrop: { dropping = true })
            .accessibilityIdentifier("poemBody")
            // The poem sits on paper: the page surface, edge to edge, below the title.
            .background(Color.lnSurface)
            .overlay(alignment: .top) { Rectangle().fill(Color.lnRule).frame(height: 1) }
            .frame(minHeight: big ? (keyboardUp ? 110 : 200) : 140, maxHeight: .infinity)
    }

    private func formBar(_ form: PoemForm) -> some View {
        let lines = PoemText.lines(poem.body).filter { !$0.isStanzaBreak }.map(\.text)
        let notes = FormCheck.notes(for: form, lines: lines, overrides: overrides.counts)
        // Short enough never to be cut off; the guide holds the rest.
        let detail = "\u{00B7} \(lines.count) of \(form.lineCount)"
        return Button { showFormGuide = true } label: {
            HStack(spacing: 5) {
                Text(form.title).font(.poem(.subheadline, weight: 500)).foregroundStyle(Color.lnText)
                Text(detail).font(.footnote).foregroundStyle(Color.lnSecondary)
                Spacer(minLength: 0)
                Text("Guide").font(.subheadline.weight(.medium)).foregroundStyle(Color.lnAccent)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.lnSurface))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.lnRule))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Spacing.page)
        .padding(.bottom, 6)
        .accessibilityLabel("\(form.title), \(lines.count) of \(form.lineCount) lines\(notes.isEmpty ? "" : ", \(notes.count) places where it differs")")
        .accessibilityHint("Shows the form’s structure and how this poem compares")
    }

    private var soundLegend: some View {
        // Side by side when it fits; stacked at the largest sizes, so no word breaks.
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                  : AnyLayout(HStackLayout(spacing: 14))
        return layout {
            HStack(spacing: 6) {
                Text("Abc").underline(true, color: Color.lnAccent).font(.footnote.weight(.semibold))
                Text("same first sound").font(.footnote).fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 6) {
                Text("Abc").font(.footnote.weight(.semibold)).padding(.horizontal, 3).background(Color.lnHighlight)
                Text("same vowel sound").font(.footnote).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Color.lnSecondary)
        .padding(.horizontal, 20)
        .padding(.bottom, 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Sound patterns: underlined words share a first sound, shaded words share a vowel sound")
    }

    private func replaceWord(_ req: WordRequest, with replacement: String) {
        let ns = poem.body as NSString
        guard req.range.location + req.range.length <= ns.length,
              ns.substring(with: req.range) == req.word else { return }
        poem.body = ns.replacingCharacters(in: req.range, with: replacement)
    }

    /// The title wraps while it's being edited and is cut short with an ellipsis at rest. The field is always
    /// there (so tapping it focuses it); at rest a truncated copy is drawn over it.
    private var titleField: some View {
        let resting = !titleFocused && !PoemText.isBlank(poem.title)
        return ZStack(alignment: .topLeading) {
            // Most poems are titled last, so an untitled poem shows a quiet "Add a title", not a big "Title".
            TextField("Title", text: $poem.title, prompt: Text("Add a title").foregroundStyle(Color.lnSecondary), axis: .vertical)
                .font(PoemText.isBlank(poem.title) && !titleFocused ? .body : .poem(.title, weight: 500))
                // At rest the field's own text is clear (the truncated copy shows instead), but the field stays
                // fully tappable.
                .foregroundStyle(resting ? Color.clear : Color.lnText)
                .lineLimit(1...(big ? 2 : (resting ? 3 : 4)))
                .submitLabel(.next)
                .focused($titleFocused)
                .accessibilityIdentifier("poemTitle")
            if resting {
                Text(poem.title)
                    .font(.poem(.title, weight: 500))
                    .foregroundStyle(Color.lnText)
                    .lineLimit(big ? 2 : 3)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    private var showMarginTip: Bool { marginTipShown && !marginTipSeen && poem.ghostLines.isEmpty }

    private var marginTip: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("Not sure about a line? Set it aside instead: it waits in the Margin.")
                .font(.subheadline)
                .foregroundStyle(Color.lnText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Got it") { marginTipSeen = true; marginTipShown = false }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.lnAccent)
                .buttonStyle(TextActionStyle())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.lnSurface))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.lnRule))
        .padding(.horizontal, Spacing.page)
        .padding(.bottom, 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("marginTip")
    }

    private var pressHint: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                  : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        return layout {
            Text("When it\u{2019}s ready, press it into a page.")
                .font(.subheadline)
                .foregroundStyle(Color.lnText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, typeSize.isAccessibilitySize ? 10 : 0)
            HStack(spacing: 12) {
                Button("Press") { openPress() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.lnAccent)
                    .buttonStyle(TextActionStyle())
                Button("Not now") { pressHintDismissed = true }
                    .font(.subheadline)
                    .foregroundStyle(Color.lnSecondary)
                    .buttonStyle(TextActionStyle())
            }
        }
        .padding(.horizontal, 14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.lnSurface))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.lnRule))
        .padding(.horizontal, Spacing.page)
        .padding(.bottom, 6)
        .transition(.opacity)
    }

    /// The gutter key: a one-time tip, the first time numbers appear beside a poem.
    private var showGutterTip: Bool {
        !gutterTipSeen && !hideTips && lineCount > 0 && (gutterCounts || gutterNumbers)
    }

    /// The gutter key, taught in place: "line" over the numbers and "syllables, estimated" over the counts, the
    /// first time numbers show. It goes after the first edit (or a tap).
    private var gutterLabels: some View {
        HStack(alignment: .bottom) {
            if gutterNumbers { Text("line") }
            Spacer(minLength: 8)
            if gutterCounts { Text("syllables,\nestimated").multilineTextAlignment(.trailing) }
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(Color.lnAccent)
        .padding(.horizontal, 4)
        .padding(.top, 6)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .bottom)
        .background(Color.lnSurface)
        .overlay(alignment: .top) { Rectangle().fill(Color.lnRule).frame(height: 1) }
        .contentShape(Rectangle())
        .onTapGesture { gutterTipSeen = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Left of the poem: line numbers. Right: syllables, estimated.")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Hides this key")
        .accessibilityIdentifier("gutterLabels")
        .transition(.opacity)
    }

    private var margin: some View {
        let stacked = typeSize.isAccessibilitySize
        return VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    marginTitle
                    Spacer()
                    marginNote
                }
                VStack(alignment: .leading, spacing: 2) {
                    marginTitle
                    marginNote
                }
            }
            if let d = discarded {
                HStack(spacing: 12) {
                    Text("Discarded \u{201C}\(d.line)\u{201D}")
                        .font(.footnote)
                        .foregroundStyle(Color.lnSecondary)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button("Undo") { undoDiscard() }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.lnAccent)
                        .buttonStyle(TextActionStyle())
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(poem.ghostLines.enumerated()).filter { !keyboardUp || $0.offset == 0 }, id: \.offset) { i, line in
                        let row = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                                          : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
                        row {
                            HangingText([line], style: .callout, italic: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                // Drag a margin line to the exact place in the poem where it belongs.
                                .onDrag {
                                    draggedMargin = (i, line)
                                    return Self.inAppText(line + "\n")
                                }
                            HStack(spacing: 12) {
                                Button("Put back") { putBack(i) }
                                    .accessibilityHidden(voiceOver)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Color.lnAccent)
                                    .buttonStyle(TextActionStyle())
                                Button("Discard") { discard(i) }
                                    .font(.subheadline)
                                    .foregroundStyle(Color.lnSecondary)
                                    .buttonStyle(TextActionStyle())
                                    .accessibilityHidden(voiceOver)
                            }
                        }
                        // With VoiceOver, each margin line is one stop with Put back and Discard as its actions.
                        .accessibilityElement(children: voiceOver ? .combine : .contain)
                        .accessibilityHint(voiceOver ? "Actions: Put back, Discard" : "")
                        .accessibilityAction(named: "Put back") { putBack(i) }
                        .accessibilityAction(named: "Discard") { discard(i) }
                    }
                }
            }
            // Sized to its lines: one line takes one row, and it never takes more than about a third of the screen.
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: keyboardUp ? 50 : (stacked ? 130 : 160))
            .fixedSize(horizontal: false, vertical: poem.ghostLines.count <= 2 || keyboardUp)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Color.lnSurface)
        .overlay(alignment: .top) { Rectangle().fill(Color.lnRule).frame(height: 1) }
    }

    /// Wraps onto a second row at large text sizes instead of clipping.
    /// One row that scrolls sideways at the largest text sizes, so the bar never takes the poem's room;
    /// otherwise it wraps onto a second row instead of clipping.
    private var bottomBar: some View {
        Group {
            if typeSize.isAccessibilitySize {
                // The same word buttons as at every size (artboard 1), two to a row so no word breaks.
                // Each button at its own width, wrapping to the next row when needed (no squeezing, no overlap).
                FlowLayout(spacing: 8) { barItems }
            } else {
                // One row when it fits; otherwise the buttons wrap instead of cutting their words.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { barItems }
                    FlowLayout(spacing: 8) { barItems }
                }
            }
        }
        .labelStyle(.titleAndIcon)
        .padding(.horizontal, Spacing.page)
        .padding(.vertical, 8)
        .background(Color.lnGround)
        .overlay(alignment: .top) { Rectangle().fill(Color.lnRule).frame(height: 1) }
    }

    /// View settings: what shows beside the poem, and how big the poem is set.
    @ViewBuilder private var viewItems: some View {
        Section("Show") {
            Toggle("Line numbers", isOn: big ? $showLineNumbersLarge : $showLineNumbers)
            Toggle("Number every line", isOn: $numberEveryLine)
            Toggle("Syllable counts (estimates)", isOn: big ? $showSyllablesLarge : $showSyllables)
        }
        Section("Poem text") {
            Picker("Poem text size", selection: Binding(
                get: { poemFitLongest ? -1.0 : poemTextSize },
                set: { v in
                    poemFitLongest = v < 0
                    if v >= 0 { poemTextSize = v }
                })) {
                Text("Follow system text size").tag(0.0)
                Text("Fit my longest line").tag(-1.0)
                Text("Small").tag(17.0)
                Text("Medium").tag(20.0)
                Text("Large").tag(24.0)
                Text("Largest").tag(30.0)
            }
            .pickerStyle(.menu)
            Toggle("Sans typeface", isOn: $poemSans)
            Toggle("Current stanza focus", isOn: $poemFocusStanza)
        }
    }

    /// Craft: the tools for looking at a poem's shape and sound.
    @ViewBuilder private var craftItems: some View {
        Section {
            Picker("Form", selection: Binding(get: { poem.form ?? "" }, set: { poem.form = $0.isEmpty ? nil : $0 })) {
                Text("No form").tag("")
                ForEach(PoemForm.allCases) { f in Text(f.title).tag(f.rawValue) }
            }
            .pickerStyle(.menu)
            // Craft marks: rhyme letters and sound patterns together, then back to a clean page.
            Toggle("All craft marks", isOn: Binding(get: { showRhymes && showSound },
                                                    set: { on in showRhymes = on; showSound = on }))
            Toggle("Rhyme letters", isOn: $showRhymes)
            Toggle("Sound patterns", isOn: $showSound)
        }
        Section {
            Button("Scansion") { showScansion = true }
            Button("Correct a syllable count") {
                fixLine = PoemEditing.line(in: poem.body, at: selection.location)
            }
        }
    }

    private func barMenu<Items: View>(_ title: String, icon: String, id: String, full: Bool = false,
                                      @ViewBuilder items: () -> Items) -> some View {
        Menu {
            items()
        } label: {
            Label(title, systemImage: icon)
                .labelStyle(.titleOnly)
                .font(.subheadline.weight(.medium))
                .fixedSize()
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 44)
                // The same capsules as the keyboard bar, so the editor has one bar style.
                .background(.regularMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.lnBorder))
                .contentShape(Capsule())
        }
        .foregroundStyle(Color.lnText)
        // Items read top to bottom in the order written (Form first), even when the menu opens upward.
        .menuOrder(.fixed)
        .accessibilityIdentifier(id)
    }

    /// At the largest text sizes: one full-width Options button holding everything, so no word breaks.
    private func optionsMenu(big: Bool) -> some View {
        barMenu("Options", icon: "slider.horizontal.3", id: "editorOptions", full: true) {
            Button(versionCount == 0 ? "Versions" : (versionCount == 1 ? "1 version" : "\(versionCount) versions")) {
                showVersions = true
            }
            if !poem.ghostLines.isEmpty {
                Button(showMargin ? "Hide the Margin" : "Show the Margin (\(poem.ghostLines.count))") {
                    showMargin.toggle()
                }
            }
            craftItems
            viewItems
        }
    }

    /// Three equal buttons: Versions, Craft, View (and the Margin, when it holds lines).
    @ViewBuilder private var barItems: some View {
        NavigationLink {
            VersionsView(poem: poem)
        } label: {
            Text("Versions").fixedSize().frame(maxWidth: .infinity)
        }
        .buttonStyle(BarButtonStyle())
        .accessibilityLabel(versionCount == 1 ? "Versions, 1 saved" : "Versions, \(versionCount) saved")
        .accessibilityIdentifier("openVersions")

        if !poem.ghostLines.isEmpty && !typeSize.isAccessibilitySize {
            Button {
                withAnimation(Motion.quick) { showMargin.toggle() }
            } label: {
                Text("Margin \u{00B7} \(poem.ghostLines.count)").fixedSize().frame(maxWidth: .infinity)
            }
            .buttonStyle(BarButtonStyle(selected: showMargin))
            .accessibilityLabel("Margin, \(poem.ghostLines.count) \(poem.ghostLines.count == 1 ? "line" : "lines")")
            .accessibilityAddTraits(showMargin ? .isSelected : [])
        }

        barMenu("Craft", icon: "slider.horizontal.3", id: "editorOptions") { craftItems }
        barMenu("View", icon: "eye", id: "editorView") { viewItems }
    }

    /// The status line: the poem's notebook (tap to move it) and its counts.
    private var statusLine: some View {
        HStack(spacing: 0) {
            if !(notebooks.isEmpty && poem.notebook == nil) {
            Menu {
                Picker("Notebook", selection: Binding(get: { poem.notebook?.id.uuidString ?? "" },
                                                      set: { id in poem.notebook = notebooks.first { $0.id.uuidString == id } })) {
                    Text("No notebook").tag("")
                    ForEach(notebooks) { nb in Text(nb.name).tag(nb.id.uuidString) }
                }
            } label: {
                Text(poem.notebook?.name ?? "No notebook")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(poem.notebook == nil ? Color.lnSecondary : Color.lnAccent)
                    .lineLimit(1)
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                    .padding(.vertical, -8)
            }
            .accessibilityLabel("Notebook: \(poem.notebook?.name ?? "none")")
            .accessibilityHint("Moves this poem to another notebook")
            .accessibilityIdentifier("poemNotebook")
            }
            if !status.isEmpty {
                Text((notebooks.isEmpty && poem.notebook == nil ? "" : " \u{00B7} ") + status)
                    .font(.footnote)
                    .foregroundStyle(Color.lnSecondary)
                    .contentTransition(.opacity)
            }
        }
    }

    /// Today's line, when the poem was started from it: another poet's words above the poem, kept apart from it.
    private func epigraphView(_ e: Epigraphs.Epigraph) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HangingText([e.text], style: .callout, italic: true)
                Text(e.poet).font(.footnote).foregroundStyle(Color.lnSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Epigraph: \(e.text), \(e.poet)")
            .accessibilityIdentifier("epigraph")
            Button("Hide") {
                Epigraphs.set(nil, for: poem.id)
                withAnimation(Motion.quick) { epigraph = nil }
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(Color.lnAccent)
            .buttonStyle(TextActionStyle())
            .accessibilityLabel("Hide the epigraph")
        }
        .padding(.leading, gutterNumbers ? 35 : 25)
        .padding(.trailing, 16)
        .padding(.top, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.lnSurface)
        .overlay(alignment: .top) { Rectangle().fill(Color.lnRule).frame(height: 1) }
    }

    /// Offers a pasted poem's short first line as its title. Taking it moves exactly that line (and the blank line
    /// after it) from the poem, and only if the poem still begins that way.
    private func offerTitle(_ title: String) {
        titleOfferBody = poem.body
        titleOffer = Toast(message: "Make \u{201C}\(title)\u{201D} the title?", actionTitle: "Make it the title") {
            let lines = poem.body.components(separatedBy: "\n")
            guard let first = lines.firstIndex(where: { !PoemText.isBlank($0) }),
                  lines[first].trimmingCharacters(in: .whitespaces) == title,
                  lines.indices.contains(first + 1), PoemText.isBlank(lines[first + 1]) else { return }
            poem.title = title
            poem.body = lines[(first + 2)...].joined(separator: "\n")
        }
    }

    /// Rhymes for the word at the cursor. A word with no stress (the, a, of) has no useful rhymes, so the
    /// line's last word is looked up instead.
    /// Text that can be dragged only within Lineation: never to another app or device.
    static func inAppText(_ text: String) -> NSItemProvider {
        let p = NSItemProvider()
        p.registerDataRepresentation(forTypeIdentifier: UTType.utf8PlainText.identifier, visibility: .ownProcess) { done in
            done(Data(text.utf8), nil)
            return nil
        }
        return p
    }

    /// A margin line dropped into the poem leaves the Margin: exactly that line, with its own Undo, and on a row of
    /// its own (a drop in the middle of a line starts a new line for it).
    private func landDroppedMarginLine(old: String, new: String) {
        guard let d = draggedMargin else { return }
        draggedMargin = nil
        let lines = new.components(separatedBy: "\n")
        let before = old.components(separatedBy: "\n").filter { $0 == d.line }.count
        let landed = lines.filter { $0 == d.line }.count > before
        if !landed, new.count > old.count, let r = new.range(of: d.line), new.count - old.count >= d.line.count {
            // Dropped mid-line: give it its own row.
            var fixed = new
            if r.lowerBound > fixed.startIndex, fixed[fixed.index(before: r.lowerBound)] != "\n" {
                fixed.insert("\n", at: r.lowerBound)
            }
            poem.body = fixed
        } else if !landed {
            return
        }
        guard poem.ghostLines.indices.contains(d.index), poem.ghostLines[d.index] == d.line else { return }
        poem.ghostLines.remove(at: d.index)
        let p = poem
        let line = d.line, index = d.index
        // Undo puts the line back in the Margin; a second undo takes it out of the poem. Nothing is lost.
        undoManager?.registerUndo(withTarget: p) { target in
            target.ghostLines.insert(line, at: min(index, target.ghostLines.count))
        }
        flash = LineFlash(range: ((poem.body as NSString).range(of: line)))
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    /// Return three times at the end: the poem may be done and a new one starting.
    private func offerNewPoem() {
        newPoemOffer = Toast(message: "Start a new poem here?", actionTitle: "New poem") {
            // The extra blank lines go; the new poem opens in the same notebook, cursor in it.
            while poem.body.hasSuffix("\n") { poem.body.removeLast() }
            QuickCapture.shared.request(firstLine: nil)
        }
    }

    private func openWords(_ word: String, _ range: NSRange) {
        if !Pronouncer.shared.hasStress(word),
           let last = PoemEditing.lastWord(in: poem.body, at: range.location),
           last.word.lowercased() != word.lowercased() {
            wordRequest = WordRequest(word: last.word, range: last.range,
                                      note: "\u{201C}\(word)\u{201D} has no stress, so these are for the line\u{2019}s last word.")
        } else {
            wordRequest = WordRequest(word: word, range: range)
        }
        wordsOpen = true
    }

    private func openPress() {
        let whole = CardContent(title: poem.title, lines: PoemText.pressLines(poem.body), firstWritten: poem.firstWritten)
        let lines = PoemEditing.selectedLines(in: poem.body, range: selection)
        let selected = lines.isEmpty ? nil : CardContent(title: poem.title, lines: lines, firstWritten: poem.firstWritten)
        pressHintDismissed = true
        press = PressRequest(whole: whole, selection: selected)
    }

    private func cutLine() {
        guard let result = PoemEditing.cutLine(from: poem.body, at: selection.location) else { return }
        cuttingLine = true
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        let line = result.line
        let p = poem
        marginUndo = MarginUndo(undo: { if let k = p.ghostLines.lastIndex(of: line) { p.ghostLines.remove(at: k) } },
                                redo: { p.ghostLines.append(line) })
        poem.body = result.body
        poem.ghostLines.append(result.line)
        discarded = nil
        showMargin = true
        AccessibilityNotification.Announcement("Line set aside").post()
    }

    private var marginTitle: some View {
        Text("Margin")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.lnSecondary)
            .accessibilityAddTraits(.isHeader)
    }

    private var marginNote: some View {
        Text("Set aside, not deleted")
            .font(.footnote)
            .foregroundStyle(Color.lnSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func discard(_ index: Int) {
        guard poem.ghostLines.indices.contains(index) else { return }
        discarded = (poem.ghostLines.remove(at: index), index)
    }

    private func undoDiscard() {
        guard let d = discarded else { return }
        poem.ghostLines.insert(d.line, at: min(d.index, poem.ghostLines.count))
        discarded = nil
    }

    private func putBack(_ index: Int) {
        guard poem.ghostLines.indices.contains(index) else { return }
        let line = poem.ghostLines.remove(at: index)
        let p = poem
        marginUndo = MarginUndo(undo: { p.ghostLines.insert(line, at: min(index, p.ghostLines.count)) },
                                redo: { if let k = p.ghostLines.firstIndex(of: line) { p.ghostLines.remove(at: k) } })
        // Back where the writer is working (after the cursor's line), or at the end if the cursor was never placed.
        let result = PoemEditing.putBack(line, into: poem.body, after: cursorPlaced ? selection.location : nil)
        poem.body = result.body
        selection = NSRange(location: result.range.location, length: 0)
        flash = LineFlash(range: result.range)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        AccessibilityNotification.Announcement("Line put back").post()
    }

    /// Leaving the poem saves the current text as a version. Empty poems are tidied away by the Notebook.
    private func leave() {
        leaving = true
        ResumePoem.clear()
        VersionKeeper.save(poem, in: context, force: true)
    }
}

struct WordRequest: Identifiable {
    let id = UUID()
    let word: String
    let range: NSRange
    /// Why a different word than the one at the cursor is shown, if it is.
    var note: String? = nil
}

private struct FixLine: Identifiable {
    let line: String
    var id: String { line }
}

/// Lets the writer correct the estimated syllable count for any word in a line.
struct FixSyllablesView: View {
    let line: String
    @ObservedObject private var overrides = SyllableOverrides.shared
    @Environment(\.dismiss) private var dismiss

    private var words: [String] {
        var seen = Set<String>()
        return Syllables.words(in: line).filter { seen.insert(Syllables.normalize($0)).inserted }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if words.isEmpty {
                        Text("Put the cursor on a line with words, then try again.")
                            .foregroundStyle(Color.lnSecondary)
                    }
                    ForEach(words, id: \.self) { word in
                        let n = Syllables.count(word: word, overrides: overrides.counts)
                        Stepper(value: Binding(get: { n }, set: { overrides.set($0, for: word) }), in: 1...12) {
                            HStack {
                                Text(word).font(.poem(.body))
                                Spacer()
                                Text("\(n)").monospacedDigit()
                            }
                        }
                        .accessibilityValue("\(n) syllables")
                    }
                } footer: {
                    Text("Counts are estimates. A correction applies to that word everywhere in your notebook.")
                }
            }
            .navigationTitle("Correct counts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

/// Lets one view pick a label style at run time.
struct AnyLabelStyle: LabelStyle {
    private let make: (Configuration) -> AnyView
    init<S: LabelStyle>(_ style: S) { make = { AnyView(style.makeBody(configuration: $0)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}

/// The editor's bar buttons: capsules on the same frosted material as the keyboard bar.
struct BarButtonStyle: ButtonStyle {
    var selected = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .foregroundStyle(selected ? Color.lnOnAccent : Color.lnText)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background {
                if selected { Capsule().fill(Color.lnAccentFill) } else { Capsule().fill(.regularMaterial) }
            }
            .overlay(Capsule().strokeBorder(selected ? Color.clear : Color.lnBorder))
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(Capsule())
    }
}
