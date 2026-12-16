import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var unlock: UnlockStore
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<Poem> { $0.deletedAt == nil }, sort: \Poem.firstWritten) private var poems: [Poem]
    @AppStorage("morningLinesOn") private var morningLinesOn = true
    @AppStorage("stanzaOrnament") private var ornament = StanzaOrnament.space.rawValue
    @AppStorage("writerName") private var writerName = ""
    @ObservedObject private var overrides = SyllableOverrides.shared
    @State private var shareItem: ShareItem?
    @State private var showUnlock = false
    @State private var license: LicenseText?
    @State private var exportFailed = false
    @State private var confirmClear = false
    @ObservedObject private var lock = AppLock.shared
    @Environment(\.modelContext) private var context
    @AppStorage("lastExportedAt") private var lastExportedAt = 0.0
    @State private var shareFiles: ShareFiles?
    @State private var importing = false
    @State private var pendingImport: [(title: String, body: String)] = []
    @State private var importDate = Date.now
    @State private var importMessage: String?
    @State private var skippedNote: String?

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
                    if poems.isEmpty {
                        Text("Nothing to export yet.").foregroundStyle(Color.lnSecondary)
                    } else {
                        Button("Export all poems as text") { export() }
                        Button("Export each poem with its versions") { exportEach() }
                            .accessibilityIdentifier("exportEach")
                        LabeledContent("Last exported", value: lastExportedAt > 0
                            ? Date(timeIntervalSince1970: lastExportedAt).formatted(date: .abbreviated, time: .omitted)
                            : "Never")
                    }
                    Button("Add poems from text files") { importing = true }
                        .accessibilityIdentifier("importFiles")
                    PasteButton(payloadType: String.self) { strings in
                        guard let text = strings.first else { return }
                        let p = PoemImport.poem(pasted: text)
                        Task { @MainActor in
                            importDate = .now
                            pendingImport = p.body.isEmpty ? [] : [p]
                            if pendingImport.isEmpty { importMessage = "There was no text to add." }
                        }
                    }
                    .accessibilityLabel("Paste a poem")
                } header: {
                    Text("Your poems").foregroundStyle(Color.lnSecondary)
                } footer: {
                    Text(importMessage ?? "Stored on this iPhone and in its backup. Export is always free.").foregroundStyle(Color.lnSecondary)
                }

                Section {
                    Toggle("Today\u{2019}s line", isOn: $morningLinesOn)
                    Picker("Between stanzas", selection: $ornament) {
                        ForEach(StanzaOrnament.allCases) { o in Text(o.title).tag(o.rawValue) }
                    }
                    TextField("Name on the page", text: $writerName, prompt: Text("Name on the page").foregroundStyle(Color.lnSecondary))
                        .textContentType(.name)
                } header: {
                    Text("The page").foregroundStyle(Color.lnSecondary)
                } footer: {
                    Text("The stanza mark shows when reading and on pressed pages.").foregroundStyle(Color.lnSecondary)
                }

                Section {
                    Toggle("Lock with \(lock.methodName)", isOn: Binding(
                        get: { lock.enabled },
                        set: { on in Task { await lock.setEnabled(on) } }))
                        .accessibilityIdentifier("lockToggle")
                    if lock.enabled {
                        Picker("Lock after", selection: $lock.lockAfter) {
                            Text("Immediately").tag(0.0)
                            Text("1 minute away").tag(60.0)
                            Text("5 minutes away").tag(300.0)
                        }
                    }
                    Link("Privacy policy", destination: Links.privacyPolicy)
                } header: {
                    Text("Privacy").foregroundStyle(Color.lnSecondary)
                } footer: {
                    Text(lock.message ?? "No accounts, no analytics, no network. Poems leave only when you share them.")
                        .foregroundStyle(Color.lnSecondary)
                }

                Section {
                    if unlock.purchased {
                        Label("Every paper and typeface is unlocked", systemImage: "checkmark")
                    } else {
                        Button("Unlock all papers") { showUnlock = true }
                        if unlock.isTestBuild {
                            Text("All papers are unlocked in this development build.").foregroundStyle(Color.lnSecondary)
                        }
                    }
                    Button("Restore purchases") { Task { await unlock.restore() } }
                } header: {
                    Text("Papers and typefaces").foregroundStyle(Color.lnSecondary)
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
                    Text("Counts are estimates. You\u{2019}ve corrected \(overrides.counts.count) \(overrides.counts.count == 1 ? "word" : "words").").foregroundStyle(Color.lnSecondary)
                }

                Section {
                    NavigationLink("How Lineation works") { HowItWorksView() }
                        .accessibilityIdentifier("howItWorks")
                    Link("Help and support", destination: Links.support)
                    NavigationLink("Acknowledgements") { acknowledgements }
                } header: {
                    Text("About").foregroundStyle(Color.lnSecondary)
                } footer: {
                    Text(versionText).foregroundStyle(Color.lnSecondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.lnGround)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(item: $shareItem) { item in
                ShareSheet(items: [item.url]) { done in if done { lastExportedAt = Date.now.timeIntervalSince1970 } }
            }
            .sheet(item: $shareFiles) { files in
                ShareSheet(items: files.urls) { done in if done { lastExportedAt = Date.now.timeIntervalSince1970 } }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText], allowsMultipleSelection: true) { result in
                readFiles(result)
            }
            .sheet(isPresented: Binding(get: { !pendingImport.isEmpty }, set: { if !$0 { pendingImport = [] } })) {
                importSheet.presentationDetents([.medium, .large])
            }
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

    private var acknowledgements: some View {
        Form {
            Section {
                Button("Newsreader typeface (SIL Open Font License)") { license = LicenseText(title: "Newsreader", file: "Newsreader-OFL") }
                Button("Libre Caslon Text typeface (SIL Open Font License)") { license = LicenseText(title: "Libre Caslon Text", file: "LibreCaslon-OFL") }
                Button("Courier Prime typeface (SIL Open Font License)") { license = LicenseText(title: "Courier Prime", file: "CourierPrime-OFL") }
                Button("CMU Pronouncing Dictionary") { license = LicenseText(title: "CMU Pronouncing Dictionary", file: "CMUdict-LICENSE") }
            } footer: {
                Text("Syllables, stress and rhymes come from the Carnegie Mellon University Pronouncing Dictionary, stored on this iPhone. Every line in Today\u{2019}s line comes with the app and is public domain in the United States and wherever copyright runs 70 years after death: published before 1931, by writers (and any translator) who died more than 70 years ago.").foregroundStyle(Color.lnSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.lnGround)
        .navigationTitle("Acknowledgements")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Confirms what will be added, with the date the poems were first written (editable, since a file
    /// doesn't know when a poem was really written).
    private var importSheet: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(Array(pendingImport.enumerated()), id: \.offset) { _, p in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p.title.isEmpty ? "Untitled" : p.title).font(.poem(.body, weight: 600))
                            Text(p.body.components(separatedBy: "\n").first ?? "")
                                .font(.poem(.callout, italic: true)).foregroundStyle(Color.lnSecondary).lineLimit(1)
                        }
                    }
                } header: {
                    Text(pendingImport.count == 1 ? "1 poem" : "\(pendingImport.count) poems")
                }
                Section {
                    DatePicker("First written", selection: $importDate, in: ...Date.now, displayedComponents: .date)
                } footer: {
                    Text("Used for every poem here. You can change a poem\u{2019}s text and title afterwards like any other.")
                }
            }
            .navigationTitle("Add poems")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { pendingImport = [] } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { addImported() }.accessibilityIdentifier("confirmImport")
                }
            }
        }
    }

    private func readFiles(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result else { importMessage = "Those files couldn\u{2019}t be read."; return }
        var found: [(title: String, body: String)] = []
        var skipped = 0
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            guard size <= 1_000_000, let data = try? Data(contentsOf: url), data.count <= 1_000_000,
                  let text = PoemImport.decode(data) else { skipped += 1; continue }
            let p = PoemImport.poem(fileName: url.lastPathComponent, text: text)
            if p.body.isEmpty { skipped += 1 } else { found.append(p) }
        }
        if found.isEmpty {
            importMessage = "No text could be read from those files. Each file should be plain text, under 1 MB."
        } else {
            importMessage = nil
            skippedNote = skipped == 0 ? nil
                : "\(skipped) \(skipped == 1 ? "file" : "files") couldn\u{2019}t be read (plain text under 1 MB only)."
        }
        importDate = .now
        pendingImport = found
    }

    private func addImported() {
        for p in pendingImport {
            let poem = Poem(title: p.title, body: p.body, firstWritten: importDate)
            context.insert(poem)
        }
        importMessage = (pendingImport.count == 1 ? "Added 1 poem." : "Added \(pendingImport.count) poems.")
            + (skippedNote.map { " " + $0 } ?? "")
        skippedNote = nil
        pendingImport = []
    }

    private func exportEach() {
        var taken = Set<String>()
        var urls: [URL] = []
        for p in poems {
            let text = NotebookExport.poemFile(title: p.title, body: p.body, firstWritten: p.firstWritten,
                                               versions: p.versions.map { ($0.savedAt, $0.title, $0.body) })
            let name = NotebookExport.fileName(for: p.title, taken: &taken)
            guard let url = try? NotebookExport.temporaryFile(named: name, data: Data(text.utf8)) else {
                exportFailed = true
                return
            }
            urls.append(url)
        }
        shareFiles = ShareFiles(urls: urls)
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

struct ShareFiles: Identifiable {
    let id = UUID()
    let urls: [URL]
}
