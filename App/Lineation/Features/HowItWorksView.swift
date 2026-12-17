import SwiftUI

/// Every tool in Lineation, what it does and where it lives. Works offline; nothing here needs the website.
struct HowItWorksView: View {
    /// True when shown as a sheet from the editor, so it carries its own Done button.
    var inSheet = false
    @Environment(\.dismiss) private var dismiss
    @AppStorage("hasSeenWelcome") private var hasSeenWelcome = true
    @AppStorage("tipGutterSeen") private var gutterTipSeen = false
    @AppStorage("pressSetupDone") private var pressSetupDone = false
    @State private var tipsReset = false
    @State private var query = ""

    private struct Tool: Identifiable {
        let name: String
        let what: String
        let whereToFind: String
        var id: String { name }
    }

    private let writing: [Tool] = [
        Tool(name: "Today\u{2019}s line", what: "One line a day at the top of All poems, from poets long out of copyright. Start from this line puts it above a new poem as an epigraph, apart from your own lines; Hide takes it away. Skipping a day changes nothing. Nothing is fetched.", whereToFind: "All poems; turn it off in Settings"),
        Tool(name: "Lines and stanzas", what: "Return starts a new line. A blank line (Return twice, or Stanza break in More) starts a new stanza. Long lines wrap with a hanging indent; your line breaks never move.", whereToFind: "In the poem"),
        Tool(name: "Line numbers and syllables", what: "Numbers on the left count lines. Counts on the right, marked \u{2248}, estimate syllables from a pronouncing dictionary, so a count can be off: tap one to correct any word, everywhere. At the largest text sizes the line you\u{2019}re on shows its count under the title.", whereToFind: "View; Craft, Correct a syllable count"),
        Tool(name: "Poem size, typeface and focus", what: "Set the poem\u{2019}s size apart from the app, or Fit my longest line so the longest line fits on one row. A sans typeface is there for anyone who finds it easier. Current stanza focus dims the other stanzas while you type.", whereToFind: "View, Poem text"),
        Tool(name: "Rhymes and sounds", what: "Rhymes, near rhymes and words that sound alike. Tap one, then Replace or Copy. If the word at the cursor has no stress, the line\u{2019}s last word is looked up.", whereToFind: "Rhymes on the keyboard bar, or select a word and choose Rhymes and sounds"),
        Tool(name: "Margin", what: "Set a line aside without losing it, then put it back where you\u{2019}re working, or drag it to the exact place. Every margin line from every poem also waits in Margin lines on All poems, and once a week an older one comes back to the top.", whereToFind: "Set aside on the keyboard bar; the Margin lines filter"),
        Tool(name: "Move a line", what: "Hold a line\u{2019}s number and drag it to a new place, or use Move up and Move down. Swipe left on a number to set the line aside. Tap a number to select its line.", whereToFind: "The numbers beside the poem; More on the keyboard bar; VoiceOver actions"),
    ]

    private let craft: [Tool] = [
        Tool(name: "Rhyme letters and sound patterns", what: "Letters beside each line show the rhyme scheme. Sound patterns underline words that start alike and shade words that share a vowel.", whereToFind: "Craft"),
        Tool(name: "Scansion", what: "Stress marks over each word\u{2019}s syllables, and the meter the poem leans toward. Stress is an estimate.", whereToFind: "Craft, Scansion"),
        Tool(name: "Forms", what: "Follow a sonnet, villanelle, haiku or another form. A bar above the poem tracks lines; Guide shows the structure and can arrange your lines.", whereToFind: "Craft, Form"),
    ]

    private let keeping: [Tool] = [
        Tool(name: "Versions", what: "A version saves as you write and when you leave a poem. Step back through them, Play the drafts, Keep the ones you want to find again, put an old line back, restore a whole version with Undo, or Compare with now to bring back one stanza.", whereToFind: "Versions under the poem"),
        Tool(name: "Press", what: "Typesets a poem as a Story image, a square image, PDF pages or plain text, with your name and the date it was first written. Hold the page to press it; swipe it to change paper. Select lines first to press only those.", whereToFind: "Press at the top of a poem"),
        Tool(name: "Read and Listen", what: "The poem full screen, whole or one line at a time. Listen reads it aloud with this iPhone\u{2019}s voice, pausing at each line. Nothing leaves the phone.", whereToFind: "Read at the top of a poem, or swipe right on a poem in the list"),
        Tool(name: "The Year in Lines", what: "Your poems from this year as a small book with a cover and contents, saved as a PDF. Free, and for you only.", whereToFind: "Notebooks; and All poems in December once you have five poems from this year"),
        Tool(name: "Let it rest", what: "A poem leaves the list for a week, then comes back at the top. No reminders. Bring it back sooner from its menu or by searching.", whereToFind: "Hold a poem in the list"),
        Tool(name: "Start a poem from anywhere", what: "The Today\u{2019}s line widget starts a poem from the day\u{2019}s line (it shows the day\u{2019}s first line, not one you skipped to). The New poem control works from the Lock Screen, Control Center or the Action button. You can also hold the Lineation icon, ask Siri to \u{201C}Start a poem in Lineation\u{201D}, or press Return three times at the end of a poem. With the lock on, Write a new line on the lock page keeps a line without unlocking.", whereToFind: "Widgets and controls; the Home Screen icon; Siri; the lock page"),
        Tool(name: "Bring poems in", what: "Add plain-text files as poems, into the notebook that\u{2019}s open, or paste a poem into a new one: a short first line can become its title.", whereToFind: "Notebooks, Add poems from files"),
    ]

    var body: some View {
        let list = List {
            if !query.trimmingCharacters(in: .whitespaces).isEmpty
                && [writing, craft, keeping].allSatisfy({ filtered($0).isEmpty }) {
                Text("No tools match \u{201C}\(query)\u{201D}.").foregroundStyle(Color.lnSecondary)
            }
            section("Writing", filtered(writing))
            section("Craft", filtered(craft))
            section("Keeping and sharing", filtered(keeping))
            Section {
                Button("Show the welcome again") {
                    hasSeenWelcome = false
                    dismiss()
                }
                .foregroundStyle(Color.lnAccent)
                Button(tipsReset ? "Tips will show again" : "Show tips again") {
                    gutterTipSeen = false
                    pressSetupDone = false
                    tipsReset = true
                }
                .foregroundStyle(Color.lnAccent)
                .disabled(tipsReset)
            } footer: {
                Text("Everything in Lineation stays on this iPhone. Nothing here needs a connection.").foregroundStyle(Color.lnSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.lnGround)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search the tools")
        .navigationTitle("How Lineation works")
        .navigationBarTitleDisplayMode(.inline)

        if inSheet {
            NavigationStack {
                list.toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            }
        } else {
            list
        }
    }

    private func filtered(_ tools: [Tool]) -> [Tool] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return tools }
        return tools.filter { $0.name.localizedCaseInsensitiveContains(q) || $0.what.localizedCaseInsensitiveContains(q) }
    }

    @ViewBuilder private func section(_ title: String, _ tools: [Tool]) -> some View {
        if !tools.isEmpty {
        Section(title) {
            ForEach(tools) { tool in
                VStack(alignment: .leading, spacing: 4) {
                    Text(tool.name).font(.headline).foregroundStyle(Color.lnText)
                    Text(tool.what).font(.subheadline).foregroundStyle(Color.lnText)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(tool.whereToFind).font(.footnote).foregroundStyle(Color.lnSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            }
        }
        .listRowBackground(Color.lnSurface)
        }
    }
}
