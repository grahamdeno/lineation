import SwiftData
import SwiftUI

/// Every saved version of a poem on a timeline, from first draft to now.
struct VersionsView: View {
    @Bindable var poem: Poem
    @Environment(\.modelContext) private var context
    @State private var position: Double = -1
    @State private var toast: Toast?
    @State private var comparing: PoemVersion?
    /// Lines put back from an earlier version during this visit, so the button can say it worked.
    @State private var putBack: Set<String> = []
    @State private var playing = false
    /// Paused mid-play: a tap on the card goes on from here.
    @State private var paused = false
    @State private var playTask: Task<Void, Never>?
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
                        .animation(reduceMotion ? nil : Motion.standard, value: index)
                        // While the drafts play, a tap on the card pauses; another goes on.
                        .onTapGesture { togglePause() }
                        .accessibilityAction(named: playing ? "Pause" : paused ? "Play on" : "Play the drafts") {
                            if playing || paused { togglePause() } else { playDrafts() }
                        }
                    if playing || paused {
                        Text(playing ? "A light tap at each version. Tap the card to pause." : "Tap the card to go on.")
                            .font(.footnote)
                            .foregroundStyle(Color.lnSecondary)
                    }
                    actions
                }
            }
            .padding(20)
        }
        .onDisappear { stopPlaying() }
        .background(Color.lnGround)
        .navigationTitle("Versions")
        .overlay(alignment: .bottom) {
            if let t = toast {
                ToastView(toast: t) { withAnimation(Motion.quick) { toast = nil } }
                    .padding(.bottom, 8)
                    .transition(.opacity)
                    .id(t.id)
            }
        }
        .animation(Motion.quick, value: toast?.id)
        .sheet(item: $comparing) { v in CompareView(older: v, poem: poem) }
    }

    /// Restore needs no confirmation: the current text is saved as a version first, and Undo puts it back.
    private func restore() {
        let number = index + 1
        let before = (title: poem.title, body: poem.body)
        stopPlaying()
        VersionKeeper.restore(versions[index], into: poem, in: context)
        position = -1
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        toast = Toast(message: "Restored version \(number)", actionTitle: "Undo") {
            poem.title = before.title
            poem.body = before.body
            // Saved after the restored version, so the list ends on what the writer now has.
            let at = max(Date.now, (poem.latestVersion?.savedAt ?? .now).addingTimeInterval(1))
            poem.updatedAt = at
            VersionKeeper.save(poem, in: context, force: true, now: at)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 4) {
            if versions.count > 1 {
                Slider(value: Binding(get: { Double(index) }, set: { stopPlaying(); position = $0 }),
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
            Text("Version \(index + 1) of \(versions.count)" + (playing ? " \u{00B7} playing" : paused ? " \u{00B7} paused"
                 : index == versions.count - 1 ? " \u{00B7} current" : ""))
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
                Spacer()
                // Keep is a word in the card's own header: plum when kept.
                // Plum, with a mark, so it reads as something to tap (the journey walk found it read as a label).
                Button {
                    v.kept.toggle()
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                } label: {
                    Label(v.kept ? "Kept" : "Keep", systemImage: v.kept ? "checkmark" : "bookmark")
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.lnAccent)
                .buttonStyle(TextActionStyle())
                .accessibilityLabel(v.kept ? "Kept. Tap to stop keeping this version" : "Keep this version")
                .accessibilityIdentifier("keepVersion")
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
            HangingText(lines: [.init(text: op.text, removed: true)])
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            let isNew = op.kind == .added
            HStack(alignment: .top, spacing: 6) {
                if isNew {
                    Text("+").font(.body.weight(.semibold)).foregroundStyle(Color.lnAccent)
                        .padding(.top, 1)
                        .accessibilityHidden(true)
                }
                HangingText(lines: [.init(text: op.text, added: isNew)])
                    .frame(maxWidth: .infinity, alignment: .leading)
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
    private func playDrafts(from start: Int = 0) {
        guard versions.count > 1 else { return }
        playTask?.cancel()
        playing = true
        paused = false
        playTask = Task { @MainActor in
            for i in start..<versions.count {
                if Task.isCancelled { return }
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.45)) { position = Double(i) }
                // A light tick at each version.
                UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.6)
                try? await Task.sleep(for: .seconds(1.4))
            }
            if Task.isCancelled { return }
            playing = false
            position = -1
        }
    }

    /// Pause where it is, or go on from the next version.
    private func togglePause() {
        if playing {
            playTask?.cancel(); playing = false; paused = true
        } else if paused {
            playDrafts(from: min(index + 1, versions.count - 1))
        }
    }

    private func stopPlaying() {
        playTask?.cancel(); playing = false; paused = false
    }

    private var actions: some View {
        FlowLayout(spacing: 10) {
            if versions.count > 1 {
                Button(playing || paused ? "Stop" : "Play the drafts") {
                    if playing || paused { stopPlaying(); position = -1 } else { playDrafts() }
                }
                .buttonStyle(PrimaryButtonStyle())
                .fixedSize()
                .accessibilityIdentifier("playDrafts")
            }
            if index < versions.count - 1 {
                Button("Restore this version") { restore() }
                    .buttonStyle(ChipStyle(selected: false))
                    .accessibilityIdentifier("restoreVersion")
                Button("Compare with now") { comparing = versions[index] }
                    .buttonStyle(ChipStyle(selected: false))
                    .accessibilityIdentifier("compareVersion")
            }
        }
    }
}

/// One stanza from an earlier version beside the same stanza now. "Use this" puts the earlier stanza back,
/// after saving the current text as a version, with Undo.
struct CompareView: View {
    let older: PoemVersion
    @Bindable var poem: Poem
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var toast: Toast?
    /// Stanzas the writer chose to keep as they are now.
    @State private var keptNow: Set<Int> = []

    private func keepNow(_ i: Int) {
        keptNow.insert(i)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        let open = pairs.indices.filter { pairs[$0].then != pairs[$0].now && !keptNow.contains($0) }
        // Not while an Undo is still on offer.
        if open.isEmpty && toast == nil { dismiss() }
    }

    /// "Version 2": the older version's place in the poem's history.
    private var versionLabel: String {
        let all = poem.sortedVersions
        return all.firstIndex(where: { $0.id == older.id }).map { "Version \($0 + 1)" } ?? "Earlier"
    }

    private var pairs: [(then: [String], now: [String])] {
        let a = StanzaSwap.stanzas(older.body), b = StanzaSwap.stanzas(poem.body)
        return (0..<max(a.count, b.count)).map { (a[safe: $0] ?? [], b[safe: $0] ?? []) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(Array(pairs.enumerated()), id: \.offset) { i, pair in
                        VStack(alignment: .leading, spacing: 8) {
                            SectionTitle("Stanza \(i + 1)")
                            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10))
                                                                      : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
                            layout {
                                let decided = pair.then == pair.now || keptNow.contains(i)
                                side(versionLabel, pair.then, current: false,
                                     action: decided ? nil : { use(pair.then, at: i) })
                                // Keep now: this stanza stays; when every stanza is settled, Compare closes.
                                side("Now", pair.now, current: true, action: decided ? nil : { keepNow(i) })
                            }
                        }
                    }
                    Text("Pick a stanza, then any earlier version. \u{201C}Use this\u{201D} restores just that stanza, with Undo.")
                        .font(.footnote)
                        .foregroundStyle(Color.lnSecondary)
                }
                .padding(Spacing.page)
            }
            .background(Color.lnGround)
            .overlay(alignment: .bottom) {
                if let t = toast {
                    ToastView(toast: t) { withAnimation(Motion.quick) { toast = nil } }
                        .padding(.bottom, 8)
                        .id(t.id)
                }
            }
            .navigationTitle("Compare")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func side(_ label: String, _ lines: [String], current: Bool, action: (() -> Void)?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).font(.footnote.weight(.semibold)).foregroundStyle(current ? Color.lnAccent : Color.lnSecondary)
            if lines.isEmpty {
                Text("No stanza here").font(.poem(.callout, italic: true)).foregroundStyle(Color.lnSecondary)
            } else {
                HangingText(lines, style: .callout)
            }
            if let action, !lines.isEmpty {
                Button(current ? "Keep now" : "Use this", action: action)
                    .buttonStyle(ChipStyle(selected: false))
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(current ? "Keep the stanza as it is now" : "Use this stanza from \(versionLabel)")
                    .accessibilityHint(current ? "Leaves this stanza as it is" : "Replaces the poem's stanza in the same place")
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Radius.card).fill(Color.lnSurface))
        .overlay(RoundedRectangle(cornerRadius: Radius.card).strokeBorder(current ? Color.lnAccent : Color.lnRule))
    }

    private func use(_ stanza: [String], at index: Int) {
        let before = poem.body
        VersionKeeper.save(poem, in: context, force: true)
        poem.body = StanzaSwap.replace(in: poem.body, stanza: index, with: stanza)
        poem.updatedAt = .now
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        toast = Toast(message: "Stanza \(index + 1) put back", actionTitle: "Undo") {
            poem.body = before
            poem.updatedAt = .now
        }
    }
}
