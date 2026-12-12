import SwiftData
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var unlock: UnlockStore
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<Poem> { $0.deletedAt == nil }, sort: \Poem.firstWritten) private var poems: [Poem]
    @AppStorage("morningLinesOn") private var morningLinesOn = true
    @AppStorage("paperFollowsDay") private var paperFollowsDay = true
    @AppStorage("stanzaOrnament") private var ornament = StanzaOrnament.space.rawValue
    @AppStorage("writerName") private var writerName = ""
    @ObservedObject private var overrides = SyllableOverrides.shared
    @State private var shareItem: ShareItem?
    @State private var showUnlock = false
    @State private var license: LicenseText?
    @State private var exportFailed = false
    @State private var confirmClear = false

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "?"
        let b = info?["CFBundleVersion"] as? String ?? "?"
        return "Lineation \(v) (\(b))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NavigationLink("How Lineation works") { HowItWorksView() }
                        .accessibilityIdentifier("howItWorks")
                    NavigationLink("The Year in Lines") { AnthologyView(inSheet: false) }
                        .accessibilityIdentifier("yearInPoems")
                    NavigationLink("Wastebasket") { WastebasketView() }
                        .accessibilityIdentifier("wastebasket")
                }

                Section {
                    Toggle("Morning line", isOn: $morningLinesOn)
                    Toggle("Paper follows the time of day", isOn: $paperFollowsDay)
                    Picker("Between stanzas", selection: $ornament) {
                        ForEach(StanzaOrnament.allCases) { o in Text(o.title).tag(o.rawValue) }
                    }
                } header: {
                    Text("The page").foregroundStyle(Color.lnSecondary)
                } footer: {
                    Text("Today\u{2019}s line shows one line a day at the top of All poems. The paper steps through four grays across the day; in Dark Mode the page stays dark. The stanza mark shows when reading and on pressed pages.").foregroundStyle(Color.lnSecondary)
                }

                Section {
                    TextField("Your name", text: $writerName, prompt: Text("Your name").foregroundStyle(Color.lnSecondary))
                        .textContentType(.name)
                } header: {
                    Text("Name on pressed pages").foregroundStyle(Color.lnSecondary)
                }

                Section {
                    if poems.isEmpty {
                        Text("Nothing to export yet.").foregroundStyle(Color.lnSecondary)
                    } else {
                        Button("Export all poems as text") { export() }
                    }
                } header: {
                    Text("Your poems").foregroundStyle(Color.lnSecondary)
                } footer: {
                    Text("Your poems are stored on this iPhone only and included in your iPhone backup. Export makes a plain-text copy of every poem that you can save anywhere. Export is always free.").foregroundStyle(Color.lnSecondary)
                }

                Section {
                    if unlock.purchased {
                        Label("Every style and typeface is unlocked", systemImage: "checkmark")
                    } else {
                        Button("Unlock every style and typeface") { showUnlock = true }
                        if unlock.isTestBuild {
                            Text("All styles are unlocked in this development build.").foregroundStyle(Color.lnSecondary)
                        }
                    }
                    Button("Restore purchases") { Task { await unlock.restore() } }
                } header: {
                    Text("Press styles").foregroundStyle(Color.lnSecondary)
                } footer: {
                    if let m = unlock.message { Text(m).foregroundStyle(Color.lnSecondary) }
                }

                Section {
                    if overrides.counts.isEmpty {
                        Text("No corrections yet.").foregroundStyle(Color.lnSecondary)
                    } else {
                        Button("Clear my syllable corrections", role: .destructive) { confirmClear = true }
                    }
                } header: {
                    Text("Syllable counts").foregroundStyle(Color.lnSecondary)
                } footer: {
                    Text("Counts are estimates. You’ve corrected \(overrides.counts.count) \(overrides.counts.count == 1 ? "word" : "words").").foregroundStyle(Color.lnSecondary)
                }

                Section {
                    Button("Newsreader typeface (SIL Open Font License)") { license = LicenseText(title: "Newsreader", file: "Newsreader-OFL") }
                    Button("CMU Pronouncing Dictionary") { license = LicenseText(title: "CMU Pronouncing Dictionary", file: "CMUdict-LICENSE") }
                } header: {
                    Text("Acknowledgements").foregroundStyle(Color.lnSecondary)
                } footer: {
                    Text("Syllables, stress and rhymes come from the Carnegie Mellon University Pronouncing Dictionary, stored on this iPhone.").foregroundStyle(Color.lnSecondary)
                }

                Section {
                    Link("Privacy policy", destination: Links.privacyPolicy)
                    Link("Help and support", destination: Links.support)
                    Text("Lineation has no accounts, no analytics and no network connection. Nothing leaves this iPhone unless you share or export it.")
                        .font(.footnote)
                        .foregroundStyle(Color.lnSecondary)
                } header: {
                    Text("Privacy").foregroundStyle(Color.lnSecondary)
                } footer: {
                    Text(versionText).foregroundStyle(Color.lnSecondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.lnGround)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(item: $shareItem) { ShareSheet(items: [$0.url]) }
            .alert("Couldn’t make the export", isPresented: $exportFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("The file couldn’t be written. Free up some space on this iPhone, then try again. Your poems are safe.")
            }
            .confirmationDialog("Clear your syllable corrections?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Clear corrections", role: .destructive) { overrides.resetAll() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Counts go back to the dictionary’s estimates. Your poems don’t change.")
            }
            .sheet(isPresented: $showUnlock) { UnlockView().presentationDetents([.medium, .large]) }
            .sheet(item: $license) { item in
                NavigationStack {
                    ScrollView {
                        Text(item.text).font(.footnote.monospaced()).padding(20)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .navigationTitle(item.title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { license = nil } } }
                }
            }
        }
    }

    private func export() {
        let entries = poems.map { NotebookExport.Entry(title: $0.title, body: $0.body, firstWritten: $0.firstWritten, notebook: $0.notebook?.name) }
        let text = NotebookExport.text(entries)
        if let url = try? NotebookExport.temporaryFile(named: "Lineation notebook.txt", data: Data(text.utf8)) {
            shareItem = ShareItem(url: url)
        } else {
            exportFailed = true
        }
    }
}

struct LicenseText: Identifiable {
    let title: String
    let file: String
    var id: String { file }
    var text: String {
        guard let url = Bundle.main.url(forResource: file, withExtension: "txt"),
              let t = try? String(contentsOf: url, encoding: .utf8) else { return "License text not found." }
        return t
    }
}
