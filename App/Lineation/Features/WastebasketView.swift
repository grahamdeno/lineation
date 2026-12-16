import SwiftData
import SwiftUI

/// Deleted poems and notebooks, each with the days it has left and Restore.
struct WastebasketView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Poem> { $0.deletedAt != nil }, sort: \Poem.updatedAt, order: .reverse) private var poems: [Poem]
    @Query(filter: #Predicate<Notebook> { $0.deletedAt != nil }, sort: \Notebook.createdAt) private var notebooks: [Notebook]
    @State private var confirmEmpty = false
    /// Opens a restored poem (closing the Wastebasket first). Nil where there's nowhere to open it.
    var onOpen: ((Poem) -> Void)? = nil
    @State private var toast: Toast?

    var body: some View {
        List {
            Section {
                Text("Deleted poems and notebooks wait here for 30 days, with every version. Restore puts them back exactly as they were.")
                    .font(.subheadline)
                    .foregroundStyle(Color.lnSecondary)
                    .listRowBackground(Color.clear)
            }
            if poems.isEmpty && notebooks.isEmpty {
                Text("The wastebasket is empty.")
                    .foregroundStyle(Color.lnSecondary)
                    .listRowBackground(Color.lnSurface)
            }
            if !poems.isEmpty {
                Section {
                    ForEach(poems) { p in
                        row(title: p.displayTitle,
                            detail: "\(plural(PoemText.lineCount(p.body), "line")), \(plural(p.versions.count, "version")) · \(left(p.deletedAt))",
                            restore: { restore(p) })
                            // Hold a row to read the poem before restoring it.
                            .contextMenu {
                                Button("Restore") { restore(p) }
                            } preview: {
                                PoemPreview(poem: p)
                            }
                    }
                } header: {
                    Text("Poems").foregroundStyle(Color.lnSecondary)
                }
                .listRowBackground(Color.lnSurface)
            }
            if !notebooks.isEmpty {
                Section {
                    ForEach(notebooks) { nb in
                        row(title: nb.name,
                            detail: "Its poems stayed in All poems · \(left(nb.deletedAt))",
                            restore: { Wastebasket.restore(nb) })
                    }
                } header: {
                    Text("Notebooks").foregroundStyle(Color.lnSecondary)
                }
                .listRowBackground(Color.lnSurface)
            }
            if !poems.isEmpty || !notebooks.isEmpty {
                Section {
                    Button("Empty the wastebasket\u{2026}", role: .destructive) { confirmEmpty = true }
                        .accessibilityIdentifier("emptyWastebasket")
                }
                .listRowBackground(Color.lnSurface)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.lnGround)
        .overlay(alignment: .bottom) {
            if let t = toast {
                ToastView(toast: t) { withAnimation(Motion.quick) { toast = nil } }
                    .padding(.bottom, 8)
                    .transition(.opacity)
                    .id(t.id)
            }
        }
        .animation(Motion.quick, value: toast?.id)
        .navigationTitle("Wastebasket")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Delete everything in the wastebasket?", isPresented: $confirmEmpty, titleVisibility: .visible) {
            Button("Delete for good", role: .destructive) { Wastebasket.emptyNow(in: context) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("These poems and their versions can’t be brought back. Notebooks\u{2019} poems stay in All poems.")
        }
    }

    /// Restoring says so, and offers to open the poem.
    private func restore(_ p: Poem) {
        Wastebasket.restore(p)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        if let onOpen {
            toast = Toast(message: "Restored \u{201C}\(p.displayTitle)\u{201D}", actionTitle: "Open") { onOpen(p) }
        } else {
            toast = Toast(message: "Restored \u{201C}\(p.displayTitle)\u{201D}", actionTitle: "OK") {}
        }
    }

    private func plural(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }

    private func left(_ date: Date?) -> String {
        guard let date else { return "" }
        let d = Wastebasket.daysLeft(deletedAt: date)
        return d == 1 ? "1 day left" : "\(d) days left"
    }

    private func row(title: String, detail: String, restore: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.poem(.headline)).foregroundStyle(Color.lnText)
                Text(detail).font(.footnote).foregroundStyle(Color.lnSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button("Restore", action: restore)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.lnAccent)
                .buttonStyle(TextActionStyle())
                .accessibilityLabel("Restore \(title)")
        }
    }
}

/// A short message at the bottom of the screen with one action, such as Undo. Read aloud by VoiceOver.
struct Toast: Equatable, Identifiable {
    let id = UUID()
    let message: String
    let actionTitle: String
    let action: () -> Void
    static func == (a: Toast, b: Toast) -> Bool { a.id == b.id }
}

struct ToastView: View {
    let toast: Toast
    let dismiss: () -> Void
    @State private var drag: CGFloat = 0

    var body: some View {
        HStack(spacing: 10) {
            Text(toast.message)
                .font(.subheadline)
                .foregroundStyle(Color.lnGround)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(toast.actionTitle) {
                toast.action()
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                dismiss()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.lnText)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(RoundedRectangle(cornerRadius: Radius.control).fill(Color.lnGround))
            .accessibilityIdentifier("toastAction")
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.lnText))
        .padding(.horizontal, Spacing.page)
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Dismiss") { dismiss() }
        .offset(y: max(0, drag))
        .gesture(DragGesture().onChanged { drag = $0.translation.height }
            .onEnded { v in if v.translation.height > 30 { dismiss() } else { withAnimation { drag = 0 } } })
        .onAppear { AccessibilityNotification.Announcement(toast.message).post() }
        .task(id: toast.id) {
            // With VoiceOver on, Undo stays until it's used or dismissed, so it can always be reached.
            if UIAccessibility.isVoiceOverRunning { return }
            try? await Task.sleep(for: .seconds(6))
            dismiss()
        }
    }
}
