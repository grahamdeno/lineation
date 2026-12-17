import SwiftData
import SwiftUI

/// The year's poems as a small private book: a cover, counts, contents, and a PDF to keep. Free, like export.
struct AnthologyView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var inSheet = true
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var unlock: UnlockStore
    @Query(filter: #Predicate<Poem> { $0.deletedAt == nil }, sort: \Poem.firstWritten) private var poems: [Poem]
    @AppStorage("writerName") private var writerName = ""
    @AppStorage("pressStyle") private var styleRaw = ""
    @State private var year = Calendar.current.component(.year, from: .now)
    @State private var left: Set<Int> = []
    @State private var choosing = false
    @State private var shareItem: ShareItem?
    @State private var failed = false
    @State private var paging = false

    private var all: [Anthology.Entry] {
        Anthology.entries(poems.map { (title: $0.title, body: $0.body, firstWritten: $0.firstWritten, isExample: $0.isExample) }, year: year)
    }
    private var chosen: [Anthology.Entry] { all.enumerated().filter { !left.contains($0.offset) }.map(\.element) }
    private var style: PressStyle {
        let s = PressStyle(rawValue: styleRaw) ?? .plain
        return s.needsUnlock && !unlock.isUnlocked ? .plain : s
    }

    var body: some View {
        if inSheet {
            NavigationStack {
                content.toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            }
        } else {
            content
        }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: 18) {
                cover
                if !chosen.isEmpty {
                    Text("Tap the cover to page through")
                        .font(.footnote)
                        .foregroundStyle(Color.lnSecondary)
                }
                if all.isEmpty {
                    Text("No poems first written in \(String(year)) yet. The book fills itself as you write.")
                        .font(.subheadline)
                        .foregroundStyle(Color.lnSecondary)
                        .multilineTextAlignment(.center)
                } else {
                    contents
                    // At the largest sizes the two buttons stack in the page instead of covering it.
                    if typeSize.isAccessibilitySize { bottomButtons }
                }
            }
            .padding(20)
        }
        // Two buttons of one size and shape, always in reach at the bottom.
        .safeAreaInset(edge: .bottom) {
            if !all.isEmpty && !typeSize.isAccessibilitySize {
                bottomButtons
                    .padding(.horizontal, Spacing.page)
                    .padding(.vertical, 10)
                    .background(Color.lnGroundDeep.opacity(0.97))
            }
        }
        .background(Color.lnGroundDeep.ignoresSafeArea())
        .navigationTitle("The Year in Lines")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $shareItem, onDismiss: { NotebookExport.clearShared() }) { ShareSheet(items: [$0.url]) }
        .fullScreenCover(isPresented: $paging) { BookPager(year: year, entries: chosen) }
        .alert("Couldn’t make the PDF", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        } message: { Text("Free up some space on this iPhone, then try again. Your poems are safe.") }
    }

    private var bottomButtons: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            Button { choosing.toggle() } label: {
                Text(choosing ? "Done choosing" : "Choose poems")
                    .font(.headline)
                    .foregroundStyle(Color.lnText)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .overlay(RoundedRectangle(cornerRadius: Radius.control).strokeBorder(Color.lnBorder))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button("Save the PDF") { save() }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(chosen.isEmpty)
                .accessibilityIdentifier("saveAnthology")
        }
    }

    private var cover: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("The Year in Lines").font(.poem(.title, weight: 400)).foregroundStyle(.white)
                .minimumScaleFactor(0.6)
                .fixedSize(horizontal: false, vertical: true)
            Text(String(year)).font(.poem(.subheadline)).foregroundStyle(Color.white.opacity(0.8))
            if !writerName.trimmingCharacters(in: .whitespaces).isEmpty {
                Text("poems by \(writerName)").font(.poem(.subheadline, italic: true)).foregroundStyle(Color.white.opacity(0.8))
            }
        }
        .padding(.top, 40)
        .padding(.leading, 30)
        .padding(.trailing, 20)
        .padding(.bottom, 20)
        .frame(width: 220, alignment: .topLeading)
        .frame(minHeight: 300, alignment: .topLeading)
        // The spine.
        .overlay(alignment: .leading) { Rectangle().fill(Color.black.opacity(0.2)).frame(width: 10) }
        .clipShape(RoundedRectangle(cornerRadius: Radius.page))
        .background(RoundedRectangle(cornerRadius: Radius.page).fill(Color(uiColor: Theme.dynamic(0x3A1846, 0x3D1F4D))))
        .shadow(color: .black.opacity(0.25), radius: 14, y: 8)
        .onTapGesture { if !chosen.isEmpty { paging = true } }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Cover: \(String(year)), The Year in Lines")
        .accessibilityAddTraits(chosen.isEmpty ? [] : .isButton)
        .accessibilityHint(chosen.isEmpty ? "" : "Pages through the book")
        .accessibilityIdentifier("anthologyCover")
    }


    private var contents: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle("Contents, in the order you wrote them")
                .padding(.bottom, 6)
            ForEach(Array(all.enumerated()), id: \.offset) { i, e in
                HStack {
                    if choosing {
                        Image(systemName: left.contains(i) ? "circle" : "checkmark.circle.fill")
                            .foregroundStyle(left.contains(i) ? Color.lnSecondary : Color.lnAccent)
                            .accessibilityHidden(true)
                    }
                    Text(e.title).font(.poem(.body)).foregroundStyle(left.contains(i) ? Color.lnSecondary : Color.lnInk)
                    Spacer()
                    Text(e.firstWritten.formatted(.dateTime.month(.abbreviated).day())).font(.caption).foregroundStyle(Color.lnSecondary)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
                .onTapGesture { if choosing { toggle(i) } }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(choosing ? .isButton : [])
                .accessibilityValue(choosing ? (left.contains(i) ? "Left out" : "Included") : "")
                .accessibilityAction { if choosing { toggle(i) } }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.lnSurface))
    }

    private func toggle(_ i: Int) {
        if left.contains(i) { left.remove(i) } else { left.insert(i) }
    }

    private func save() {
        let opts = PressOptions(showName: true, showDate: true, showCredit: false, name: writerName, font: .newsreader,
                                ornament: StanzaOrnament.current)
        let data = Anthology.pdf(chosen, year: year, name: writerName, style: style, options: opts)
        if let url = try? NotebookExport.temporaryFile(named: "The Year in Lines \(year).pdf", data: data) {
            shareItem = ShareItem(url: url)
        } else {
            failed = true
        }
    }
}

/// The year's book, a page at a time: swipe through the poems as they'll be set.
struct BookPager: View {
    let year: Int
    let entries: [Anthology.Entry]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            TabView {
                ForEach(Array(entries.enumerated()), id: \.offset) { i, e in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(e.title.isEmpty ? "Untitled" : e.title).font(.poem(.title2, weight: 500)).foregroundStyle(Color.lnText)
                            HangingText(e.lines)
                            Text("\(i + 1) of \(entries.count)").font(.footnote).foregroundStyle(Color.lnSecondary)
                        }
                        .padding(28)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .background(Color.lnSurface.ignoresSafeArea())
            .navigationTitle("The Year in Lines \(String(year))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
    }
}
