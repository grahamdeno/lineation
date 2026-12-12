import SwiftData
import SwiftUI

/// The year's poems as a small private book: a cover, counts, contents, and a PDF to keep. Free, like export.
struct AnthologyView: View {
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

    private var all: [Anthology.Entry] {
        Anthology.entries(poems.map { (title: $0.title, body: $0.body, firstWritten: $0.firstWritten, isExample: $0.isExample) }, year: year)
    }
    private var chosen: [Anthology.Entry] { all.enumerated().filter { !left.contains($0.offset) }.map(\.element) }
    private var notebookCount: Int {
        Set(poems.filter { Calendar.current.component(.year, from: $0.firstWritten) == year }.compactMap { $0.notebook?.id }).count
    }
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
                if all.isEmpty {
                    Text("No poems first written in \(String(year)) yet. The book fills itself as you write.")
                        .font(.subheadline)
                        .foregroundStyle(Color.lnSecondary)
                        .multilineTextAlignment(.center)
                } else {
                    // Counts only once there are a few poems, and never a zero: small numbers set large read as a judgment.
                    HStack(spacing: 28) {
                        if chosen.count >= 3 {
                            stat("\(chosen.count)", chosen.count == 1 ? "poem" : "poems")
                            stat("\(Anthology.lineCount(chosen))", Anthology.lineCount(chosen) == 1 ? "line" : "lines")
                            if notebookCount > 0 { stat("\(notebookCount)", notebookCount == 1 ? "notebook" : "notebooks") }
                        }
                    }
                    contents
                    FlowLayout(spacing: 10) {
                        Button(choosing ? "Done choosing" : "Choose poems") { choosing.toggle() }
                            .buttonStyle(ChipStyle(selected: choosing))
                        Button("Save as PDF") { save() }
                            .buttonStyle(PrimaryButtonStyle())
                            .fixedSize()
                            .disabled(chosen.isEmpty)
                            .accessibilityIdentifier("saveAnthology")
                    }
                }
                Text("Made on this iPhone, for you only. Counts, never comparisons.")
                    .font(.footnote)
                    .foregroundStyle(Color.lnSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(20)
        }
        .background(Color.lnGroundDeep.ignoresSafeArea())
        .navigationTitle("The Year in Lines")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $shareItem) { ShareSheet(items: [$0.url]) }
        .alert("Couldn’t make the PDF", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        } message: { Text("Free up some space on this iPhone, then try again. Your poems are safe.") }
    }

    private var cover: some View {
        VStack(spacing: 10) {
            Text(String(year)).font(.poem(.subheadline)).tracking(3).foregroundStyle(Color.white.opacity(0.75))
            Rectangle().fill(Color.white.opacity(0.6)).frame(width: 30, height: 2)
            Text("The Year\nin Lines").font(.poem(.title, weight: 500)).multilineTextAlignment(.center).foregroundStyle(.white)
            if !writerName.trimmingCharacters(in: .whitespaces).isEmpty {
                Text("poems by \(writerName)").font(.poem(.subheadline, italic: true)).foregroundStyle(Color.white.opacity(0.8))
            }
        }
        .frame(width: 220, height: 300)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color(uiColor: Theme.dynamic(0x3A1846, 0x3D1F4D))))
        .shadow(color: .black.opacity(0.25), radius: 14, y: 8)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Cover: \(String(year)), The Year in Lines")
    }

    private func stat(_ n: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(n).font(.poem(.title2, weight: 500)).foregroundStyle(Color.lnText)
            Text(label).font(.caption).foregroundStyle(Color.lnSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var contents: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("CONTENTS, IN THE ORDER YOU WROTE THEM")
                .font(.caption.weight(.semibold)).tracking(1).foregroundStyle(Color.lnSecondary)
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
