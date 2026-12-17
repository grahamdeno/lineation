import SwiftData
import SwiftUI
import UIKit

// MARK: - Word strip

/// Rhymes, near rhymes and sound-alikes for a word. Tapping one offers Replace and Copy; nothing in the poem
/// changes until the writer chooses Replace.
struct WordsView: View {
    let word: String
    var note: String? = nil
    let onPick: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var kind = 0
    @State private var results: [[String]] = [[], [], []]
    @State private var loading = true
    @State private var unstressed = false
    @State private var picked: String?
    @State private var copied = 0

    private let kinds = ["Rhymes", "Near rhymes", "Sound-alikes"]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func actions(for p: String) -> some View {
        FlowLayout(spacing: 20) {
            Button("Replace \u{201C}\(word)\u{201D}") {
                onPick(matchCase(p))
                dismiss()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.lnAccent)
            .buttonStyle(TextActionStyle())
            .accessibilityIdentifier("replaceWord")
            Button(copied > 0 ? "Copied" : "Copy") {
                // Stays on this iPhone: never sent to other devices through Universal Clipboard.
                UIPasteboard.general.setItems([["public.utf8-plain-text": matchCase(p)]], options: [.localOnly: true])
                copied += 1
            }
            .font(.subheadline)
            .foregroundStyle(Color.lnSecondary)
            .buttonStyle(TextActionStyle())
            .sensoryFeedback(.success, trigger: copied)
        }
        .accessibilityElement(children: .contain)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                if let note {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(Color.lnSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Spacing.page)
                }
                FlowLayout(spacing: 8) {
                    ForEach(0..<3, id: \.self) { i in
                        Button(kinds[i]) { kind = i; picked = nil }
                            .buttonStyle(ChipStyle(selected: kind == i))
                            .accessibilityAddTraits(kind == i ? .isSelected : [])
                    }
                }
                .padding(.horizontal, Spacing.page)

                if loading {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if results[kind].isEmpty {
                    Text(unstressed && kind < 2
                         ? "\u{201C}\(word)\u{201D} has no stressed syllable, so its rhymes aren’t useful. Try a word that carries a beat."
                         : "No \(kinds[kind].lowercased()) found for \u{201C}\(word)\u{201D}.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Color.lnSecondary)
                        .padding(.horizontal, Spacing.page)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    // A list of words. Tapping one opens Replace and Copy in place; nothing changes until you choose.
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(results[kind], id: \.self) { w in
                                VStack(alignment: .leading, spacing: 6) {
                                    Button { withAnimation(reduceMotion ? nil : Motion.quick) { picked = picked == w ? nil : w; copied = 0 } } label: {
                                        Text(w)
                                            .font(.poem(.body))
                                            .foregroundStyle(Color.lnText)
                                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityHint("Offers Replace and Copy")
                                    .accessibilityAddTraits(picked == w ? .isSelected : [])
                                    if picked == w { actions(for: w) }
                                }
                                .padding(.horizontal, Spacing.page)
                                .padding(.bottom, picked == w ? 10 : 0)
                                .background(picked == w ? Color.lnHighlight : Color.clear)
                                .overlay(alignment: .bottom) {
                                    Rectangle().fill(Color.lnRule).frame(height: 1).padding(.horizontal, Spacing.page)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.top, 8)
            .background(Color.lnGround.ignoresSafeArea())
            .navigationTitle(word)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            // A new word (the sheet follows the cursor) loads its own rhymes.
            .task(id: word) { await load() }
            .onChange(of: word) { picked = nil; kind = 0 }
        }
    }

    private func matchCase(_ w: String) -> String {
        guard let first = word.first, first.isUppercase else { return w }
        return w.prefix(1).uppercased() + w.dropFirst()
    }

    private func load() async {
        loading = true
        let w = word
        let (raw, stressed) = await Task.detached(priority: .userInitiated) { () -> ([[String]], Bool) in
            let p = Pronouncer.shared
            let stressed = p.hasStress(w)
            let rhymes = stressed ? p.rhymes(for: w, limit: 400) : []
            let near = stressed ? p.nearRhymes(for: w, limit: 400) : []
            return ([rhymes, near, p.soundAlikes(for: w, limit: 400)], stressed)
        }.value
        unstressed = !stressed
        // Keep real, everyday words: the dictionary also lists names and abbreviations.
        let checker = UITextChecker()
        let language = UITextChecker.availableLanguages.first { $0 == "en_US" }
            ?? UITextChecker.availableLanguages.first { $0.hasPrefix("en") }
        results = raw.map { list in
            Array(list.filter { Self.isEverydayWord($0, checker: checker, language: language) }.prefix(60))
        }
        loading = false
    }

    static func isEverydayWord(_ w: String, checker: UITextChecker, language: String?) -> Bool {
        guard w.count >= 3, w.contains(where: { "aeiouy".contains($0) }) else { return false }
        guard let language else { return true }
        let r = NSRange(location: 0, length: (w as NSString).length)
        guard checker.rangeOfMisspelledWord(in: w, range: r, startingAt: 0, wrap: false, language: language).location == NSNotFound else {
            return false
        }
        // A word the spell checker would rather capitalize is a name.
        let guesses = checker.guesses(forWordRange: r, in: w, language: language) ?? []
        return !guesses.contains(w.prefix(1).uppercased() + w.dropFirst())
    }
}

/// Lays chips out in rows that wrap.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > width, x > 0 { x = 0; y += row + spacing; row = 0 }
            x += s.width + spacing
            row = max(row, s.height)
        }
        return CGSize(width: width, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += row + spacing; row = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            row = max(row, s.height)
        }
    }
}

// MARK: - Scansion

/// Each line with its stress pattern, syllables and where it goes against the poem's meter.
struct ScansionView: View {
    let lines: [String]
    let overrides: [String: Int]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let scanned = Scansion.scan(lines, overrides: overrides)
        let rhyme = RhymeScheme.letters(for: lines)
        let meter = scanned.first?.meter
        let typicalFeet = scanned.map(\.feet).sorted()[safe: scanned.count / 2] ?? 0
        return NavigationStack {
            List {
                // The key and the overall lean, as one short paragraph above the lines.
                Section {
                    Text("/ stressed \u{00B7} x unstressed. A dot marks a one-syllable word that could go either way. Stress comes from a pronouncing dictionary and is an estimate. "
                         + (meter.map { "Leans toward \(Scansion.meterName($0, feet: typicalFeet).lowercased())." } ?? "No regular meter."))
                        .font(.footnote)
                        .foregroundStyle(Color.lnSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 4, trailing: 20))
                }
                .listRowBackground(Color.clear)

                Section {
                    ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                        let s = scanned[i]
                        let n = Syllables.count(line: line, overrides: overrides)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Line \(i + 1) \u{00B7} about \(n) syllables").font(.footnote).foregroundStyle(Color.lnSecondary)
                                Spacer(minLength: 0)
                                // A rhyme letter only where two lines share it; an unrhymed poem shows none.
                                if let l = rhyme.letters[safe: i], !l.isEmpty, rhyme.shared.contains(l) {
                                    Text("rhyme \(l)").font(.footnote.weight(.bold))
                                        .foregroundStyle(Color.lnSecondary)
                                }
                            }
                            // Each mark sits over the syllables of its own word.
                            FlowLayout(spacing: 8) {
                                ForEach(Array(Scansion.wordBeats(for: line, overrides: overrides).enumerated()), id: \.offset) { _, w in
                                    VStack(spacing: 0) {
                                        Text(Scansion.marks(w.beats))
                                            .font(.system(.caption, design: .monospaced).weight(.semibold))
                                            .foregroundStyle(Color.lnAccent)
                                        Text(w.word).font(.poem(.body)).foregroundStyle(Color.lnInk)
                                    }
                                }
                            }
                            if meter != nil, !s.breaks.isEmpty {
                                Text("Goes against the meter at syllable \(s.breaks.map { String($0 + 1) }.joined(separator: ", "))")
                                    .font(.footnote)
                                    .foregroundStyle(Color.lnAccent)
                            }
                        }
                        .padding(.vertical, 4)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(accessibilityText(i, line, s, n, rhyme.letters[safe: i]))
                    }
                } footer: {
                    if rhyme.shared.isEmpty {
                        Text("No rhyme letters: no two lines here share a rhyme.")
                            .font(.footnote)
                            .foregroundStyle(Color.lnSecondary)
                    }
                }
                .listRowBackground(Color.lnSurface)
            }
            .scrollContentBackground(.hidden)
            .background(Color.lnGround.ignoresSafeArea())
            .navigationTitle("Scansion")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func accessibilityText(_ i: Int, _ line: String, _ s: Scansion.Line, _ n: Int, _ letter: String?) -> String {
        var parts = ["Line \(i + 1): \(line)", "about \(n) syllables"]
        if let letter, !letter.isEmpty { parts.append("rhyme \(letter)") }
        let stresses = s.beats.map { $0 == .stressed ? "stressed" : ($0 == .unstressed ? "unstressed" : "either") }
        parts.append("stresses: " + stresses.joined(separator: ", "))
        if s.meter != nil {
            parts.append(s.breaks.isEmpty ? "fits the meter" : "goes against the meter at syllable \(s.breaks.map { String($0 + 1) }.joined(separator: ", "))")
        }
        return parts.joined(separator: ". ")
    }
}

// MARK: - Form guide

/// A form's structure as slots, how the poem compares, and help with repeated lines.
struct FormGuideView: View {
    let form: PoemForm
    @Bindable var poem: Poem
    let overrides: [String: Int]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    /// The poem as it was before the last reshaping, for Undo.
    @State private var before: String?
    /// Said when there was nothing to change, so the button never seems to do nothing.
    @State private var alreadyInForm = false

    private var lines: [String] { PoemText.lines(poem.body).filter { !$0.isStanzaBreak }.map(\.text) }

    /// Keeps the current text as a version, then reshapes it, so the earlier layout is never lost.
    private func reshape(_ newBody: String) {
        guard newBody != poem.body else { alreadyInForm = true; return }
        alreadyInForm = false
        VersionKeeper.save(poem, in: context, force: true)
        before = poem.body
        poem.body = newBody
    }

    var body: some View {
        let current = lines
        let notes = FormCheck.notes(for: form, lines: current, overrides: overrides)
        let scheme = form.scheme
        return NavigationStack {
            List {
                Section {
                    Text(form.summary).font(.subheadline).foregroundStyle(Color.lnText)
                    if form == .villanelle || form == .pantoum {
                        Button("Fill in the repeated lines") {
                            reshape(form.body(from: form.fillRefrains(current)))
                        }
                        .disabled(current.count < (form == .villanelle ? 3 : 4))
                    }
                    Button("Arrange my lines into the form’s stanzas") {
                        reshape(form.body(from: current))
                    }
                    .disabled(current.isEmpty)
                    if alreadyInForm {
                        Text("Your lines are already in this form\u{2019}s stanzas.")
                            .font(.footnote)
                            .foregroundStyle(Color.lnSecondary)
                            .accessibilityIdentifier("alreadyInForm")
                    }
                    if let previous = before {
                        HStack(spacing: 12) {
                            Text("Done. Your earlier layout is saved in Versions.")
                                .font(.footnote)
                                .foregroundStyle(Color.lnSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button("Undo") {
                                poem.body = previous
                                before = nil
                                alreadyInForm = false
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.lnAccent)
                            .buttonStyle(TextActionStyle())
                        }
                    }
                } footer: {
                    Text("Line counts and rhymes are checked; syllables are estimates.").foregroundStyle(Color.lnSecondary)
                }
                .listRowBackground(Color.lnSurface)

                if !notes.isEmpty {
                    Section(header: SectionLabel("Where it differs")) {
                        ForEach(Array(notes.enumerated()), id: \.offset) { _, n in
                            Text("Line \(n.line): \(n.text)").font(.subheadline)
                        }
                    }
                    .listRowBackground(Color.lnSurface)
                }

                if form == .sestina, current.count >= 6 {
                    Section(header: SectionLabel("End words, stanza by stanza")) {
                        let ends = current.prefix(6).map { RhymeScheme.lastWord($0) ?? "?" }
                        ForEach(Array(PoemForm.sestinaOrder.enumerated()), id: \.offset) { i, order in
                            Text("Stanza \(i + 2): " + order.map { ends[$0 - 1] }.joined(separator: ", "))
                                .font(.subheadline)
                        }
                        Text("Envoi: all six, two to a line").font(.subheadline).foregroundStyle(Color.lnSecondary)
                    }
                    .listRowBackground(Color.lnSurface)
                }

                ForEach(Array(form.stanzas.enumerated()), id: \.offset) { s, size in
                    let start = form.stanzas.prefix(s).reduce(0, +)
                    Section(header: HStack {
                        SectionLabel("Stanza \(s + 1)")
                        Spacer()
                        // The right-hand column, labelled once, so "A 10" isn't read as the line's own count.
                        if s == 0 { SectionLabel(scheme == nil ? "syllables asked" : "rhyme \u{00B7} syllables asked") }
                    }) {
                        ForEach(0..<size, id: \.self) { j in
                            let i = start + j
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text("\(i + 1)").font(.caption.monospacedDigit()).foregroundStyle(Color.lnSecondary)
                                    .frame(minWidth: 20, alignment: .trailing)
                                if let line = current[safe: i], !PoemText.isBlank(line) {
                                    HangingText([line], style: .callout)
                                } else {
                                    Text(slotHint(i)).font(.poem(.callout, italic: true)).foregroundStyle(Color.lnSecondary)
                                }
                                Spacer(minLength: 0)
                                // "A · 10": the rhyme the form asks for, then the syllables it asks for.
                                let asked = [scheme?[safe: i], form.syllableTarget(line: i).map { "\($0)" }].compactMap { $0 }
                                if !asked.isEmpty {
                                    Text(asked.joined(separator: " \u{00B7} "))
                                        .font(.caption.monospacedDigit()).foregroundStyle(Color.lnSecondary)
                                        .fixedSize()
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .listRowBackground(Color.lnSurface)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.lnGround.ignoresSafeArea())
            .navigationTitle(form.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func slotHint(_ i: Int) -> String {
        switch form {
        case .villanelle:
            if [0, 5, 11, 17].contains(i) { return "First refrain (line 1)" }
            if [2, 8, 14, 18].contains(i) { return "Second refrain (line 3)" }
        case .pantoum:
            if i >= 4 && (i % 4 == 0) { return "Repeats line \(i - 2)" }
            if i >= 4 && (i % 4 == 2) { return "Repeats line \(i - 2)" }
        default:
            break
        }
        return "Empty"
    }
}

/// A list section heading in the readable secondary gray (the system's default gray is too faint on our page).
struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).foregroundStyle(Color.lnSecondary) }
}
