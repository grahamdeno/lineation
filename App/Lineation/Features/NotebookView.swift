import SwiftData
import SwiftUI

struct NotebookView: View {
    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", drafts = "Drafts", pressed = "Pressed"
        var id: String { rawValue }
    }

    @Environment(\.modelContext) private var context
    @Query(sort: \Poem.updatedAt, order: .reverse) private var poems: [Poem]
    @State private var filter: Filter = .all
    @State private var path: [Poem] = []
    @State private var showSettings = false
    @State private var pendingDelete: Poem?

    private var shown: [Poem] {
        switch filter {
        case .all: return poems
        case .drafts: return poems.filter { $0.pressedAt == nil }
        case .pressed: return poems.filter { $0.pressedAt != nil }
        }
    }

    private var countLine: String {
        let drafts = poems.filter { $0.pressedAt == nil }.count
        let p = "\(poems.count) \(poems.count == 1 ? "poem" : "poems")"
        return drafts > 0 ? "\(p) · \(drafts) \(drafts == 1 ? "draft" : "drafts")" : p
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    header
                        .listRowBackground(Color.lnGround)
                        .listRowSeparator(.hidden)
                }
                if poems.isEmpty {
                    emptyState
                        .listRowBackground(Color.lnGround)
                        .listRowSeparator(.hidden)
                } else {
                    Section {
                        ForEach(shown) { poem in
                            NavigationLink(value: poem) { PoemRow(poem: poem) }
                                .listRowBackground(Color.lnGround)
                                .listRowSeparatorTint(Color.lnRule)
                                .swipeActions {
                                    Button("Delete", role: .destructive) { pendingDelete = poem }
                                }
                        }
                    } footer: {
                        Text("Stored on this iPhone only")
                            .font(.footnote)
                            .foregroundStyle(Color.lnSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 16)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.lnGround)
            .navigationDestination(for: Poem.self) { EditorView(poem: $0) }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings") { showSettings = true }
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
                Text("This can't be undone. Export your notebook first if you want a copy.")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Notebook")
                    .font(.system(.largeTitle, design: .serif).weight(.medium))
                    .foregroundStyle(Color.lnText)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: newPoem) {
                    Text("New poem")
                        .font(.headline)
                        .foregroundStyle(Color.lnOnAccent)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background(Capsule().fill(Color.lnAccentFill))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("newPoem")
            }
            if !poems.isEmpty {
                Text(countLine).font(.subheadline).foregroundStyle(Color.lnSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Filter.allCases) { f in
                            Button(f.rawValue) { filter = f }
                                .buttonStyle(ChipStyle(selected: filter == f))
                                .accessibilityAddTraits(filter == f ? .isSelected : [])
                        }
                    }
                }
            }
        }
        .padding(.top, 8)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("No poems yet")
                .font(.system(.title2, design: .serif).weight(.medium))
                .foregroundStyle(Color.lnText)
            Text("Your poems are stored on this iPhone only. Line breaks stay exactly where you put them.")
                .foregroundStyle(Color.lnSecondary)
        }
        .padding(.vertical, 24)
    }

    private func newPoem() {
        let p = Poem()
        context.insert(p)
        path.append(p)
    }
}

struct PoemRow: View {
    let poem: Poem

    private var meta: String {
        let lines = PoemText.lineCount(poem.body)
        var parts = ["\(lines) \(lines == 1 ? "line" : "lines")"]
        let v = poem.versions.count
        if v > 0 { parts.append("\(v) \(v == 1 ? "version" : "versions")") }
        parts.append(poem.pressedAt == nil ? "Draft" : "Pressed")
        return parts.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(poem.displayTitle)
                    .font(.system(.title3, design: .serif).weight(.medium))
                    .foregroundStyle(poem.title.isEmpty ? Color.lnSecondary : Color.lnText)
                Spacer()
                Text(poem.updatedAt, format: .dateTime.month(.abbreviated).day())
                    .font(.footnote)
                    .foregroundStyle(Color.lnSecondary)
            }
            if let first = PoemText.firstLine(poem.body) {
                Text(first)
                    .font(.system(.callout, design: .serif).italic())
                    .foregroundStyle(Color.lnText.opacity(0.85))
                    .lineLimit(2)
            }
            Text(meta).font(.footnote).foregroundStyle(Color.lnSecondary)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}
