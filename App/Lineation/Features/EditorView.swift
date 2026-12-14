import SwiftData
import SwiftUI

struct PressRequest: Identifiable {
    let id = UUID()
    let whole: CardContent
    /// The lines the writer had selected, if any. The Press offers both.
    let selection: CardContent?
}

struct EditorView: View {
    /// Set by quick capture: the next time this poem opens, the cursor goes straight into the poem.
    @MainActor static var focusPoemFor: UUID?
    /// Set by Begin a poem from it: the poem opens with its margin showing the morning's line.
    @MainActor static var showMarginFor: UUID?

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
    @AppStorage("tipMarginSeen") private var marginTipSeen = false
    @AppStorage("versionsNoticeSeen") private var versionsNoticeSeen = false
    @State private var marginTipShown = false
    @State private var savedFlash = false
    @State private var versionNotice = false
    /// The poem already had lines when it was opened (the press hint waits for a return visit).
    @State private var openedWithLines = false
    @State private var lastLineCount = 0
    @State private var cuttingLine = false
    /// The writer has put the cursor somewhere in the poem, so Put back can return a line there.
    @State private var cursorPlaced = false
    @State private var marginUndo: MarginUndo?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var savedTask: Task<Void, Never>?
    @Query(filter: #Predicate<Notebook> { $0.deletedAt == nil }, sort: \Notebook.createdAt) private var notebooks: [Notebook]
    @State private var wordRequest: WordRequest?
    @State private var showScansion = false
    @State private var showFormGuide = false
    @ObservedObject private var overrides = SyllableOverrides.shared
    @State private var selection = NSRange(location: 0, length: 0)
    @State private var press: PressRequest?
    @State private var fixLine: String?
    @State private var keptNotice = false
    @State private var keyboardUp = false
    @State private var showMargin = false
    @State private var showHowItWorks = false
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

    private var status: String {
        let stanzas = PoemText.stanzaCount(poem.body)
        var parts: [String] = []
        if lineCount > 0 {
            parts.append("\(lineCount) \(lineCount == 1 ? "line" : "lines")")
            if stanzas > 1 { parts.append("\(stanzas) stanzas") }
        }
        if keptNotice {
            parts.append("Version kept")
        } else if versionNotice {
            parts.append("Earlier version saved. See Versions.")
        } else if savedFlash {
            parts.append("Saved")
        }
        return parts.isEmpty ? "Start with a line. Return starts the next one." : parts.joined(separator: " · ")
    }

    private var showHint: Bool {
        // At the largest text sizes the hint would crowd out the poem; Press is always in the toolbar.
        !pressHintDismissed && poem.pressedAt == nil && openedWithLines && lineCount >= 4 && !keyboardUp
            && !typeSize.isAccessibilitySize
    }

    var body: some View {
        sheets(mainContent)
    }

    /// Split from the body so the compiler can check each part in reasonable time.
    private func sheets(_ content: some View) -> some View {
        content
        .sheet(isPresented: $showHowItWorks) { HowItWorksView(inSheet: true) }
        .fullScreenCover(isPresented: $reading) { ReadingView(poem: poem) }
        .navigationDestination(isPresented: $showVersions) { VersionsView(poem: poem) }
        .sheet(item: $press) { req in
            PressView(request: req, poem: poem)
        }
        .sheet(item: $wordRequest) { req in
            WordsView(word: req.word) { replacement in replaceWord(req, with: replacement) }
                .presentationDetents([.medium, .large])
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
                // At the largest sizes the status hides while typing, so the poem and title both keep their room.
                if !(big && keyboardUp) {
                    Text(status)
                        .font(.footnote)
                        .foregroundStyle(Color.lnSecondary)
                        .contentTransition(.opacity)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            // The title and status always keep their height; the poem gives way first, never the title.
            .fixedSize(horizontal: false, vertical: true)

            notes
            poemView

            if showMargin && (!poem.ghostLines.isEmpty || discarded != nil) {
                // The Margin slides up from the bar; under Reduce Motion it fades.
                margin.transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }

            if !keyboardUp { bottomBar }
        }
        .background(Color.lnGround)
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
            withAnimation(.easeOut(duration: 0.2)) { keyboardUp = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.2)) { keyboardUp = false }
        }
        .onChange(of: poem.body) {
            poem.updatedAt = .now
            VersionKeeper.save(poem, in: context, force: false)
            flashSaved()
            // The first time a whole line is deleted by hand, mention the Margin once.
            let now = lineCount
            if now < lastLineCount, !cuttingLine, !marginTipSeen, !hideTips { marginTipShown = true }
            lastLineCount = now
            cuttingLine = false
        }
        .onChange(of: selection) { cursorPlaced = true }
        .onChange(of: versionCount) {
            if versionCount == 2, !versionsNoticeSeen {
                versionsNoticeSeen = true
                versionNotice = true
                Task { try? await Task.sleep(for: .seconds(5)); versionNotice = false }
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
            lastLineCount = lineCount
            openedWithLines = lineCount > 0
            if Self.focusPoemFor == poem.id {
                // Quick capture: straight to the line.
                Self.focusPoemFor = nil
                try? await Task.sleep(for: .milliseconds(450))
                // Under the lock, the keyboard waits until the writer has unlocked.
                while AppLock.shared.locked {
                    do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
                }
                bodyFocus += 1
                return
            }
            if Self.showMarginFor == poem.id {
                Self.showMarginFor = nil
                showMargin = true
            }
            // A new poem opens ready to type on its first line; most poems are titled last.
            guard PoemText.isBlank(poem.title), PoemText.isBlank(poem.body) else { return }
            try? await Task.sleep(for: .milliseconds(450))
            // Under the lock, the keyboard waits until the writer has unlocked.
            while AppLock.shared.locked {
                do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
            }
            bodyFocus += 1
        }
        .onChange(of: showGutterTip) { if showGutterTip { gutterTipShown = true } }
        .onDisappear {
            if gutterTipShown { gutterTipSeen = true }
            if marginTipShown { marginTipSeen = true }
            leave()
        }
    }

    /// One note above the poem at a time, so the poem never starts a third of the way down.
    @ViewBuilder private var notes: some View {
        if let form = poem.poemForm { formBar(form) }
        if showGutterTip { gutterTip }
        else if showMarginTip { marginTip }
        else if showSound && !keyboardUp { soundLegend }
        else if showHint { pressHint }
    }

    private var poemView: some View {
        PoemTextView(text: $poem.body, selection: $selection,
                     display: EditorDisplay(lineNumbers: showLineNumbers, syllables: showSyllables,
                                            rhymes: showRhymes, sound: showSound,
                                            numberEvery: numberEveryLine ? 1 : 5,
                                            poemSize: poemTextSize > 0 ? poemTextSize : nil,
                                            sans: poemSans),
                     overrides: overrides.counts,
                     focusRequest: bodyFocus,
                     onMoveToMargin: cutLine,
                     onWords: { word, range in wordRequest = WordRequest(word: word, range: range) },
                     onPress: { if lineCount > 0 { openPress() } },
                     marginUndo: marginUndo,
                     onCountTap: { line in fixLine = line })
            .accessibilityIdentifier("poemBody")
            // The poem sits on paper: the page surface, edge to edge, below the title.
            .background(Color.lnSurface)
            .overlay(alignment: .top) { Rectangle().fill(Color.lnRule).frame(height: 1) }
            .frame(minHeight: big ? (keyboardUp ? 110 : 200) : 140, maxHeight: .infinity)
    }

    private func formBar(_ form: PoemForm) -> some View {
        let lines = PoemText.lines(poem.body).filter { !$0.isStanzaBreak }.map(\.text)
        let notes = FormCheck.notes(for: form, lines: lines, overrides: overrides.counts)
        var detail = "\(lines.count) of \(form.lineCount) lines"
        if let target = form.syllableTarget(line: max(0, lines.count - 1)), !lines.isEmpty {
            detail += " \u{00B7} aim for \(target) syllables"
        }
        if !notes.isEmpty { detail += " \u{00B7} \(notes.count) to look at" }
        return Button { showFormGuide = true } label: {
            HStack(spacing: 10) {
                Text(form.title).font(.poem(.subheadline, weight: 600)).foregroundStyle(Color.lnText)
                Text(detail).font(.footnote).foregroundStyle(Color.lnSecondary).lineLimit(1)
                Spacer(minLength: 0)
                Text("Guide").font(.subheadline.weight(.medium)).foregroundStyle(Color.lnAccent)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.lnSurface))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.lnRule))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
        .accessibilityHint("Shows the form’s structure and how this poem compares")
    }

    private var soundLegend: some View {
        HStack(spacing: 14) {
            HStack(spacing: 6) {
                Text("Abc").underline(true, color: Color.lnAccent).font(.footnote.weight(.semibold))
                Text("same first sound").font(.footnote)
            }
            HStack(spacing: 6) {
                Text("Abc").font(.footnote.weight(.semibold)).padding(.horizontal, 3).background(Color.lnHighlight)
                Text("same vowel sound").font(.footnote)
            }
            Spacer(minLength: 0)
        }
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
            TextField("Title", text: $poem.title, prompt: Text("Title").foregroundStyle(Color.lnSecondary), axis: .vertical)
                .font(.poem(.title, weight: 500))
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

    private func flashSaved() {
        savedFlash = true
        savedTask?.cancel()
        savedTask = Task {
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { savedFlash = false }
        }
    }

    private var showMarginTip: Bool { marginTipShown && !marginTipSeen && poem.ghostLines.isEmpty }

    private var marginTip: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("Not sure about a line? Set it aside in the Margin instead: More, then Set line aside.")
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
        .padding(.horizontal, 16)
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
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
        .transition(.opacity)
    }

    /// The gutter key: a one-time tip, the first time numbers appear beside a poem.
    private var showGutterTip: Bool {
        !gutterTipSeen && !hideTips && lineCount > 0 && (showSyllables || showLineNumbers)
    }

    private var gutterTip: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("Left: line numbers. Right: syllables, estimated (\u{2248}).")
                .font(.subheadline)
                .foregroundStyle(Color.lnText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Got it") { gutterTipSeen = true }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.lnAccent)
                .buttonStyle(TextActionStyle())
                .accessibilityIdentifier("tipGotIt")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.lnSurface))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.lnRule))
        .contentShape(Rectangle())
        .onTapGesture { gutterTipSeen = true }
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gutterTip")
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
                            Text(line)
                                .font(.poem(.callout, italic: true))
                                .foregroundStyle(Color.lnText)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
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
                // One full-width word button; Versions and the margin are its first items, so no word breaks.
                optionsMenu(big: true)
            } else {
                FlowLayout(spacing: 8) { barItems }
            }
        }
        .labelStyle(.titleAndIcon)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.lnGround)
        .overlay(alignment: .top) { Rectangle().fill(Color.lnRule).frame(height: 1) }
    }

    /// View settings: what shows beside the poem, and how big the poem is set.
    @ViewBuilder private var viewItems: some View {
        Section("Show") {
            Toggle("Line numbers", isOn: $showLineNumbers)
            Toggle("Number every line", isOn: $numberEveryLine)
            Toggle("Syllable counts (estimates)", isOn: $showSyllables)
            Toggle("Rhyme letters", isOn: $showRhymes)
            Toggle("Sound patterns", isOn: $showSound)
        }
        Section("Poem text") {
            Picker("Poem text size", selection: $poemTextSize) {
                Text("Follow system text size").tag(0.0)
                Text("Small").tag(17.0)
                Text("Medium").tag(20.0)
                Text("Large").tag(24.0)
                Text("Largest").tag(30.0)
            }
            .pickerStyle(.menu)
            Toggle("Sans typeface", isOn: $poemSans)
        }
    }

    /// Things about this poem: its form and notebook, keeping a version, scansion and help.
    @ViewBuilder private var poemItems: some View {
        Section {
            Picker("Form", selection: Binding(get: { poem.form ?? "" }, set: { poem.form = $0.isEmpty ? nil : $0 })) {
                Text("No form").tag("")
                ForEach(PoemForm.allCases) { f in Text(f.title).tag(f.rawValue) }
            }
            .pickerStyle(.menu)
            Picker("Notebook", selection: Binding(get: { poem.notebook?.id.uuidString ?? "" },
                                                  set: { id in poem.notebook = notebooks.first { $0.id.uuidString == id } })) {
                Text("No notebook").tag("")
                ForEach(notebooks) { nb in Text(nb.name).tag(nb.id.uuidString) }
            }
            .pickerStyle(.menu)
            Button("Keep this version") { keep() }
        }
        Section {
            Button("Scansion") { showScansion = true }
            Button("Correct a syllable count") {
                fixLine = PoemEditing.line(in: poem.body, at: selection.location)
            }
            Button("How Lineation works") { showHowItWorks = true }
        }
    }

    private func barMenu<Items: View>(_ title: String, icon: String, id: String, full: Bool = false,
                                      @ViewBuilder items: () -> Items) -> some View {
        Menu {
            items()
        } label: {
            Label(title, systemImage: icon)
                .labelStyle(full ? AnyLabelStyle(.titleOnly) : AnyLabelStyle(.titleAndIcon))
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .frame(maxWidth: full ? .infinity : nil, minHeight: 44)
                // The same capsules as the keyboard bar, so the editor has one bar style.
                .background(.regularMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.lnBorder))
                .contentShape(Capsule())
        }
        .foregroundStyle(Color.lnText)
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
            poemItems
            viewItems
        }
    }

    @ViewBuilder private var barItems: some View {
        Group {
            NavigationLink {
                VersionsView(poem: poem)
            } label: {
                Label(versionCount == 0 ? "Versions" : (versionCount == 1 ? "1 version" : "\(versionCount) versions"),
                      systemImage: "clock.arrow.circlepath")
            }
            .buttonStyle(BarButtonStyle())
            .accessibilityIdentifier("openVersions")

            if !poem.ghostLines.isEmpty && !typeSize.isAccessibilitySize {
                Button {
                    withAnimation(.easeOut(duration: 0.2)) { showMargin.toggle() }
                } label: {
                    Label("Margin \u{00B7} \(poem.ghostLines.count) \(poem.ghostLines.count == 1 ? "line" : "lines")", systemImage: "text.badge.minus")
                }
                .buttonStyle(BarButtonStyle(selected: showMargin))
                .accessibilityAddTraits(showMargin ? .isSelected : [])
            }

            barMenu("View", icon: "eye", id: "editorView") { viewItems }
            barMenu("Poem", icon: "slider.horizontal.3", id: "editorOptions") { poemItems }
        }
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
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        AccessibilityNotification.Announcement("Line put back").post()
    }

    private func keep() {
        VersionKeeper.save(poem, in: context, force: true, kept: true)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        keptNotice = true
        AccessibilityNotification.Announcement("Version kept").post()
        Task {
            try? await Task.sleep(for: .seconds(3))
            keptNotice = false
        }
    }

    /// Leaving the poem saves the current text as a version. Empty poems are tidied away by the Notebook.
    private func leave() {
        VersionKeeper.save(poem, in: context, force: true)
    }
}

struct WordRequest: Identifiable {
    let id = UUID()
    let word: String
    let range: NSRange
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
            .navigationTitle("Syllable counts")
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
