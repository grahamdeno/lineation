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
                    .font(.system(.title, design: .serif).weight(.medium))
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

            if showHint { pressHint }

            PoemTextView(text: $poem.body, selection: $selection,
                         showNumbers: showLineNumbers, showSyllables: showSyllables,
                         overrides: overrides.counts,
                         onMoveToMargin: cutLine)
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
        .sheet(item: Binding(get: { fixLine.map { FixLine(line: $0) } }, set: { fixLine = $0?.line })) { item in
            FixSyllablesView(line: item.line)
                .presentationDetents([.medium, .large])
        }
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
                                .font(.system(.callout, design: .serif).italic())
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

    private var bottomBar: some View {
        HStack(spacing: 8) {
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

            Spacer(minLength: 0)

            Menu {
                Toggle("Syllable counts", isOn: $showSyllables)
                Toggle("Line numbers", isOn: $showLineNumbers)
                Divider()
                Button("Correct a syllable count") {
                    fixLine = PoemEditing.line(in: poem.body, at: selection.location)
                }
                Button("Keep this version") { keep() }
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
                                Text(word).font(.system(.body, design: .serif))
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
