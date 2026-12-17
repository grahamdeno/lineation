import AVFoundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var unlock: UnlockStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query(filter: #Predicate<Poem> { $0.deletedAt == nil }, sort: \Poem.firstWritten) private var poems: [Poem]
    @AppStorage("morningLinesOn") private var morningLinesOn = true
    @AppStorage("stanzaOrnament") private var ornament = StanzaOrnament.space.rawValue
    @AppStorage("writerName") private var writerName = ""
    @AppStorage("readingVoice") private var readingVoice = ""
    @State private var voices: [AVSpeechSynthesisVoice] = []
    @State private var onlyBasic = false
    @ObservedObject private var overrides = SyllableOverrides.shared
    @State private var shareItem: ShareItem?
    @State private var showUnlock = false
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
                // Five groups, named for what they hold (artboard 22, approved 2026-12-17).
                Section {
                    NavigationLink { exportPage } label: { LabeledContent("Export", value: "Free") }
                        .accessibilityIdentifier("exportPage")
                    NavigationLink("Bring poems in") { bringInPage }
                        .accessibilityIdentifier("bringIn")
                } header: {
                    Text("Your poems").foregroundStyle(Color.lnSecondary)
                } footer: {
                    Text(importMessage ?? "Stored on this iPhone and in its backup.").foregroundStyle(Color.lnSecondary)
                }

                Section {
                    Toggle("Today\u{2019}s line", isOn: $morningLinesOn)
                    Picker("Between stanzas", selection: $ornament) {
                        ForEach(StanzaOrnament.allCases) { o in Text(o.title).tag(o.rawValue) }
                    }
                    // Listen reads with this voice. Every voice runs on this iPhone.
                    // Its own page, so each voice can be heard before it's chosen.
                    NavigationLink {
                        VoicePickerView()
                    } label: {
                        LabeledContent("Reading voice",
                                       value: readingVoice.isEmpty ? "Best available"
                                           : (AVSpeechSynthesisVoice(identifier: readingVoice)?.name ?? "Best available"))
                    }
                    .accessibilityIdentifier("readingVoice")
                    NavigationLink { correctionsPage } label: {
                        LabeledContent("Syllable corrections", value: overrides.counts.isEmpty ? "None" : "\(overrides.counts.count)")
                    }
                    .accessibilityIdentifier("syllableCorrections")
                } header: {
                    Text("Writing and reading").foregroundStyle(Color.lnSecondary)
                } footer: {
                    Text("The stanza mark shows when reading and on pressed pages. Every voice reads on this iPhone. Syllable counts are estimates; corrections are yours.").foregroundStyle(Color.lnSecondary)
                }

                Section {
                    LabeledContent("Name on the page") {
                        TextField("Name on the page", text: $writerName, prompt: Text("Your name").foregroundStyle(Color.lnSecondary))
                            .textContentType(.name)
                            .multilineTextAlignment(.trailing)
                    }
                    NavigationLink { papersPage } label: {
                        LabeledContent("Papers and typefaces", value: unlock.isUnlocked ? "Unlocked" : (unlock.product?.displayPrice ?? "One-time purchase"))
                    }
                    .accessibilityIdentifier("papersPage")
                } header: {
                    Text("The Press").foregroundStyle(Color.lnSecondary)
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
                    Text(lock.message ?? "No accounts, no analytics. Poems leave only when you share them.")
                        .foregroundStyle(Color.lnSecondary)
                }

                Section {
                    NavigationLink("How Lineation works") { HowItWorksView() }
                        .accessibilityIdentifier("howItWorks")
                    Link("Help and support", destination: Links.support)
                    NavigationLink("Acknowledgements") { acknowledgements }
                        .accessibilityIdentifier("acknowledgements")
                } header: {
                    Text("About").foregroundStyle(Color.lnSecondary)
                } footer: {
                    Text(versionText).foregroundStyle(Color.lnSecondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 8)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.lnGround)
            .onAppear(perform: loadVoices)
            // A voice downloaded while Lineation is open shows up at once.
            .onReceive(NotificationCenter.default.publisher(for: AVSpeechSynthesizer.availableVoicesDidChangeNotification)) { _ in loadVoices() }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            // Share files are removed once the share sheet closes (not when one destination finishes).
            .sheet(item: $shareItem, onDismiss: { NotebookExport.clearShared() }) { item in
                ShareSheet(items: [item.url]) { done in if done { lastExportedAt = Date.now.timeIntervalSince1970 } }
            }
            .sheet(item: $shareFiles, onDismiss: { NotebookExport.clearShared() }) { files in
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
            .sheet(isPresented: $showUnlock) { UnlockView().presentationDetents([.large]) }
        }
    }

    private func loadVoices() {
        voices = PoemVoice.englishVoices()
        onlyBasic = !voices.contains { $0.quality != .default }
        // The new voice already shows here; no need to announce it later in Reading.
        if PoemVoice.waitingForBetterVoice && !onlyBasic { PoemVoice.waitingForBetterVoice = false }
        // A chosen voice that was since deleted falls back to the best available.
        if !readingVoice.isEmpty && !voices.contains(where: { $0.identifier == readingVoice }) { readingVoice = "" }
    }

    private var exportPage: some View {
        Form {
            Section {
                if poems.isEmpty {
                    Text("Nothing to export yet.").foregroundStyle(Color.lnSecondary)
                } else {
                    Button("All poems in one file") { export() }
                        .accessibilityIdentifier("exportAll")
                    Button("Each poem as its own file, with versions") { exportEach() }
                        .accessibilityIdentifier("exportEach")
                    LabeledContent("Last exported", value: lastExportedAt > 0
                        ? Date(timeIntervalSince1970: lastExportedAt).formatted(date: .abbreviated, time: .omitted)
                        : "Never")
                }
            } footer: {
                Text("Plain text you can open anywhere. Export is always free.").foregroundStyle(Color.lnSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.lnGround)
        .navigationTitle("Export")
    }

    private var bringInPage: some View {
        Form {
            Section {
                Button("Add poems from text files") { importing = true }
                    .accessibilityIdentifier("importFiles")
                PasteButton(payloadType: String.self) { strings in
                    guard let text = strings.first else { return }
                    // The same 1 MB limit as files.
                    guard text.utf8.count <= 1_000_000 else {
                        Task { @MainActor in importMessage = "That text is too long to add as one poem." }
                        return
                    }
                    let p = PoemImport.poem(pasted: text)
                    Task { @MainActor in
                        importDate = .now
                        pendingImport = p.body.isEmpty ? [] : [p]
                        if pendingImport.isEmpty { importMessage = "There was no text to add." }
                    }
                }
                .accessibilityLabel("Paste a poem")
            } footer: {
                Text(importMessage ?? "Each file becomes a poem. A short first line can become its title.").foregroundStyle(Color.lnSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.lnGround)
        .navigationTitle("Bring poems in")
    }

    private var papersPage: some View {
        Form {
            Section {
                if unlock.purchased {
                    Label("Every paper and typeface is unlocked", systemImage: "checkmark")
                } else {
                    Button("More papers and typefaces") { showUnlock = true }
                    if unlock.isTestBuild {
                        Text("All papers are unlocked in this development build.").foregroundStyle(Color.lnSecondary)
                    }
                }
                Button("Restore purchases") { Task { await unlock.restore() } }
            } footer: {
                Text(unlock.message ?? "Plum and Plain, writing, versions and export are always free.").foregroundStyle(Color.lnSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.lnGround)
        .navigationTitle("Papers and typefaces")
    }

    /// Credits first, then each licence on its own page (artboard 23). The licences require their notices
    /// to stay in the app.
    private var acknowledgements: some View {
        Form {
            Section {
                Text("Lineation is set and counted with the work of others. With thanks.")
                    .font(.poem(.body))
                    .foregroundStyle(Color.lnText)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
            }
            Section {
                credit("Newsreader", by: "The Newsreader Project Authors", licence: "OFL 1.1", file: "Newsreader-OFL")
                credit("Libre Caslon Text", by: "The Libre Caslon Text Project Authors", licence: "OFL 1.1", file: "LibreCaslon-OFL")
                credit("Courier Prime", by: "The Courier Prime Project Authors", licence: "OFL 1.1", file: "CourierPrime-OFL")
            } header: {
                Text("Typefaces").foregroundStyle(Color.lnSecondary)
            }
            Section {
                credit("CMU Pronouncing Dictionary", by: "Carnegie Mellon University", licence: "BSD", file: "CMUdict-LICENSE")
            } header: {
                Text("Dictionary").foregroundStyle(Color.lnSecondary)
            } footer: {
                Text("Syllables, stress and rhymes. Stored on this iPhone.").foregroundStyle(Color.lnSecondary)
            }
            Section {
                Text("Every line comes with the app and is in the public domain in the United States and wherever copyright lasts 70 years after death, original and translation.")
                    .foregroundStyle(Color.lnText)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
            } header: {
                Text("Today\u{2019}s line").foregroundStyle(Color.lnSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.lnGround)
        .navigationTitle("Acknowledgements")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func credit(_ name: String, by makers: String, licence: String, file: String) -> some View {
        NavigationLink {
            LicensePage(item: LicenseText(title: name, file: file))
        } label: {
            // At the largest text sizes the licence name moves under the makers instead of squeezing the row.
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).foregroundStyle(Color.lnText)
                    Text(makers).font(.footnote).foregroundStyle(Color.lnSecondary)
                    Text(licence).font(.footnote).foregroundStyle(Color.lnSecondary)
                }
            } else {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name).foregroundStyle(Color.lnText)
                        Text(makers).font(.footnote).foregroundStyle(Color.lnSecondary)
                    }
                    Spacer(minLength: 8)
                    Text(licence).font(.footnote).foregroundStyle(Color.lnSecondary)
                }
            }
        }
        .accessibilityLabel("\(name), by \(makers), \(licence)")
        .accessibilityHint("Opens the licence")
    }

    /// The writer's own syllable counts, each removable, with Clear all at the end.
    private var correctionsPage: some View {
        Form {
            if overrides.counts.isEmpty {
                Section {
                    Text("No corrections yet.").foregroundStyle(Color.lnSecondary)
                } footer: {
                    Text("Syllable counts are estimates. To correct one, choose a word, then Craft \u{203A} Correct a syllable count.")
                        .foregroundStyle(Color.lnSecondary)
                }
            } else {
                Section {
                    ForEach(overrides.counts.keys.sorted(), id: \.self) { word in
                        LabeledContent(word, value: overrides.counts[word] == 1 ? "1 syllable" : "\(overrides.counts[word] ?? 0) syllables")
                    }
                    .onDelete { offsets in
                        let words = overrides.counts.keys.sorted()
                        for i in offsets { overrides.reset(words[i]) }
                    }
                } footer: {
                    Text("Swipe a word to remove its correction. Your poems don\u{2019}t change.").foregroundStyle(Color.lnSecondary)
                }
                Section {
                    Button("Clear all corrections", role: .destructive) { confirmClear = true }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.lnGround)
        .navigationTitle("Syllable corrections")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Clear your syllable corrections?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Clear corrections", role: .destructive) { overrides.resetAll() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Counts go back to the dictionary\u{2019}s estimates. Your poems don\u{2019}t change.")
        }
    }

    /// Confirms what will be added, with the date the poems were first written (editable, since a file
    /// doesn't know when a poem was really written).
    private var importSheet: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(Array(pendingImport.enumerated()), id: \.offset) { _, p in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p.title.isEmpty ? "Untitled" : p.title).font(.poem(.body, weight: 500))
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
        let (found, skipped) = PoemImport.read(urls)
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
                                               versions: p.versions.map { ($0.savedAt, $0.title, $0.body) },
                                               margin: p.ghostLines)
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
        let entries = poems.map { NotebookExport.Entry(title: $0.title, body: $0.body, firstWritten: $0.firstWritten,
                                                          notebook: $0.notebook?.name, margin: $0.ghostLines) }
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

/// A licence as its own page, pushed from Acknowledgements.
struct LicensePage: View {
    let item: LicenseText
    var body: some View {
        ScrollView {
            Text(item.text).font(.footnote.monospaced()).foregroundStyle(Color.lnText)
                .textSelection(.enabled)
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.lnGround)
        .navigationTitle(item.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ShareFiles: Identifiable {
    let id = UUID()
    let urls: [URL]
}
