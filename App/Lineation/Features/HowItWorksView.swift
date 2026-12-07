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
        Tool(name: "Morning line", what: "One line from a public-domain poem each morning, at the top of All poems. Begin a poem from it puts the line in a new poem's margin. Skipping a day changes nothing.", whereToFind: "All poems; turn it off in Settings"),
        Tool(name: "Lines and stanzas", what: "Return starts a new line. A blank line, or Stanza on the keyboard bar, starts a new stanza. Long lines wrap with a hanging indent; your line breaks never move.", whereToFind: "In the poem"),
        Tool(name: "Line numbers and syllables", what: "The left numbers count lines. The right ones estimate syllables from a pronouncing dictionary, so a count can be off.", whereToFind: "Turn either off in Options"),
        Tool(name: "Correct a syllable count", what: "Put the cursor on a line, then fix any word's count. The correction applies to that word everywhere.", whereToFind: "Options, Correct a syllable count"),
        Tool(name: "Rhymes and sounds", what: "Rhymes, near rhymes and words that sound alike. Tap one to put it in the poem.", whereToFind: "Rhymes on the keyboard bar, or select a word and choose Rhymes and sounds"),
        Tool(name: "Margin", what: "Move a line out of the poem without losing it. Put it back or discard it later.", whereToFind: "More on the keyboard bar, Move line to margin"),
        Tool(name: "Kept lines", what: "Every margin line from every poem in one list. Put a line back where it came from, or start a new poem with it. Once a week an older line comes back to the top.", whereToFind: "The Kept lines filter in All poems"),
        Tool(name: "Join with next line", what: "Joins the line with the cursor to the one below it.", whereToFind: "More on the keyboard bar"),
        Tool(name: "Breath mark", what: "A faint mark for a pause inside a line. It shows in the editor and on pressed pages.", whereToFind: "More on the keyboard bar"),
    ]

    private let craft: [Tool] = [
        Tool(name: "Rhyme letters and sound patterns", what: "Letters beside each line show the rhyme scheme. Sound patterns underline words that start alike and shade words that share a vowel.", whereToFind: "Options, Show"),
        Tool(name: "Scansion", what: "Stressed and unstressed syllables in each line, and the meter the poem leans toward. Stress is an estimate.", whereToFind: "Options, Scansion and line details"),
        Tool(name: "Forms", what: "Follow a sonnet, villanelle, haiku or another form. A bar above the poem tracks lines and syllables; Guide shows the structure and can arrange your lines.", whereToFind: "Options, Form"),
    ]

    private let keeping: [Tool] = [
        Tool(name: "Versions", what: "A version saves when you leave a poem and every few minutes while you write. Step back through them, put an old line back, or restore a whole version.", whereToFind: "The Versions button under the poem"),
        Tool(name: "Play the drafts", what: "Watch a poem grow from its first version to now, one version a second. Each version is a notch you feel as you drag.", whereToFind: "Versions"),
        Tool(name: "Keep this version", what: "Marks the current text as a version you want to find again.", whereToFind: "Options"),
        Tool(name: "Notebooks", what: "Separate collections of poems. A poem can be in one notebook or none; every poem is always in All poems.", whereToFind: "Notebooks at the top of the list"),
        Tool(name: "Press", what: "Typesets a poem as a Story image, a square image or PDF pages, with your name and the date it was first written. Select lines first to press only those.", whereToFind: "Press at the top of a poem"),
        Tool(name: "Pull to press", what: "Pull the handle beside the preview down and the page inks line by line, then Share opens. Share does the same in one tap.", whereToFind: "The Press"),
        Tool(name: "Stanza marks", what: "Dots, a star, a rule or a fleuron between stanzas, when reading and on pressed pages. Your poem's text keeps its plain blank line.", whereToFind: "Settings, The page"),
        Tool(name: "Wastebasket", what: "Deleting a poem or notebook moves it here for 30 days, with every version. Undo appears right away; Restore works any time before then.", whereToFind: "Settings, Wastebasket"),
        Tool(name: "Your year in poems", what: "Your poems from this year as a small book with a cover and contents, saved as a PDF. Free, and for you only.", whereToFind: "Settings, and All poems in December"),
        Tool(name: "Read", what: "The poem full screen with nothing else, whole or one line at a time.", whereToFind: "Read at the top of a poem, or press and hold a poem in the list"),
        Tool(name: "Start a poem from anywhere", what: "Ask Siri to \u{201C}Start a poem in Lineation\u{201D}, search for it in Spotlight, or add Start a poem to the Action button or a shortcut. It opens a new poem in the notebook you last used.", whereToFind: "Siri, Spotlight, the Shortcuts app"),
        Tool(name: "Export", what: "A plain-text copy of every poem, free, to save anywhere.", whereToFind: "Settings"),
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
