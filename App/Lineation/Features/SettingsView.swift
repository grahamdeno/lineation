import SwiftData
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var unlock: UnlockStore
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Poem.firstWritten) private var poems: [Poem]
    @AppStorage("writerName") private var writerName = ""
    @ObservedObject private var overrides = SyllableOverrides.shared
    @State private var shareItem: ShareItem?
    @State private var showUnlock = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Your name", text: $writerName, prompt: Text("Your name").foregroundStyle(Color.lnSecondary))
                        .textContentType(.name)
                } header: {
                    Text("Name on pressed cards")
                }

                Section {
                    if poems.isEmpty {
                        Text("Nothing to export yet.").foregroundStyle(Color.lnSecondary)
                    } else {
                        Button("Export notebook as text") { export() }
                    }
                } header: {
                    Text("Your poems")
                } footer: {
                    Text("Your poems are stored on this iPhone only and included in your iPhone backup. Export makes a plain-text copy of every poem that you can save anywhere. Export is always free.")
                }

                Section {
                    if unlock.purchased {
                        Label("Letterpress and Night are unlocked", systemImage: "checkmark")
                    } else {
                        Button("Unlock Letterpress and Night") { showUnlock = true }
                        if unlock.isTestBuild {
                            Text("All styles are unlocked in this test build.").foregroundStyle(Color.lnSecondary)
                        }
                    }
                    Button("Restore purchases") { Task { await unlock.restore() } }
                } header: {
                    Text("Press styles")
                } footer: {
                    if let m = unlock.message { Text(m) }
                }

                Section {
                    if overrides.counts.isEmpty {
                        Text("No corrections yet.").foregroundStyle(Color.lnSecondary)
                    } else {
                        Button("Clear my syllable corrections") { overrides.resetAll() }
                    }
                } header: {
                    Text("Syllable counts")
                } footer: {
                    Text("Counts are estimates. You've corrected \(overrides.counts.count) \(overrides.counts.count == 1 ? "word" : "words").")
                }

                Section {
                    Text("Lineation has no accounts, no analytics and no network connection. Nothing leaves this iPhone unless you share or export it.")
                        .font(.footnote)
                        .foregroundStyle(Color.lnSecondary)
                } header: {
                    Text("Privacy")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.lnGround)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(item: $shareItem) { ShareSheet(items: [$0.url]) }
            .sheet(isPresented: $showUnlock) { UnlockView().presentationDetents([.medium]) }
        }
    }

    private func export() {
        let entries = poems.map { NotebookExport.Entry(title: $0.title, body: $0.body, firstWritten: $0.firstWritten) }
        let text = NotebookExport.text(entries)
        if let url = try? NotebookExport.temporaryFile(named: "Lineation notebook.txt", data: Data(text.utf8)) {
            shareItem = ShareItem(url: url)
        }
    }
}
