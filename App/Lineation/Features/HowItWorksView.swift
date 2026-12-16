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

    private struct Tool: Identifiable {
        let name: String
        let what: String
        let whereToFind: String
        var id: String { name }
    }

    private let writing: [Tool] = [
        Tool(name: "Today\u{2019}s line", what: "One line a day at the top of All poems. Start from this line puts it above a new poem as an epigraph, apart from your own lines; Hide takes it away. Skipping a day changes nothing. Every line comes with the app and is public domain in the United States and wherever copyright runs 70 years after death: published before 1931, by writers (and any translator) who died more than 70 years ago. Nothing is fetched.", whereToFind: "All poems; turn it off in Settings"),
        Tool(name: "Lines and stanzas", what: "Return starts a new line. A blank line (Return twice, or Stanza break in More) starts a new stanza. Long lines wrap with a hanging indent; your line breaks never move.", whereToFind: "In the poem"),
        Tool(name: "Line numbers and syllables", what: "The left numbers count lines, every fifth line like a printed book (or every line, if you choose). The right ones, marked \u{2248}, estimate syllables from a pronouncing dictionary, so a count can be off. At the largest text sizes they\u{2019}re off, and the line you\u{2019}re on shows its count under the title.", whereToFind: "View, under the poem"),
        Tool(name: "Languages", what: "Syllable counts, rhymes and scansion work for English. A line in another script shows a dash instead of a count.", whereToFind: "Beside the poem"),
        Tool(name: "Poem text size and typeface", what: "Set the poem\u{2019}s size apart from the rest of the app, so long lines stay readable at large text sizes. Fit my longest line sizes the poem so its longest line fits on one row. A sans typeface is there too, for anyone who finds it easier to read.", whereToFind: "View, Poem text"),
        Tool(name: "Correct a syllable count", what: "Put the cursor on a line, then fix any word’s count. The correction applies to that word everywhere.", whereToFind: "Craft, Correct a syllable count, or tap a count"),
        Tool(name: "Rhymes and sounds", what: "Rhymes, near rhymes and words that sound alike. Tap one, then Replace or Copy. If the word at the cursor has no stress, the line\u{2019}s last word is looked up.", whereToFind: "Rhymes on the keyboard bar, or select a word and choose Rhymes and sounds"),
        Tool(name: "Margin", what: "Set a line aside without losing it. Put it back where you\u{2019}re working, or discard it later. Every margin line also waits in Margin lines on All poems.", whereToFind: "Set aside on the keyboard bar"),
        Tool(name: "Margin lines", what: "Every margin line from every poem in one list. Put a line back where it came from, or start a new poem with it. Once a week an older line comes back to the top.", whereToFind: "The Margin lines filter in All poems"),
        Tool(name: "Move a line", what: "Hold a line\u{2019}s number and drag it to a new place, or move the line with the cursor up or down. Swipe left on a line\u{2019}s number to set it aside in the Margin. Tap a number to select its line; tap a syllable count to correct it.", whereToFind: "The numbers beside the poem; More on the keyboard bar; VoiceOver actions; Command-Option-arrow keys"),
        Tool(name: "Join with next line", what: "Joins the line with the cursor to the one below it.", whereToFind: "More on the keyboard bar"),
        Tool(name: "Breath mark", what: "A faint mark for a pause inside a line. It shows in the editor and on pressed pages.", whereToFind: "More on the keyboard bar"),
    ]

    private let craft: [Tool] = [
        Tool(name: "Rhyme letters and sound patterns", what: "Letters beside each line show the rhyme scheme. Sound patterns underline words that start alike and shade words that share a vowel.", whereToFind: "Craft"),
        Tool(name: "Scansion", what: "Stressed and unstressed syllables in each line, and the meter the poem leans toward. Stress is an estimate.", whereToFind: "Craft, Scansion"),
        Tool(name: "Forms", what: "Follow a sonnet, villanelle, haiku or another form. A bar above the poem tracks lines and syllables; Guide shows the structure and can arrange your lines.", whereToFind: "Craft, Form"),
    ]

    private let keeping: [Tool] = [
        Tool(name: "Versions", what: "A version saves when you leave a poem and every few minutes while you write. Step back through them, put an old line back, or restore a whole version.", whereToFind: "The Versions button under the poem"),
        Tool(name: "Play the drafts", what: "Watch a poem grow from its first version to now, one version a second. Each version is a notch you feel as you drag.", whereToFind: "Versions"),
        Tool(name: "Keep this version", what: "Marks a version you want to find again.", whereToFind: "Versions"),
        Tool(name: "Notebooks", what: "Separate collections of poems. A poem can be in one notebook or none; every poem is always in All poems.", whereToFind: "Notebooks at the top of the list"),
        Tool(name: "Press", what: "Typesets a poem as a Story image, a square image or PDF pages, with your name and the date it was first written. Select lines first to press only those.", whereToFind: "Press at the top of a poem"),
        Tool(name: "Pressing", what: "Hold the page: it settles, the ink comes up, and Share opens. Share does the same in one tap; Copy puts the page on this iPhone\u{2019}s clipboard. Swipe the page to change paper; tap it to see it full size.", whereToFind: "The Press"),
        Tool(name: "Pressed pages", what: "Every page you share or copy is kept as a small picture on this iPhone, in a row above your pressed poems.", whereToFind: "The Pressed filter in All poems"),
        Tool(name: "Lock", what: "Lineation can ask for Face ID (or Touch ID, or your passcode) when it opens and when you come back to it, and hides your poems in the app switcher. Off until you turn it on.", whereToFind: "Settings, Privacy"),
        Tool(name: "Bring poems in", what: "Add poems from text files (each file becomes a poem) or paste one in, and set the date they were first written.", whereToFind: "Settings, Bring poems in"),
        Tool(name: "Stanza marks", what: "Dots, a star, a rule or a fleuron between stanzas, when reading and on pressed pages. Your poem’s text keeps its plain blank line.", whereToFind: "Settings, The page"),
        Tool(name: "Wastebasket", what: "Deleting a poem or notebook moves it here for 30 days, with every version. Undo appears right away; Restore works any time before then.", whereToFind: "Notebooks, Wastebasket"),
        Tool(name: "The Year in Lines", what: "Your poems from this year as a small book with a cover and contents, saved as a PDF. Free, and for you only.", whereToFind: "Notebooks, and All poems in December"),
        Tool(name: "Read", what: "The poem full screen with nothing else, whole or one line at a time. Tap the left side to step back a line. With VoiceOver, the action Read with line breaks pauses at every line.", whereToFind: "Read at the top of a poem, or swipe right on a poem in the list"),
        Tool(name: "Start a poem from anywhere", what: "Hold the Lineation icon and choose New poem, ask Siri to \u{201C}Start a poem in Lineation\u{201D}, or add Start a poem to the Action button or a shortcut. It opens a new poem in the notebook you last used.", whereToFind: "The Home Screen icon, Siri, the Shortcuts app"),
        Tool(name: "Export", what: "A plain-text copy of every poem in one file, or a file for each poem with all its versions. One poem: hold it in the list and choose Copy text. Free.", whereToFind: "Settings"),
    ]

    var body: some View {
        let list = List {
            section("Writing", writing)
            section("Craft", craft)
            section("Keeping and sharing", keeping)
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

    private func section(_ title: String, _ tools: [Tool]) -> some View {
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
