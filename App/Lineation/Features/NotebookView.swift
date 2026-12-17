import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct NotebookView: View {
    enum StartAction: Equatable { case newPoem, example }
    @MainActor static var resumeChecked = false

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", pressed = "Pressed", kept = "Margin lines"
        var id: String { rawValue }
    }

    @Binding var startAction: StartAction?
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Poem> { $0.deletedAt == nil }, sort: \Poem.updatedAt, order: .reverse) private var poems: [Poem]
    @Query(filter: #Predicate<Notebook> { $0.deletedAt == nil }, sort: \Notebook.createdAt) private var notebooks: [Notebook]
    /// The notebook being shown; empty means All poems.
    @AppStorage("currentNotebook") private var currentID = ""
    @State private var filter: Filter = .all
    @State private var search = ""
    @State private var path: [Poem] = []
    @State private var showSettings = false
    @State private var toast: Toast?
    @State private var showAnthology = false
    @State private var showWastebasket = false
    @State private var importingFiles = false
    @State private var pendingImport: [(title: String, body: String)] = []
    @State private var importDate = Date.now
    @State private var importSkipped = 0
    @FocusState private var searchFocused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("morningLinesOn") private var morningLinesOn = true
    /// How much of each poem a card shows: 0 the title only, 1 the first line, 2 the first two lines.
    @AppStorage("cardDensity") private var cardDensity = 1
    /// Bumped when a poem is set to rest or comes back, so the list redraws.
    @State private var restTick = 0
    @AppStorage("morningDay") private var morningDay = ""
    @AppStorage("morningOffset") private var morningOffset = 0
    @AppStorage("keptRestedWeek") private var keptRestedWeek = ""
    @AppStorage("anthologyDismissedYear") private var anthologyDismissedYear = 0
    @State private var reading: Poem?
    @State private var editingNotebook: Notebook?
    @State private var pressing: Poem?
    @State private var galleryPage: PressedPages.Page?
    @State private var showShelf = false
    /// Set when New notebook is chosen from the shelf or the Move dialog; the sheet opens once those have closed.
    @State private var newNotebookAfterShelf = false
    @Namespace private var zoom
    /// A notebook just made from New notebook, so Cancel in its sheet can take it away again.
    @State private var newNotebookID: UUID?
    /// Where the writer was (or where the moved poem was) before New notebook, so Cancel goes back there.
    @State private var previousNotebookID: String?
    @State private var movedPoem: (poem: Poem, from: Notebook?)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("hasSeenWelcome") private var hasSeenWelcome = true
    @ObservedObject private var capture = QuickCapture.shared

    private var current: Notebook? { notebooks.first { $0.id.uuidString == currentID } }

    private var inScope: [Poem] {
        guard let current else { return poems }
        return poems.filter { $0.notebook?.id == current.id }
    }

    private var shown: [Poem] {
        _ = restTick
        let base: [Poem]
        switch filter {
        case .all:
            let resting = search.isEmpty ? Resting.restingIDs() : []
            base = resting.isEmpty ? inScope : inScope.filter { !resting.contains($0.id) }
        case .pressed: base = inScope.filter { $0.pressedAt != nil }
        case .kept: base = []
        }
        let q = search.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.title.localizedCaseInsensitiveContains(q) || $0.body.localizedCaseInsensitiveContains(q)
                || $0.ghostLines.contains { $0.localizedCaseInsensitiveContains(q) }
        }
    }

    /// Poems grouped by when they were first written, so editing a poem never moves it: this week first, then
    /// by month, newest first.
    private var months: [(String, [Poem])] {
        let cal = Calendar.current
        let weekAgo = cal.date(byAdding: .day, value: -7, to: .now) ?? .now
        let recent = shown.filter { $0.firstWritten >= weekAgo }
        let older = shown.filter { $0.firstWritten < weekAgo }
        let groups = Dictionary(grouping: older) { cal.dateInterval(of: .month, for: $0.firstWritten)?.start ?? $0.firstWritten }
        // Within a group, newest first by when it was written, so editing never reorders a poem.
        let newest: (Poem, Poem) -> Bool = { $0.firstWritten > $1.firstWritten }
        var out: [(String, [Poem])] = recent.isEmpty ? [] : [("This week", recent.sorted(by: newest))]
        out += groups.keys.sorted(by: >).map { key in
            ("First written " + key.formatted(.dateTime.month(.wide).year()), (groups[key] ?? []).sorted(by: newest))
        }
        return out
    }

    var body: some View {
        NavigationStack(path: $path) {
            events(presentations(dialogs(page)))
        }
    }

    // The body is split up so the compiler can check each part in reasonable time.
    private var page: some View {
            Group {
                if poems.isEmpty {
                    emptyPage
                } else {
                    list
                }
            }
            .background(Color.lnGround.ignoresSafeArea())
            .navigationTitle(current?.name ?? "All poems")
            // An open notebook draws its own title, with Edit beside the name.
            .navigationBarTitleDisplayMode(current == nil || poems.isEmpty ? .large : .inline)
            .navigationDestination(for: Poem.self) { poem in
                // The poem opens out of its card; the system makes this a fade under Reduce Motion.
                EditorView(poem: poem).navigationTransition(.zoom(sourceID: poem.id, in: zoom))
            }
            // No title menu: the View chip holds these choices, and an empty notebook showed a lone chevron.
            .toolbar {
                if current != nil && !poems.isEmpty {
                    ToolbarItem(placement: .principal) { Text("").accessibilityHidden(true) }
                }
                ToolbarItem(placement: .topBarLeading) { notebooksMenu }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings") { showSettings = true }
                }
            }
            // New poem lives in the bottom bar beside a search field you can see, so nothing floats over the list.
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    if let t = toast {
                        ToastView(toast: t) { withAnimation(Motion.quick) { toast = nil } }
                            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                            .id(t.id)
                    }
                    if !poems.isEmpty { bottomBar }
                }
            }
    }

    private func dialogs(_ content: some View) -> some View {
        content
    }

    private func presentations(_ content: some View) -> some View {
        content
            .animation(Motion.quick, value: toast?.id)
            .animation(reduceMotion ? nil : Motion.standard, value: filter)
            .sheet(isPresented: $showShelf, onDismiss: {
                if newNotebookAfterShelf { newNotebookAfterShelf = false; createNotebook(moving: nil) }
            }) {
                NotebookShelf(notebooks: notebooks, poems: poems, currentID: currentID, showYear: hasPoemThisYear) { id in
                    currentID = id
                    showShelf = false
                } onNew: {
                    newNotebookAfterShelf = true
                    showShelf = false
                } onYear: {
                    showShelf = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showAnthology = true }
                } onNewPoemIn: { id in
                    currentID = id
                    showShelf = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { newPoem() }
                } onAddFiles: {
                    showShelf = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { importingFiles = true }
                } onWastebasket: {
                    showShelf = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showWastebasket = true }
                }
            }
            .fullScreenCover(item: $galleryPage) { page in
                PageZoomView(image: UIImage(contentsOfFile: page.url.path) ?? UIImage(),
                             title: poems.first { $0.id == page.poemID }?.displayTitle ?? "pressed page",
                             shareable: true)
            }
            .sheet(item: $pressing) { poem in
                PressView(request: PressRequest(whole: CardContent(title: poem.title, lines: PoemText.pressLines(poem.body),
                                                                   firstWritten: poem.firstWritten),
                                                selection: nil), poem: poem)
            }
            .sheet(isPresented: $showAnthology) { AnthologyView() }
            .fileImporter(isPresented: $importingFiles, allowedContentTypes: [.plainText], allowsMultipleSelection: true) { result in
                guard case .success(let urls) = result else { return }
                let (found, skipped) = PoemImport.read(urls)
                if found.isEmpty {
                    toast = Toast(message: "No text could be read from those files.", actionTitle: "OK") {}
                } else {
                    importDate = .now
                    importSkipped = skipped
                    // Let the file picker finish closing before the review sheet opens.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { pendingImport = found }
                }
            }
            .sheet(isPresented: Binding(get: { !pendingImport.isEmpty }, set: { if !$0 { pendingImport = [] } })) {
                importReview.presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showWastebasket) {
                NavigationStack {
                    WastebasketView { poem in
                        showWastebasket = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { path.append(poem) }
                    }
                        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { showWastebasket = false } } }
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .fullScreenCover(item: $reading) { ReadingView(poem: $0) }
            .sheet(item: $editingNotebook, onDismiss: finishNotebookSheet) { nb in
                NotebookEditView(notebook: nb, otherNames: notebooks.filter { $0.id != nb.id }.map(\.name),
                                 isNew: nb.name.isEmpty,
                                 onCancelNew: { cancelNewNotebook(nb) },
                                 onDelete: {
                                     // Let the sheet close before the notebook goes.
                                     DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { deleteNotebook(nb) }
                                 })
            }
    }

    private func events(_ content: some View) -> some View {
        content
            .onChange(of: hasSeenWelcome) {
                if !hasSeenWelcome { showSettings = false }
            }
            .onChange(of: capture.pending) { handleCapture() }
            .onAppear {
                handleCapture()
                // Opened again soon after leaving mid-poem: straight back to that poem. Checked once per launch,
                // and the record is always taken, so it can never reopen a poem the writer has just left.
                if !Self.resumeChecked {
                    Self.resumeChecked = true
                    let id = ResumePoem.take()
                    if capture.pending == nil, path.isEmpty, let id, let poem = poems.first(where: { $0.id == id }) {
                        path = [poem]
                    }
                }
                Wastebasket.purge(in: context)
                removeUnnamedNotebooks()
            }
            .onChange(of: path) {
                if path.isEmpty { removeEmptyPoems() }
            }
            .onChange(of: startAction) {
                guard let action = startAction else { return }
                startAction = nil
                switch action {
                case .newPoem: newPoem()
                case .example: openExample()
                }
            }
    }

    private var list: some View {
        List {
            if let current { coverHeader(current) }
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Filter.allCases) { f in
                            Button(f.rawValue) { filter = f }
                                .buttonStyle(ChipStyle(selected: filter == f))
                                .accessibilityAddTraits(filter == f ? .isSelected : [])
                        }
                        // How much of each poem the cards show, where it can always be seen (not only from the
                        // title, which hides its menu while the title is large).
                        Menu {
                            densityMenu
                        } label: {
                            Text("View").font(.subheadline.weight(.medium)).foregroundStyle(Color.lnText)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 44)
                                .overlay(RoundedRectangle(cornerRadius: Radius.control).strokeBorder(Color.lnBorder))
                        }
                        .menuOrder(.fixed)
                        .accessibilityLabel("View: how much of each poem the cards show")
                        .accessibilityIdentifier("cardsView")
                    }
                }
                .listRowInsets(EdgeInsets(top: 4, leading: Spacing.page, bottom: 4, trailing: Spacing.page))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }

            topCards
            if filter == .pressed && search.isEmpty { pressedGallery }
            if filter == .kept {
                keptSection
            } else if shown.isEmpty {
                emptyState
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }

            ForEach(months, id: \.0) { month, items in
                Section {
                    ForEach(items) { poem in
                        Button { path.append(poem) } label: {
                            PoemCard(poem: poem, showNotebook: current == nil, density: cardDensity)
                                .matchedTransitionSource(id: poem.id, in: zoom)
                        }
                            .buttonStyle(.plain)
                            .accessibilityHint("Opens the poem")
                            .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .swipeActions(edge: .leading) {
                                if PoemText.lineCount(poem.body) > 0 {
                                    Button("Read") { reading = poem }.tint(Color.lnAccent)
                                }
                            }
                            .swipeActions {
                                Button("Delete", role: .destructive) { delete(poem) }.tint(.red)
                            }
                            .contextMenu {
                                Button("Read") { reading = poem }
                                    .disabled(PoemText.lineCount(poem.body) == 0)
                                moveMenu(poem)
                                Button("Copy text") { copyText(poem) }
                                    .disabled(PoemText.isBlank(poem.body) && PoemText.isBlank(poem.title))
                                Button("Press") { pressing = poem }
                                    .disabled(PoemText.lineCount(poem.body) == 0)
                                Button("Duplicate") { duplicate(poem) }
                                if Resting.isResting(poem.id) {
                                    Button("Bring it back") { Resting.wake(poem.id); restTick += 1 }
                                } else {
                                    Button("Let it rest") { rest(poem) }
                                }
                                Button("Delete", role: .destructive) { delete(poem) }
                            } preview: {
                                PoemPreview(poem: poem)
                            }
                    }
                } header: {
                    // A solid band, so a pinned month never sits on top of a card's text.
                    Text(month)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.lnSecondary)
                        .textCase(nil)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 6)
                        .background(Color.lnGround)
                        .listRowInsets(EdgeInsets())
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }

    /// Search you can see, and the one New poem button.
    private var bottomBar: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 8) { searchField; NewPoemButton(action: newPoem) }
            } else {
                HStack(spacing: 10) { searchField; NewPoemButton(action: newPoem).fixedSize() }
            }
        }
        .padding(.horizontal, Spacing.page)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background(Color.lnGround.opacity(0.97))
        .overlay(alignment: .top) { Rectangle().fill(Color.lnRule).frame(height: 1) }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Color.lnSecondary).accessibilityHidden(true)
            // The prompt says what it finds, on one line: in full where it fits, else just "Search".
            ZStack(alignment: .leading) {
                if search.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        Text("Search poems and margins").lineLimit(1)
                        Text("Search").lineLimit(1)
                    }
                    .font(.subheadline)
                    .foregroundStyle(Color.lnSecondary)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
                TextField("Search", text: $search, prompt: Text(""))
                .focused($searchFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .accessibilityIdentifier("searchPoems")
                .accessibilityHint("Searches your poems and margin lines")
            }
            if !search.isEmpty {
                Button { search = ""; searchFocused = false } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Color.lnSecondary)
                }
                .buttonStyle(TextActionStyle())
                .accessibilityLabel("Clear the search")
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, search.isEmpty ? 14 : 0)
        // One line, the same height and shape as New poem beside it.
        .padding(.vertical, 6)
        .frame(minHeight: 46)
        .background(Capsule().fill(Color.lnSurface))
        .overlay(Capsule().strokeBorder(Color.lnRule))
        // A tap anywhere on the field starts the search.
        .contentShape(Rectangle())
        .onTapGesture { searchFocused = true }
    }

    /// Move to, as a submenu: one hold and a pick, no dialog.
    private func moveMenu(_ poem: Poem) -> some View {
        Menu("Move to") {
            ForEach(notebooks) { nb in
                Button {
                    poem.notebook = nb
                } label: {
                    if poem.notebook?.id == nb.id { Label(nb.name, systemImage: "checkmark") } else { Text(nb.name) }
                }
            }
            Button("No notebook") { poem.notebook = nil }
            Button("New notebook\u{2026}") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { createNotebook(moving: poem) }
            }
        }
    }

    /// The poem as plain text on this iPhone's clipboard, kept off other devices.
    private func copyText(_ poem: Poem) {
        let text = PoemText.isBlank(poem.title) ? poem.body : poem.title + "\n\n" + poem.body
        UIPasteboard.general.setItems([["public.utf8-plain-text": text]], options: [.localOnly: true])
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        toast = Toast(message: "Copied \u{201C}\(poem.displayTitle)\u{201D}", actionTitle: "OK") {}
    }

    /// The pages this writer has pressed, newest first: a small gallery above the Pressed list.
    @ViewBuilder private var pressedGallery: some View {
        let ids = Set(inScope.map(\.id))
        let pages = PressedPages.all().filter { ids.contains($0.poemID) }
        if !pages.isEmpty {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(pages) { page in
                            Button { galleryPage = page } label: {
                                if let img = UIImage(contentsOfFile: page.url.path) {
                                    Image(uiImage: img)
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(height: 150)
                                        .clipShape(RoundedRectangle(cornerRadius: Radius.page))
                                        .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Pressed page of \(poems.first { $0.id == page.poemID }?.displayTitle ?? "a poem"), \(page.date.formatted(date: .abbreviated, time: .omitted))")
                            .accessibilityHint("Shows it full size")
                        }
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 4)
                    .frame(height: 166)
                }
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 8, trailing: 16))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .accessibilityIdentifier("pressedGallery")
            }
        }
    }

    // MARK: Morning line, kept lines and the year in poems

    /// The cards at the top of All poems. Split out so the list type-checks in reasonable time.
    @ViewBuilder private var topCards: some View {
        // One card at most, so the writer's own poems come first: the year's book in December until it's
        // put aside, then a line coming back from a margin that week, then the day's line.
        if filter == .all && search.isEmpty && current == nil {
            if showAnthologyCard { anthologyCard }
            else if let poem = backFromRest { restedCard(poem) }
            else if let item = resurfaced { resurfacedCard(item) }
            else if morningLinesOn { morningCard }
        }
    }

    private var todaysLine: MorningLines.Line {
        let today = MorningLines.dayKey(.now)
        return MorningLines.line(on: .now, offset: morningDay == today ? morningOffset : 0)
    }

    /// A top card. The whole card is a target for its main action; its words stay buttons of their own.
    private func cardStyle<V: View>(_ content: V, onTap: (() -> Void)? = nil) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.lnSurface))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.lnRule))
            .overlay(alignment: .leading) { Rectangle().fill(Color.lnAccent).frame(width: 3).padding(.vertical, 1) }
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .listRowInsets(EdgeInsets(top: 6, leading: Spacing.page, bottom: 6, trailing: Spacing.page))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .contentShape(Rectangle())
            .onTapGesture { onTap?() }
    }

    private var morningCard: some View {
        let line = todaysLine
        return cardStyle(VStack(alignment: .leading, spacing: 8) {
            SectionTitle("Today\u{2019}s line")
            // A poem line like any other: a wrapped row hangs under it.
            HangingText([line.text], italic: true)
            Text("\(line.poet), \(line.year)")
                .font(.caption).foregroundStyle(Color.lnSecondary)
            // Words, not filled buttons: New poem is the one filled button on this screen.
            HStack(spacing: 20) {
                Button("Start from this line") { beginFrom(line) }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.lnAccent)
                    .buttonStyle(TextActionStyle())
                    .accessibilityIdentifier("beginFromLine")
                Button("Another line") { anotherLine() }
                    .font(.subheadline)
                    .foregroundStyle(Color.lnSecondary)
                    .buttonStyle(TextActionStyle())
                    .accessibilityIdentifier("anotherLine")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("morningLine"), onTap: { beginFrom(line) })
    }

    private func anotherLine() {
        let today = MorningLines.dayKey(.now)
        if morningDay != today { morningDay = today; morningOffset = 0 }
        morningOffset += 1
    }

    /// A new poem with the day's line above it as an epigraph: the writer starts beside it, never inside it.
    private func beginFrom(_ line: MorningLines.Line) {
        let p = Poem()
        context.insert(p)
        p.notebook = current
        Epigraphs.set(.init(text: line.text.replacingOccurrences(of: "\n", with: " / "), poet: line.poet), for: p.id)
        path.append(p)
    }

    private var keptItems: [KeptLines.Item] {
        KeptLines.items(from: poems.map { (id: $0.id, title: $0.displayTitle, ghostLines: $0.ghostLines, updatedAt: $0.updatedAt) })
    }

    private var resurfaced: KeptLines.Item? {
        guard keptRestedWeek != KeptLines.weekKey(.now) else { return nil }
        return KeptLines.resurfacing(keptItems, now: .now)
    }

    private func resurfacedCard(_ item: KeptLines.Item) -> some View {
        cardStyle(VStack(alignment: .leading, spacing: 8) {
            SectionTitle("From the margin of \u{201C}\(item.poemTitle)\u{201D}, \(item.updatedAt.formatted(.dateTime.month(.wide)))")
            Text(item.line).font(.poem(.body, italic: true)).foregroundStyle(Color.lnInk)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 20) {
                Button("Put back") { putBack(item) }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.lnAccent)
                    .buttonStyle(TextActionStyle())
                Button("Let it rest") { keptRestedWeek = KeptLines.weekKey(.now) }
                    .font(.subheadline)
                    .foregroundStyle(Color.lnSecondary)
                    .buttonStyle(TextActionStyle())
            }
        }
        .accessibilityElement(children: .contain), onTap: {
            if let poem = poems.first(where: { $0.id == item.poemID }) { path.append(poem) }
        })
    }

    @ViewBuilder private var keptSection: some View {
        let items = keptItems
        Text("Lines you set aside in a margin, from every poem. The newest sit at the top; one older line comes back each week.")
            .font(.footnote)
            .foregroundStyle(Color.lnSecondary)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        if items.isEmpty {
            EmptyNote(title: "No margin lines yet.",
                      message: "Set a line aside while you write and it waits here.")
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }
        ForEach(items) { item in
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.line).font(.poem(.body, italic: true)).foregroundStyle(Color.lnInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Margin of \u{201C}\(item.poemTitle)\u{201D} · \(item.updatedAt.formatted(.dateTime.month(.abbreviated).day()))")
                        .font(.caption).foregroundStyle(Color.lnSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button("Put back") { putBack(item) }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.lnAccent)
                    .buttonStyle(TextActionStyle())
                Button("New poem") { startWith(item) }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.lnAccent)
                    .buttonStyle(TextActionStyle())
                    .accessibilityLabel("Start a new poem with this line")
            }
            .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 12))
            .listRowBackground(Color.clear)
        }
    }

    private func putBack(_ item: KeptLines.Item) {
        guard let poem = poems.first(where: { $0.id == item.poemID }), poem.ghostLines.indices.contains(item.index),
              poem.ghostLines[item.index] == item.line else { return }
        poem.ghostLines.remove(at: item.index)
        poem.body = PoemEditing.putBack(item.line, into: poem.body)
        poem.updatedAt = .now
        toast = Toast(message: "Back in \u{201C}\(poem.displayTitle)\u{201D}", actionTitle: "Open") { path.append(poem) }
    }

    private func startWith(_ item: KeptLines.Item) {
        let p = Poem(body: item.line + "\n")
        context.insert(p)
        p.notebook = current
        EditorView.focusPoemFor = p.id
        path.append(p)
    }

    /// Poems from files: confirm what's coming in, and when the poems were first written. They go into the
    /// notebook that's open.
    private var importReview: some View {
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
                }
            }
            .navigationTitle(current.map { "Add to \($0.name)" } ?? "Add poems")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { pendingImport = [] } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let n = pendingImport.count
                        for p in pendingImport {
                            let poem = Poem(title: p.title, body: p.body, firstWritten: importDate)
                            context.insert(poem)
                            poem.notebook = current
                        }
                        pendingImport = []
                        let skipped = importSkipped == 0 ? ""
                            : ". \(importSkipped) \(importSkipped == 1 ? "file" : "files") couldn\u{2019}t be read"
                        toast = Toast(message: (n == 1 ? "Added 1 poem" : "Added \(n) poems") + skipped, actionTitle: "OK") {}
                    }
                }
            }
        }
    }

    private var hasPoemThisYear: Bool {
        let year = Calendar.current.component(.year, from: .now)
        return poems.contains { Calendar.current.component(.year, from: $0.firstWritten) == year && !$0.isExample }
    }

    /// Let it rest: the poem leaves the list for a week, then comes back as a card. No notification.
    private func rest(_ poem: Poem) {
        Resting.rest(poem.id)
        restTick += 1
        toast = Toast(message: "\u{201C}\(poem.displayTitle)\u{201D} is resting for a week", actionTitle: "Undo") {
            Resting.wake(poem.id)
            restTick += 1
        }
    }

    /// A poem whose week of rest is over, waiting to be looked at again.
    private var backFromRest: Poem? {
        _ = restTick
        return poems.first { Resting.isBack($0.id) }
    }

    private func restedCard(_ poem: Poem) -> some View {
        cardStyle(VStack(alignment: .leading, spacing: 8) {
            SectionTitle("Back from resting")
            Text(poem.displayTitle).font(.poem(.title3, weight: 500)).foregroundStyle(Color.lnText)
            if let first = PoemText.lines(poem.body).first(where: { !$0.isStanzaBreak })?.text {
                HangingText([first], style: .callout, maxRows: 2)
            }
            HStack(spacing: 20) {
                Button("Open it") {
                    Resting.wake(poem.id)
                    restTick += 1
                    path.append(poem)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.lnAccent)
                .buttonStyle(TextActionStyle())
                Button("Another week") { Resting.rest(poem.id); restTick += 1 }
                    .font(.subheadline)
                    .foregroundStyle(Color.lnSecondary)
                    .buttonStyle(TextActionStyle())
            }
        }
        .accessibilityElement(children: .contain), onTap: {
            Resting.wake(poem.id)
            restTick += 1
            path.append(poem)
        })
    }

    /// In December, once there are five poems from this year: the year's anthology, until the writer says not now.
    private var showAnthologyCard: Bool {
        let cal = Calendar.current
        let now = Date.now
        let year = cal.component(.year, from: now)
        return cal.component(.month, from: now) == 12 && anthologyDismissedYear != year
            // A small book needs a body of work: offered from five poems written this year.
            && poems.filter { cal.component(.year, from: $0.firstWritten) == year && !$0.isExample }.count >= 5
    }

    private var anthologyCard: some View {
        cardStyle(VStack(alignment: .leading, spacing: 8) {
            SectionTitle("The Year in Lines")
            Text("This year\u{2019}s poems, typeset as a small book you can keep.")
                .font(.poem(.body)).foregroundStyle(Color.lnText)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 20) {
                Button("Open it") { showAnthology = true }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.lnAccent)
                    .buttonStyle(TextActionStyle())
                    .accessibilityIdentifier("openAnthology")
                Button("Not now") { anthologyDismissedYear = Calendar.current.component(.year, from: .now) }
                    .font(.subheadline).foregroundStyle(Color.lnSecondary).buttonStyle(TextActionStyle())
            }
        }, onTap: { showAnthology = true })
    }

    /// The open notebook's cover: a small book with a spine, its description, and Edit.
    private func coverHeader(_ nb: Notebook) -> some View {
        let cover = NotebookCover.named(nb.coverName)
        return Section {
            let titleLayout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                           : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
            titleLayout {
                Text(nb.name)
                    .font(.poem(.largeTitle, weight: 500))
                    .foregroundStyle(Color.lnText)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                Button("Edit") { editingNotebook = nb }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.lnAccent)
                    .buttonStyle(TextActionStyle())
                    .accessibilityLabel("Edit this notebook")
                    .accessibilityIdentifier("editNotebook")
            }
            .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            HStack(alignment: .center, spacing: 14) {
                if let cover {
                    RoundedRectangle(cornerRadius: Radius.page)
                        .fill(cover.color)
                        .overlay(alignment: .leading) { Rectangle().fill(Color.black.opacity(0.15)).frame(width: 5) }
                        .frame(width: 36, height: 48)
                        .accessibilityHidden(true)
                }
                if !nb.blurb.isEmpty {
                    Text(nb.blurb)
                        .font(.poem(.callout, italic: true))
                        .foregroundStyle(Color.lnSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text(cover == nil ? "Add a description and cover" : "Add a description")
                        .font(.subheadline)
                        .foregroundStyle(Color.lnSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("notebookCover")
            .listRowInsets(EdgeInsets(top: 2, leading: 20, bottom: 6, trailing: 20))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }

    /// Every empty list gets the same treatment: one line in the serif, one sentence, and an action where one helps.
    @ViewBuilder private var emptyState: some View {
        if !search.trimmingCharacters(in: .whitespaces).isEmpty {
            EmptyNote(title: "No poems match.", message: "Nothing in your poems says \u{201C}\(search)\u{201D}.",
                      action: ("Clear the search", { search = "" }))
        } else {
            switch filter {
            case .pressed:
                EmptyNote(title: "Nothing pressed yet.", message: "A poem shows here once you share or copy it from the Press.")
            case .all, .kept:
                if !inScope.isEmpty {
                    // Everything here is resting: say so, so it never looks lost.
                    EmptyNote(title: "Resting.", message: "Poems you let rest come back here in a week. Search finds them sooner.")
                } else {
                    EmptyNote(title: "Nothing in this notebook yet.", message: "A poem you start here stays here.")
                }
            }
        }
    }

    private func duplicate(_ poem: Poem) {
        let copy = Poem(title: poem.title.isEmpty ? "" : poem.title + " (copy)", body: poem.body)
        context.insert(copy)
        copy.notebook = poem.notebook
        toast = Toast(message: "Copied \u{201C}\(poem.displayTitle)\u{201D}", actionTitle: "Open") { path.append(copy) }
    }

    private var emptyPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text("A blank page.")
                .font(.poem(.largeTitle, weight: 500))
                .foregroundStyle(Color.lnText)
            Text("Write your first poem.")
                .foregroundStyle(Color.lnSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            NewPoemButton(action: newPoem).frame(maxWidth: .infinity)
            Button("Add the example poem") { openExample() }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.lnAccent)
                .buttonStyle(TextActionStyle())
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, Spacing.page)
        .padding(.bottom, 12)
    }

    /// Notebooks opens the shelf: every notebook as a book, The Year in Lines, New notebook, bringing poems in
    /// and the Wastebasket. One tap, one place.
    private var notebooksMenu: some View {
        Button("Notebooks") { showShelf = true }
            .accessibilityIdentifier("notebooksMenu")
    }

    /// How much of each poem the cards show, chosen from the page's title.
    @ViewBuilder private var densityMenu: some View {
        Picker("Cards show", selection: $cardDensity) {
            Text("Titles only").tag(0)
            Text("First line").tag(1)
            Text("First two lines").tag(2)
        }
    }

    /// New notebook opens one sheet for its name, description and cover. Cancel takes the notebook away.
    private func createNotebook(moving poem: Poem?) {
        // A notebook with no name yet is one being made; its sheet asks for the name.
        let nb = Notebook(name: "")
        context.insert(nb)
        previousNotebookID = currentID
        if let poem {
            movedPoem = (poem, poem.notebook)
            poem.notebook = nb
        } else {
            currentID = nb.id.uuidString
        }
        newNotebookID = nb.id
        editingNotebook = nb
    }

    /// If a new notebook was left without a name, it was never made: take it away.
    private func finishNotebookSheet() {
        if let id = newNotebookID, let nb = notebooks.first(where: { $0.id == id }), nb.name.isEmpty {
            cancelNewNotebook(nb)
        }
        newNotebookID = nil
        previousNotebookID = nil
        movedPoem = nil
    }

    /// A notebook left without a name (the app was closed while its sheet was open) was never made.
    private func removeUnnamedNotebooks() {
        guard editingNotebook == nil else { return }
        let all = (try? context.fetch(FetchDescriptor<Notebook>())) ?? []
        for nb in all where nb.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if currentID == nb.id.uuidString { currentID = "" }
            context.delete(nb)
        }
    }

    private func cancelNewNotebook(_ nb: Notebook) {
        guard nb.name.isEmpty else { return }
        for p in nb.poems { p.notebook = nil }
        if let moved = movedPoem { moved.poem.notebook = moved.from }
        if currentID == nb.id.uuidString { currentID = previousNotebookID ?? "" }
        newNotebookID = nil
        context.delete(nb)
    }

    /// "Summer" stays "Summer" unless a notebook already has that name; then it becomes "Summer 2", and so on.
    static func uniqueName(_ name: String, among existing: [String]) -> String {
        let taken = Set(existing.map { $0.lowercased() })
        guard taken.contains(name.lowercased()) else { return name }
        var n = 2
        while taken.contains("\(name) \(n)".lowercased()) { n += 1 }
        return "\(name) \(n)"
    }

    /// Deleting moves to the Wastebasket at once, with Undo; nothing is removed for 30 days.
    private func delete(_ poem: Poem) {
        Wastebasket.move(poem)
        toast = Toast(message: "\u{201C}\(poem.displayTitle)\u{201D} moved to the wastebasket", actionTitle: "Undo") {
            Wastebasket.restore(poem)
        }
    }

    private func deleteNotebook(_ nb: Notebook) {
        Wastebasket.move(nb)
        currentID = ""
        toast = Toast(message: "\u{201C}\(nb.name)\u{201D} moved to the wastebasket. Its poems stay in All poems.", actionTitle: "Undo") {
            Wastebasket.restore(nb)
            currentID = nb.id.uuidString
        }
    }

    /// A poem left with no title, no lines and nothing in the margin isn't kept. One that once had words (it
    /// has saved versions) is never deleted outright: it goes to the Wastebasket with its drafts, with Undo,
    /// so clearing a poem by accident loses nothing.
    private func removeEmptyPoems() {
        for p in poems where PoemText.isBlank(p.title) && PoemText.isBlank(p.body) && p.ghostLines.isEmpty {
            if p.versions.isEmpty {
                PressedPages.remove(poemID: p.id)
                Epigraphs.set(nil, for: p.id)
                context.delete(p)
            } else {
                Wastebasket.move(p)
                toast = Toast(message: "The emptied poem went to the wastebasket, with its versions.", actionTitle: "Undo") {
                    Wastebasket.restore(p)
                }
            }
        }
    }

    /// A quick capture opens a new poem in the current notebook, cursor in the poem, whatever was on screen.
    private func handleCapture() {
        guard let request = capture.pending else { return }
        capture.pending = nil
        showSettings = false
        let p = Poem(body: request.firstLine.map { $0 + "\n" } ?? "")
        context.insert(p)
        p.notebook = current
        if let e = request.epigraph { Epigraphs.set(e, for: p.id) }
        EditorView.focusPoemFor = p.id
        path = [p]
    }

    private func newPoem() {
        let p = Poem()
        context.insert(p)
        p.notebook = current
        path.append(p)
    }

    private func openExample() {
        // One example is enough: open the one already here instead of adding another copy.
        if let existing = poems.first(where: { $0.isExample }) {
            path.append(existing)
            return
        }
        let p = Poem(title: ExamplePoem.title, body: ExamplePoem.body)
        p.isExample = true
        context.insert(p)
        p.notebook = current
        path.append(p)
    }
}

enum ExamplePoem {
    static let title = "Low Tide"
    static let body = """
    The harbor empties like a held breath,
    boats leaning on their own reflections,
    gulls rehearsing the same three notes.

    I came down to the water to be told
    nothing, and the water told me
    nothing, slowly, the whole way out.
    """
}

/// A poem in the notebook, shown as a sheet of paper.
struct PoemCard: View {
    let poem: Poem
    var showNotebook = false
    /// 0 the title only, 1 the first line, 2 the first two lines.
    var density = 1

    private var firstLine: String? {
        PoemText.lines(poem.body).first { !$0.isStanzaBreak }?.text
    }

    private var opening: [String] {
        Array(PoemText.lines(poem.body).filter { !$0.isStanzaBreak }.prefix(max(1, density)).map(\.text))
    }

    private var meta: String {
        let lines = PoemText.lineCount(poem.body)
        var parts = poem.isExample ? ["Example"] : []
        parts.append(poem.updatedAt.formatted(.dateTime.month(.abbreviated).day()))
        parts.append("\(lines) \(lines == 1 ? "line" : "lines")")
        if poem.pressedAt != nil { parts.append("Pressed") }
        if showNotebook, let nb = poem.notebook, nb.deletedAt == nil { parts.append(nb.name) }
        return parts.joined(separator: " · ")
    }

    /// Titles only: one row, the title and a short date ("Mon" this week, "Dec 14" before).
    private var shortDate: String {
        let weekAgo = Calendar.current.date(byAdding: .day, value: -6, to: Calendar.current.startOfDay(for: .now)) ?? .now
        return poem.firstWritten >= weekAgo ? poem.firstWritten.formatted(.dateTime.weekday(.abbreviated))
                                            : poem.firstWritten.formatted(.dateTime.month(.abbreviated).day())
    }

    var body: some View {
        if density == 0 { compactRow } else { fullCard }
    }

    private var compactRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(poem.displayTitle)
                .font(.poem(.body))
                .foregroundStyle(poem.title.isEmpty ? Color.lnSecondary : Color.lnText)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(shortDate).font(.footnote).foregroundStyle(Color.lnSecondary)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 48)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.lnSurface))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.lnRule))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([poem.displayTitle, "first written " + poem.firstWritten.formatted(date: .abbreviated, time: .omitted)].joined(separator: ", "))
    }

    private var fullCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(poem.displayTitle)
                .font(.poem(.title3, weight: 500))
                .foregroundStyle(poem.title.isEmpty ? Color.lnSecondary : Color.lnText)
            if firstLine != nil {
                // The opening lines, wrapped under themselves like the editor, never cut mid-word.
                HangingText(opening, style: .callout, maxRows: density == 1 ? 2 : 4)
            } else {
                Text("Empty").font(.poem(.callout, italic: true)).foregroundStyle(Color.lnSecondary)
            }
            Text(meta)
                .font(.footnote)
                .foregroundStyle(Color.lnSecondary)
                .padding(.top, 2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.lnSurface))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.lnRule))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([poem.displayTitle, firstLine ?? "Empty", meta].joined(separator: ", "))
    }
}

/// An empty list: one line in the serif, one sentence, and an optional action.
struct EmptyNote: View {
    let title: String
    let message: String
    var action: (String, () -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.poem(.title3, weight: 500))
                .foregroundStyle(Color.lnText)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Color.lnSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if let action {
                Button(action.0, action: action.1)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.lnAccent)
                    .buttonStyle(TextActionStyle())
            }
        }
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}

/// The whole poem, shown when a card is held.
struct PoemPreview: View {
    let poem: Poem
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !PoemText.isBlank(poem.title) {
                Text(poem.title).font(.poem(.title3, weight: 500)).foregroundStyle(Color.lnText)
            }
            if poem.body.isEmpty {
                Text("No lines yet.").font(.poem(.body)).foregroundStyle(Color.lnSecondary)
            } else {
                HangingText(poem.body.components(separatedBy: "\n"))
            }
        }
        .padding(20)
        .frame(width: 340, alignment: .leading)
        .background(Color.lnSurface)
    }
}

/// Every notebook as a small book: its cover, name, description and poem count. Tapping one opens it.
struct NotebookShelf: View {
    let notebooks: [Notebook]
    let poems: [Poem]
    let currentID: String
    var showYear = false
    let onPick: (String) -> Void
    let onNew: () -> Void
    var onYear: () -> Void = {}
    var onNewPoemIn: (String) -> Void = { _ in }
    var onAddFiles: () -> Void = {}
    var onWastebasket: () -> Void = {}
    static let newPoemToken = "lineation:new-poem"
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    private func count(_ nb: Notebook?) -> Int {
        guard let nb else { return poems.count }
        return poems.filter { $0.notebook?.id == nb.id }.count
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                // Drag New poem onto a notebook to start a poem there (or hold a notebook: New poem here).
                if !notebooks.isEmpty {
                HStack(spacing: 10) {
                    // Tap: a new poem in the notebook that's open. Drag onto a book: a new poem in that notebook.
                    Button { onNewPoemIn(currentID) } label: {
                        Text("New poem")
                            .font(.headline)
                            .foregroundStyle(Color.lnOnAccent)
                            .padding(.horizontal, 20)
                            .frame(minHeight: 46)
                            .background(Capsule().fill(Color.lnAccentFill))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .draggable(Self.newPoemToken)
                    .accessibilityHint("Starts a poem here. To start one in another notebook, hold that notebook and choose New poem here.")
                    Text("Drag onto a notebook")
                        .font(.footnote)
                        .foregroundStyle(Color.lnSecondary)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 260 : 150), spacing: 16)],
                          spacing: 20) {
                    book(title: "All poems", blurb: "Every poem, in every notebook.", color: Color.lnSurface, onCover: false,
                         count: count(nil), selected: currentID.isEmpty) { onPick("") }
                    ForEach(notebooks) { nb in
                        book(title: nb.name, blurb: nb.blurb,
                             color: NotebookCover.named(nb.coverName)?.color ?? Color.lnSurface,
                             onCover: NotebookCover.named(nb.coverName) != nil,
                             count: count(nb), selected: currentID == nb.id.uuidString) { onPick(nb.id.uuidString) }
                            .dropDestination(for: String.self) { items, _ in
                                guard items.contains(Self.newPoemToken) else { return false }
                                onNewPoemIn(nb.id.uuidString)
                                return true
                            }
                            // The word alternative to dragging New poem onto a notebook.
                            .contextMenu {
                                Button("New poem here") { onNewPoemIn(nb.id.uuidString) }
                                Button("Open") { onPick(nb.id.uuidString) }
                            }
                    }
                    if showYear { yearBook }
                    // A new notebook is an empty book on the shelf.
                    Button(action: onNew) {
                        Text("New notebook\u{2026}")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.lnAccent)
                            .frame(maxWidth: .infinity, minHeight: 120)
                            .overlay(RoundedRectangle(cornerRadius: Radius.page)
                                .strokeBorder(Color.lnBorder, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("shelfNewNotebook")
                }
                .padding(20)
                // The shelf's other two tools, as plain rows under the books.
                VStack(spacing: 0) {
                    shelfRow("Add poems from files\u{2026}", id: "addFromFiles", action: onAddFiles)
                    Divider().padding(.leading, 16)
                    shelfRow("Wastebasket", id: "wastebasket", action: onWastebasket)
                }
                .background(RoundedRectangle(cornerRadius: Radius.card).fill(Color.lnSurface))
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            .background(Color.lnGround)
            .navigationTitle("Notebooks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
    }

    private func shelfRow(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(Color.lnText)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.lnSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    /// The Year in Lines, as a book on the shelf.
    private var yearBook: some View {
        Button(action: onYear) {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("The Year in Lines").font(.poem(.headline, weight: 500))
                    Text(String(Calendar.current.component(.year, from: .now))).font(.footnote).opacity(0.8)
                }
                .foregroundStyle(.white)
                .padding(12)
                .padding(.leading, 6)
                .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: Radius.page).fill(Color(uiColor: Theme.dynamic(0x3A1846, 0x3D1F4D))))
                .overlay(alignment: .leading) { Rectangle().fill(Color.black.opacity(0.2)).frame(width: 8) }
                .clipShape(RoundedRectangle(cornerRadius: Radius.page))
                .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
                Text("A small book of this year").font(.caption).foregroundStyle(Color.lnSecondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("The Year in Lines")
        .accessibilityHint("A small book of this year's poems")
        .accessibilityIdentifier("shelfYear")
    }

    private func book(title: String, blurb: String, color: Color, onCover: Bool, count: Int, selected: Bool,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                // The cover: a small book with a spine.
                ZStack(alignment: .bottomLeading) {
                    RoundedRectangle(cornerRadius: Radius.page).fill(color)
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(Color.lnText, Color.lnSurface)
                            .padding(8)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    }
                    Rectangle().fill(Color.black.opacity(0.12)).frame(width: 8).frame(maxHeight: .infinity, alignment: .leading)
                    // On a colored cover the name sits on a paper label, so it reads on every cover.
                    Text(title)
                        .font(.poem(.headline, weight: 500))
                        .foregroundStyle(Color.lnText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, onCover ? 6 : 0)
                        .padding(.vertical, onCover ? 3 : 0)
                        .background(onCover ? Color.lnSurface : Color.clear, in: RoundedRectangle(cornerRadius: 3))
                        .lineLimit(3)
                        .padding(12)
                        .padding(.leading, 6)
                }
                .frame(minHeight: 120)
                .clipShape(RoundedRectangle(cornerRadius: Radius.page))
                .overlay(RoundedRectangle(cornerRadius: Radius.page).strokeBorder(selected ? Color.lnText : Color.lnRule,
                                                                         lineWidth: selected ? 2 : 1))
                .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
                if !blurb.isEmpty {
                    Text(blurb).font(.footnote).foregroundStyle(Color.lnSecondary).lineLimit(2)
                }
                Text(count == 1 ? "1 poem" : "\(count) poems").font(.caption).foregroundStyle(Color.lnSecondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue("\(count == 1 ? "1 poem" : "\(count) poems")\(blurb.isEmpty ? "" : ", \(blurb)")")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
