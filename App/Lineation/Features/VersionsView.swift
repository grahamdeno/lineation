import SwiftData
import SwiftUI

/// Every saved version of a poem on a timeline, from first draft to now.
struct VersionsView: View {
    @Bindable var poem: Poem
    @Environment(\.modelContext) private var context
    @State private var position: Double = -1
    @State private var confirmRestore = false
    /// Lines put back from an earlier version during this visit, so the button can say it worked.
    @State private var putBack: Set<String> = []
    @State private var playing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var versions: [PoemVersion] { poem.sortedVersions }

    private var index: Int {
        guard !versions.isEmpty else { return 0 }
        let i = position < 0 ? versions.count - 1 : Int(position.rounded())
        return min(max(i, 0), versions.count - 1)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("First written \(poem.firstWritten.formatted(date: .abbreviated, time: .omitted))")
                    .font(.subheadline)
                    .foregroundStyle(Color.lnSecondary)

                if versions.isEmpty {
                    Text("No versions yet. Versions save as you write, and when you leave a poem.")
                        .foregroundStyle(Color.lnSecondary)
                } else {
                    timeline
                    card(for: index)
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: index)
                    actions
                }
            }
            .padding(20)
        }
        .background(Color.lnGround)
        .navigationTitle("Versions")
        .confirmationDialog("Restore version \(index + 1)?", isPresented: $confirmRestore, titleVisibility: .visible) {
            Button("Restore") {
                VersionKeeper.restore(versions[index], into: poem, in: context)
                position = -1
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your current text is saved as a version first, so nothing is lost.")
        }
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 4) {
            if versions.count > 1 {
                Slider(value: Binding(get: { Double(index) }, set: { position = $0 }),
                       in: 0...Double(versions.count - 1), step: 1) {
                    Text("Version")
                } minimumValueLabel: {
                    Text("First").font(.caption).foregroundStyle(Color.lnSecondary)
                } maximumValueLabel: {
                    Text("Now").font(.caption).foregroundStyle(Color.lnSecondary)
                }
                .accessibilityValue("Version \(index + 1) of \(versions.count)")
                .sensoryFeedback(.selection, trigger: index)
                .disabled(playing)
                // A notch per version under the slider; kept versions are marked in plum and taller.
                HStack(spacing: 0) {
                    ForEach(Array(versions.enumerated()), id: \.offset) { i, v in
                        Rectangle()
                            .fill(v.kept ? Color.lnAccent : Color.lnBorder)
                            .frame(width: 2, height: v.kept ? 14 : 8)
                        if i < versions.count - 1 { Spacer(minLength: 0) }
                    }
                }
                .padding(.horizontal, 44)
                .accessibilityHidden(true)
            }
            Text("Version \(index + 1) of \(versions.count)\(index == versions.count - 1 ? " · current" : "")")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.lnText)
        }
    }

    private func card(for i: Int) -> some View {
        let v = versions[i]
        let previous = i > 0 ? versions[i - 1] : nil
        let currentLines = Set(PoemText.lines(poem.body).map(\.text))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(v.savedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.footnote)
                    .foregroundStyle(Color.lnSecondary)
                if v.kept {
                    Text("Kept").font(.footnote.weight(.semibold)).foregroundStyle(Color.lnAccent)
                }
                Spacer()
            }
            if !v.title.isEmpty {
                Text(v.title).font(.poem(.title3, weight: 500)).foregroundStyle(Color.lnText)
            }
            // Every line in reading order: kept lines, added lines marked "+", and removed lines struck through
            // where they used to be. Rows keep their identity from version to version, so Play the drafts shows
            // a poem assembling line by line.
            VStack(alignment: .leading, spacing: 6) {
                ForEach(LineDiff.ops(from: previous.map { LineDiff.lines($0.body) } ?? LineDiff.lines(v.body),
                                     to: LineDiff.lines(v.body))) { op in
                    diffRow(op, isLatest: i == versions.count - 1, currentLines: currentLines)
                        .transition(reduceMotion ? .opacity : .asymmetric(
                            insertion: .opacity.combined(with: .move(edge: .top)),
                            removal: .opacity))
                }
            }
            Text(VersionPolicy.summary(from: previous?.body, oldTitle: previous?.title, to: v.body, newTitle: v.title))
                .font(.footnote)
                .foregroundStyle(Color.lnSecondary)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.lnSurface))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.lnRule))
    }

    @ViewBuilder private func diffRow(_ op: LineDiff.Op, isLatest: Bool, currentLines: Set<String>) -> some View {
        if op.text.isEmpty {
            Spacer().frame(height: 6)
        } else if op.kind == .removed {
            Text(op.text)
                .font(.poem(.body))
                .strikethrough()
                .foregroundStyle(Color.lnSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel("Removed: \(op.text)")
        } else {
            let isNew = op.kind == .added
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if isNew {
                    Text("+").font(.body.weight(.semibold)).foregroundStyle(Color.lnAccent)
                        .accessibilityHidden(true)
                }
                Text(op.text)
                    .font(.poem(.body))
                    .foregroundStyle(Color.lnInk)
                    .padding(.horizontal, isNew ? 3 : 0)
                    .background(isNew ? Color.lnHighlight : Color.clear)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(isNew ? "Added: \(op.text)" : op.text)
                if !isLatest, putBack.contains(op.text) {
                    Text("Back in the poem")
                        .font(.footnote)
                        .foregroundStyle(Color.lnSecondary)
                } else if !isLatest, !currentLines.contains(op.text) {
                    Button("Put back") {
                        poem.body = PoemEditing.putBack(op.text, into: poem.body)
                        putBack.insert(op.text)
                        AccessibilityNotification.Announcement("Back in the poem").post()
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Color.lnAccent)
                    .buttonStyle(TextActionStyle())
                }
            }
        }
    }

    /// Steps from the first version to now, one a second. With Reduce Motion the versions change without a fade.
    private func playDrafts() {
        guard versions.count > 1 else { return }
        playing = true
        Task {
            for i in 0..<versions.count {
                guard playing else { break }
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.45)) { position = Double(i) }
                try? await Task.sleep(for: .seconds(1.4))
            }
            playing = false
            position = -1
        }
    }

    private var actions: some View {
        FlowLayout(spacing: 10) {
            if versions.count > 1 {
                Button(playing ? "Stop" : "Play the drafts") {
                    if playing { playing = false } else { playDrafts() }
                }
                .buttonStyle(PrimaryButtonStyle())
                .fixedSize()
                .accessibilityIdentifier("playDrafts")
            }
            // "Kept" is shown in the card's header; here it's a quiet way back, never a button that does nothing.
            Button(versions[index].kept ? "Remove keep" : "Keep this version") {
                versions[index].kept.toggle()
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
            .buttonStyle(ChipStyle(selected: false))
            if index < versions.count - 1 {
                Button("Restore this version") { confirmRestore = true }
                    .buttonStyle(ChipStyle(selected: false))
            }
        }
    }
}
