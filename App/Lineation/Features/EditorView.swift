import SwiftData
import SwiftUI

struct PressRequest: Identifiable {
    let id = UUID()
    let whole: CardContent
    /// The lines the writer had selected, if any. The Press offers both.
    let selection: CardContent?
}

struct EditorView: View {
    @Bindable var poem: Poem
    @Environment(\.modelContext) private var context
    @AppStorage("showSyllables") private var showSyllables = true
    @AppStorage("showLineNumbers") private var showLineNumbers = true
    @AppStorage("pressHintDismissed") private var pressHintDismissed = false
    @AppStorage("showRhymes") private var showRhymes = false
    @AppStorage("showSound") private var showSound = false
    @Query(sort: \Notebook.createdAt) private var notebooks: [Notebook]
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
        } else if versionCount > 0 {
            parts.append("Saved")
        }
        return parts.isEmpty ? "Start with a line. Return starts the next one." : parts.joined(separator: " · ")
    }

    private var showHint: Bool {
        !pressHintDismissed && poem.pressedAt == nil && lineCount >= 2 && !keyboardUp
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                TextField("Title", text: $poem.title, prompt: Text("Title").foregroundStyle(Color.lnSecondary), axis: .vertical)
                    .font(.poem(.title, weight: 500))
                    .foregroundStyle(Color.lnText)
                    .submitLabel(.next)
                    .accessibilityIdentifier("poemTitle")
                Text(status)
                    .font(.footnote)
                    .foregroundStyle(Color.lnSecondary)
                    .contentTransition(.opacity)
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity, alignment: .leading)

            if let form = poem.poemForm { formBar(form) }
            if showSound && !keyboardUp { soundLegend }
            if showHint { pressHint }

            PoemTextView(text: $poem.body, selection: $selection,
                         display: EditorDisplay(lineNumbers: showLineNumbers, syllables: showSyllables,
                                                rhymes: showRhymes, sound: showSound),
                         overrides: overrides.counts,
                         onMoveToMargin: cutLine,
                         onWords: { word, range in wordRequest = WordRequest(word: word, range: range) })
                .accessibilityIdentifier("poemBody")
                .frame(maxHeight: .infinity)

            if showMargin && !poem.ghostLines.isEmpty { margin }

            if !keyboardUp { bottomBar }
        }
        .background(Color.lnGround)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Press") { openPress() }
                    .font(.headline)
                    .disabled(lineCount == 0)
                    .accessibilityIdentifier("openPress")
                    .accessibilityHint("Typeset this poem as an image or PDF to share")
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
        }
        .onChange(of: poem.title) { poem.updatedAt = .now }
        .onDisappear(perform: leave)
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
        .accessibilityHint("Shows the form's structure and how this poem compares")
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

    private var pressHint: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("Happy with it? Press it into a page you can share.")
                .font(.subheadline)
                .foregroundStyle(Color.lnText)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Press") { openPress() }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
            Button("Not now") { pressHintDismissed = true }
                .font(.subheadline)
                .foregroundStyle(Color.lnSecondary)
                .frame(minHeight: 44)
        }
        .padding(.horizontal, 14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.lnSurface))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.lnRule))
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
        .transition(.opacity)
    }

    private var margin: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Margin")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.lnSecondary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("Lines you moved out of the poem")
                    .font(.footnote)
                    .foregroundStyle(Color.lnSecondary)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(poem.ghostLines.enumerated()), id: \.offset) { i, line in
                        HStack(alignment: .center, spacing: 12) {
                            Text(line)
                                .font(.poem(.callout, italic: true))
                                .foregroundStyle(Color.lnText)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button("Put back") { putBack(i) }
                                .font(.subheadline.weight(.medium))
                                .frame(minHeight: 44)
                            Button("Discard") { poem.ghostLines.remove(at: i) }
                                .font(.subheadline)
                                .foregroundStyle(Color.lnSecondary)
                                .frame(minHeight: 44)
                        }
                    }
                }
            }
            .frame(maxHeight: 160)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Color.lnSurface)
        .overlay(alignment: .top) { Rectangle().fill(Color.lnRule).frame(height: 1) }
    }

    /// Wraps onto a second row at large text sizes instead of clipping.
    private var bottomBar: some View {
        FlowLayout(spacing: 8) {
            NavigationLink {
                VersionsView(poem: poem)
            } label: {
                Label(versionCount == 1 ? "1 version" : "\(versionCount) versions", systemImage: "clock.arrow.circlepath")
            }
            .buttonStyle(ChipStyle(selected: false))
            .accessibilityIdentifier("openVersions")

            if !poem.ghostLines.isEmpty {
                Button {
                    withAnimation { showMargin.toggle() }
                } label: {
                    Label("Margin \(poem.ghostLines.count)", systemImage: "text.badge.minus")
                }
                .buttonStyle(ChipStyle(selected: showMargin))
            }

            Menu {
                Section("Show") {
                    Toggle("Line numbers", isOn: $showLineNumbers)
                    Toggle("Syllable counts", isOn: $showSyllables)
                    Toggle("Rhyme letters", isOn: $showRhymes)
                    Toggle("Sound patterns", isOn: $showSound)
                }
                Section {
                    Button("Scansion and line details") { showScansion = true }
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
                }
                Section {
                    Button("Correct a syllable count") {
                        fixLine = PoemEditing.line(in: poem.body, at: selection.location)
                    }
                    Button("Keep this version") { keep() }
                }
            } label: {
                Label("Options", systemImage: "slider.horizontal.3")
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .overlay(Capsule().strokeBorder(Color.lnBorder))
            }
            .foregroundStyle(Color.lnText)
            .accessibilityIdentifier("editorOptions")
        }
        .labelStyle(.titleAndIcon)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.lnGround)
        .overlay(alignment: .top) { Rectangle().fill(Color.lnRule).frame(height: 1) }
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
        poem.body = result.body
        poem.ghostLines.append(result.line)
        showMargin = true
    }

    private func putBack(_ index: Int) {
        guard poem.ghostLines.indices.contains(index) else { return }
        let line = poem.ghostLines.remove(at: index)
        poem.body = PoemEditing.putBack(line, into: poem.body)
    }

    private func keep() {
        VersionKeeper.save(poem, in: context, force: true, kept: true)
        keptNotice = true
        Task {
            try? await Task.sleep(for: .seconds(2))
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
