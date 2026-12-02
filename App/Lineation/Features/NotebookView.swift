import SwiftData
import SwiftUI

struct NotebookView: View {
    enum StartAction: Equatable { case newPoem, example }

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", drafts = "Drafts", pressed = "Pressed"
        var id: String { rawValue }
    }

    @Binding var startAction: StartAction?
    @Environment(\.modelContext) private var context
    @Query(sort: \Poem.updatedAt, order: .reverse) private var poems: [Poem]
    @State private var filter: Filter = .all
    @State private var search = ""
    @State private var path: [Poem] = []
    @State private var showSettings = false
    @State private var pendingDelete: Poem?

    private var shown: [Poem] {
        let base: [Poem]
        switch filter {
        case .all: base = poems
        case .drafts: base = poems.filter { $0.pressedAt == nil }
        case .pressed: base = poems.filter { $0.pressedAt != nil }
        }
        let q = search.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return base }
        return base.filter { $0.title.localizedCaseInsensitiveContains(q) || $0.body.localizedCaseInsensitiveContains(q) }
    }

    /// Poems grouped by the month they were last changed, newest first.
    private var months: [(String, [Poem])] {
        let cal = Calendar.current
        let groups = Dictionary(grouping: shown) { cal.dateInterval(of: .month, for: $0.updatedAt)?.start ?? $0.updatedAt }
        return groups.keys.sorted(by: >).map { key in
            (key.formatted(.dateTime.month(.wide).year()), groups[key] ?? [])
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if poems.isEmpty {
                    emptyPage
                } else {
                    list
                }
            }
            .background(Color.lnGround.ignoresSafeArea())
            .navigationTitle("Notebook")
            .navigationDestination(for: Poem.self) { EditorView(poem: $0) }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings") { showSettings = true }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !poems.isEmpty {
                    newPoemButton.padding(.bottom, 8)
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .confirmationDialog("Delete this poem and all its versions?",
                                isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                                titleVisibility: .visible) {
                Button("Delete poem", role: .destructive) {
                    if let p = pendingDelete { context.delete(p) }
                    pendingDelete = nil
                }
                Button("Cancel", role: .cancel) { pendingDelete = nil }
            } message: {
                Text("This can't be undone. Export your notebook in Settings first if you want a copy.")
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
    }

    private var list: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Filter.allCases) { f in
                            Button(f.rawValue) { filter = f }
                                .buttonStyle(ChipStyle(selected: filter == f))
                                .accessibilityAddTraits(filter == f ? .isSelected : [])
                        }
                    }
                }
                .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }

            if shown.isEmpty {
                Text(search.isEmpty ? "Nothing here yet." : "No poems match \u{201C}\(search)\u{201D}.")
                    .foregroundStyle(Color.lnSecondary)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }

            ForEach(months, id: \.0) { month, items in
                Section {
                    ForEach(items) { poem in
                        Button { path.append(poem) } label: { PoemCard(poem: poem) }
                            .buttonStyle(.plain)
                            .accessibilityHint("Opens the poem")
                            .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .swipeActions {
                                Button("Delete", role: .destructive) { pendingDelete = poem }
                            }
                            .contextMenu {
                                Button("Delete", role: .destructive) { pendingDelete = poem }
                            }
                    }
                } header: {
                    Text(month)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.lnSecondary)
                        .textCase(nil)
                }
            }

            Section {
                Text("Stored on this iPhone only")
                    .font(.footnote)
                    .foregroundStyle(Color.lnSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .searchable(text: $search, prompt: Text("Search your poems"))
    }

    private var emptyPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text("A blank page.")
                .font(.system(.largeTitle, design: .serif).weight(.medium))
                .foregroundStyle(Color.lnText)
            Text("Write your first poem. Your line breaks stay exactly where you put them, every draft is kept, and nothing leaves this iPhone unless you share it.")
                .foregroundStyle(Color.lnSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            newPoemButton
            Button("Add the example poem") { openExample() }
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 12)
    }

    private var newPoemButton: some View {
        Button(action: newPoem) {
            Label("New poem", systemImage: "square.and.pencil")
                .font(.headline)
                .foregroundStyle(Color.lnOnAccent)
                .padding(.horizontal, 24)
                .frame(minHeight: 52)
                .background(Capsule().fill(Color.lnAccentFill))
                .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("newPoem")
        .frame(maxWidth: .infinity)
    }

    /// A poem left with no title, no lines and nothing in the margin isn't kept.
    private func removeEmptyPoems() {
        for p in poems where PoemText.isBlank(p.title) && PoemText.isBlank(p.body) && p.ghostLines.isEmpty {
            context.delete(p)
        }
    }

    private func newPoem() {
        let p = Poem()
        context.insert(p)
        path.append(p)
    }

    private func openExample() {
        let p = Poem(title: ExamplePoem.title, body: ExamplePoem.body)
        context.insert(p)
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

    private var opening: [String] {
        Array(PoemText.lines(poem.body).filter { !$0.isStanzaBreak }.prefix(2).map(\.text))
    }

    private var meta: String {
        let lines = PoemText.lineCount(poem.body)
        var parts = [poem.updatedAt.formatted(.dateTime.month(.abbreviated).day())]
        parts.append("\(lines) \(lines == 1 ? "line" : "lines")")
        if poem.pressedAt != nil { parts.append("Pressed") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(poem.displayTitle)
                .font(.system(.title3, design: .serif).weight(.medium))
                .foregroundStyle(poem.title.isEmpty ? Color.lnSecondary : Color.lnText)
            if opening.isEmpty {
                Text("Empty").font(.system(.callout, design: .serif).italic()).foregroundStyle(Color.lnSecondary)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(opening.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.system(.callout, design: .serif))
                            .foregroundStyle(Color.lnText)
                            .lineLimit(1)
                    }
                }
            }
            Text(meta)
                .font(.footnote)
                .foregroundStyle(Color.lnSecondary)
                .padding(.top, 2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.lnSurface))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.lnRule))
        .accessibilityElement(children: .combine)
    }
}
