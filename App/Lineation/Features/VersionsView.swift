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
                        .id(index)
                        .transition(reduceMotion ? .identity : .opacity)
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
        let change = VersionPolicy.change(from: previous?.body, to: v.body)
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
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(PoemText.lines(v.body).enumerated()), id: \.offset) { _, line in
                    if line.isStanzaBreak {
                        Spacer().frame(height: 6)
                    } else {
                        let isNew = previous != nil && change.added.contains(line.text)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            if isNew {
                                Text("+").font(.body.weight(.semibold)).foregroundStyle(Color.lnAccent)
                                    .accessibilityHidden(true)
                            }
                            Text(line.text)
                                .font(.poem(.body))
                                .foregroundStyle(Color.lnInk)
                                .padding(.horizontal, isNew ? 3 : 0)
                                .background(isNew ? Color.lnHighlight : Color.clear)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityLabel(isNew ? "Added: \(line.text)" : line.text)
                            if i < versions.count - 1, putBack.contains(line.text) {
                                Text("Back in the poem")
                                    .font(.footnote)
                                    .foregroundStyle(Color.lnSecondary)
                            } else if i < versions.count - 1, !currentLines.contains(line.text) {
                                Button("Put back") {
                                    poem.body = PoemEditing.putBack(line.text, into: poem.body)
                                    putBack.insert(line.text)
                                    AccessibilityNotification.Announcement("Back in the poem").post()
                                }
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(Color.lnAccent)
                                .buttonStyle(TextActionStyle())
                            }
                        }
                    }
                }
            }
            if !change.removed.isEmpty, previous != nil {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(change.removed, id: \.self) { line in
                        Text(line)
                            .font(.poem(.callout))
                            .strikethrough()
                            .foregroundStyle(Color.lnSecondary)
                            .accessibilityLabel("Removed: \(line)")
                    }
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

    /// Steps from the first version to now, one a second. With Reduce Motion the versions change without a fade.
    private func playDrafts() {
        guard versions.count > 1 else { return }
        playing = true
        Task {
            for i in 0..<versions.count {
                guard playing else { break }
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) { position = Double(i) }
                try? await Task.sleep(for: .seconds(1))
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
