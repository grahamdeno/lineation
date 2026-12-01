import SwiftData
import SwiftUI

struct PressRequest: Identifiable {
    let id = UUID()
    let content: CardContent
    let isSelection: Bool
}

struct EditorView: View {
    @Bindable var poem: Poem
    @Environment(\.modelContext) private var context
    @AppStorage("showSyllables") private var showSyllables = true
    @AppStorage("showLineNumbers") private var showLineNumbers = true
    @ObservedObject private var overrides = SyllableOverrides.shared
    @State private var selection = NSRange(location: 0, length: 0)
    @State private var press: PressRequest?
    @State private var fixLine: String?
    @State private var keptNotice = false

    private var versionCount: Int { poem.versions.count }

    var body: some View {
        VStack(spacing: 0) {
            TextField("Title", text: $poem.title, axis: .vertical)
                .font(.system(.title, design: .serif).weight(.medium))
                .foregroundStyle(Color.lnText)
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .submitLabel(.next)
                .accessibilityIdentifier("poemTitle")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Button(showSyllables ? "Syllables on" : "Syllables off") { showSyllables.toggle() }
                        .buttonStyle(ChipStyle(selected: showSyllables))
                        .accessibilityHint("Estimated syllable counts beside each line")
                    Button(showLineNumbers ? "Line numbers on" : "Line numbers off") { showLineNumbers.toggle() }
                        .buttonStyle(ChipStyle(selected: showLineNumbers))
                    NavigationLink {
                        VersionsView(poem: poem)
                    } label: {
                        Text(versionCount == 1 ? "1 version" : "\(versionCount) versions")
                    }
                    .buttonStyle(ChipStyle(selected: false))
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
            }

            PoemTextView(text: $poem.body, selection: $selection,
                         showNumbers: showLineNumbers, showSyllables: showSyllables,
                         overrides: overrides.counts)
                .accessibilityIdentifier("poemBody")
                .frame(maxHeight: .infinity)

            if !poem.ghostLines.isEmpty { margin }

            bottomBar
        }
        .background(Color.lnGround)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Press the whole poem") { pressWhole() }
                    Button("Press the selected lines") { pressSelection() }
                        .disabled(selection.length == 0)
                } label: {
                    Text("Press").font(.headline)
                } primaryAction: {
                    if selection.length > 0 { pressSelection() } else { pressWhole() }
                }
                .accessibilityHint("Typeset this poem as an image or PDF to share")
            }
        }
        .onChange(of: poem.body) {
            poem.updatedAt = .now
            VersionKeeper.save(poem, in: context, force: false)
        }
        .onChange(of: poem.title) { poem.updatedAt = .now }
        .onDisappear { VersionKeeper.save(poem, in: context, force: true) }
        .sheet(item: $press) { req in
            PressView(content: req.content, poem: poem)
        }
        .sheet(item: Binding(get: { fixLine.map { FixLine(line: $0) } }, set: { fixLine = $0?.line })) { item in
            FixSyllablesView(line: item.line)
                .presentationDetents([.medium, .large])
        }
    }

    private var margin: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Margin")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.lnSecondary)
                .accessibilityAddTraits(.isHeader)
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(poem.ghostLines.enumerated()), id: \.offset) { i, line in
                        HStack(alignment: .firstTextBaseline) {
                            Text(line)
                                .font(.system(.callout, design: .serif))
                                .foregroundStyle(Color.lnSecondary)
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
            .frame(maxHeight: 140)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(Color.lnSurface)
        .overlay(alignment: .top) { Rectangle().fill(Color.lnRule).frame(height: 1) }
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            Text(keptNotice ? "Version kept" : (versionCount == 0 ? "Not saved as a version yet" : "Saved · version \(versionCount)"))
                .font(.footnote)
                .foregroundStyle(Color.lnSecondary)
                .lineLimit(2)
            Spacer()
            Menu("Line") {
                Button("Move this line to the margin") { cutLine() }
                Button("Correct a syllable count") {
                    fixLine = PoemEditing.line(in: poem.body, at: selection.location)
                }
            }
            .font(.subheadline.weight(.medium))
            .frame(minHeight: 44)
            Button("Keep this version") { keep() }
                .buttonStyle(ChipStyle(selected: false))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(Color.lnGround)
        .overlay(alignment: .top) { Rectangle().fill(Color.lnRule).frame(height: 1) }
    }

    private func pressWhole() {
        press = PressRequest(content: CardContent(title: poem.title, lines: PoemText.pressLines(poem.body),
                                                  firstWritten: poem.firstWritten), isSelection: false)
    }

    private func pressSelection() {
        let lines = PoemEditing.selectedLines(in: poem.body, range: selection)
        guard !lines.isEmpty else { return pressWhole() }
        press = PressRequest(content: CardContent(title: poem.title, lines: lines, firstWritten: poem.firstWritten),
                             isSelection: true)
    }

    private func cutLine() {
        guard let result = PoemEditing.cutLine(from: poem.body, at: selection.location) else { return }
        poem.body = result.body
        poem.ghostLines.append(result.line)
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
