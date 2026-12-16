import AVFoundation
import SwiftUI
import UIKit

/// The poem full screen with nothing else: no numbers, no editor. Whole, or one line at a time.
struct ReadingView: View {
    let poem: Poem
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("readLineByLine") private var lineByLine = false
    /// Which line (among the lines with words) is showing in line-by-line mode.
    @State private var current = 0
    /// The bar fades after a moment so only the poem is left; a tap brings it back.
    @State private var chromeVisible = true
    @State private var chromeTick = 0
    @StateObject private var voice = PoemVoice()
    @Environment(\.scenePhase) private var scenePhase

    private var lines: [PoemLine] { PoemText.lines(poem.body) }
    /// The lines with words, in order: line by line steps through these.
    private var wordLines: [String] { lines.filter { !$0.isStanzaBreak }.map(\.text) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if lineByLine { lineByLineView } else { wholeView }
                bottomBar
            }
            .background(Color.lnGround.ignoresSafeArea())
            .toolbar(chromeVisible ? .visible : .hidden, for: .navigationBar)
            .animation(.easeInOut(duration: 0.3), value: chromeVisible)
            .task(id: chromeTick) {
                // VoiceOver users keep the bar, so Close and the reading choice are always reachable.
                guard !UIAccessibility.isVoiceOverRunning, !UserDefaults.standard.bool(forKey: "LNKeepChrome") else { return }
                try? await Task.sleep(for: .seconds(2))
                if !voice.speaking { chromeVisible = false }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { voice.stop(); dismiss() }.accessibilityIdentifier("closeReading")
                }
                // One word switches the way of reading: it names the other mode.
                ToolbarItem(placement: .primaryAction) {
                    Button(lineByLine ? "Whole poem" : "Line by line") {
                        voice.stop()
                        lineByLine.toggle()
                    }
                    .accessibilityIdentifier("readingMode")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { current = 0 }
            .onChange(of: lineByLine) { current = 0; showChrome() }
            .onDisappear { voice.stop() }
            // Listening stops when the app is covered, locked or left.
            .onChange(of: scenePhase) { if scenePhase != .active { voice.stop() } }
        }
    }

    private var wholeView: some View {
        ReadingText(title: poem.displayTitle,
                    subtitle: "First written \(poem.firstWritten.formatted(date: .long, time: .omitted))",
                    lines: lines.map { $0.isStanzaBreak ? "" : $0.text },
                    typeSize: typeSize)
            .accessibilityIdentifier("readingText")
            .accessibilityAction(named: "Read with line breaks") { readAloudWithBreaks() }
            .contentShape(Rectangle())
            .onTapGesture { if !chromeVisible { showChrome() } }
    }

    /// One line at a time, large and centered, with the next line faint below it.
    private var lineByLineView: some View {
        GeometryReader { g in
            VStack(spacing: 28) {
                Spacer()
                Text("Line \(min(current + 1, wordLines.count)) of \(wordLines.count)")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.lnSecondary)
                Text(wordLines[safe: current] ?? "")
                    .font(.poem(.title2))
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(Color.lnInk)
                    .multilineTextAlignment(.center)
                    .id(current)
                    .transition(.opacity)
                    .accessibilityIdentifier("readingLine")
                if let next = wordLines[safe: current + 1] {
                    Text(next)
                        .font(.poem(.body))
                        .foregroundStyle(Color.lnInk.opacity(0.28))
                        .multilineTextAlignment(.center)
                        .accessibilityHidden(true)
                }
                Spacer()
                Spacer()
            }
            .padding(.horizontal, 36)
            .frame(width: g.size.width, height: g.size.height)
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { point in
                if !chromeVisible { showChrome(); return }
                // The left third steps back; anywhere else steps on.
                if point.x < g.size.width / 3 { previous() } else { next() }
            }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if lineByLine {
                Button("Back") { previous() }
                    .buttonStyle(ChipStyle(selected: false))
                    .disabled(current == 0)
                    .accessibilityIdentifier("readBack")
                Button(current >= wordLines.count - 1 ? "Read again" : "Next line") {
                    if current >= wordLines.count - 1 { withAnimation(fade) { current = 0 } } else { next() }
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("readNext")
            } else {
                Spacer()
                // Listen: the poem read aloud by this iPhone's own voice, pausing at line and stanza breaks.
                Button {
                    if voice.speaking { voice.stop() } else { voice.speak(lines) }
                    showChrome()
                } label: {
                    Label(voice.speaking ? "Stop" : "Listen", systemImage: voice.speaking ? "stop.fill" : "play.fill")
                        .labelStyle(.titleAndIcon)
                }
                .buttonStyle(ChipStyle(selected: false))
                .accessibilityIdentifier("listen")
                .accessibilityHint("Reads the poem aloud on this iPhone, pausing at each line")
                Spacer()
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    private var fade: Animation? { reduceMotion ? nil : .easeOut(duration: 0.35) }

    private func next() {
        guard current < wordLines.count - 1 else { return }
        withAnimation(fade) { current += 1 }
        AccessibilityNotification.Announcement(wordLines[current]).post()
    }
}

extension ReadingView {
    private func showChrome() {
        chromeVisible = true
        chromeTick += 1
    }

    private func previous() {
        guard current > 0 else { return }
        withAnimation(fade) { current -= 1 }
    }

    /// VoiceOver: reads the poem a line at a time, pausing at each line break and longer at a stanza break,
    /// so a listener hears the lineation.
    private func readAloudWithBreaks() {
        Task { @MainActor in
            for line in lines {
                if line.isStanzaBreak {
                    try? await Task.sleep(for: .milliseconds(900))
                    continue
                }
                UIAccessibility.post(notification: .announcement, argument: line.text)
                let speaking = Double(line.text.count) * 0.065 + 0.7
                try? await Task.sleep(for: .seconds(speaking))
            }
        }
    }
}

/// Reads a poem aloud with the on-device voice: a short pause at each line break, a longer one between stanzas.
/// Nothing leaves the iPhone.
@MainActor
final class PoemVoice: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var speaking = false
    private let synth = AVSpeechSynthesizer()
    private var remaining = 0
    /// Which reading the delegate's callbacks belong to; callbacks from a stopped reading are ignored.
    private var run = 0

    func speak(_ lines: [PoemLine]) {
        stop()
        synth.delegate = self
        // Spoken audio plays even with the ring switch on silent, and lowers other audio while it reads.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        run += 1
        let voice = AVSpeechSynthesisVoice(language: Locale.current.language.languageCode?.identifier == "en"
                                           ? Locale.current.identifier.replacingOccurrences(of: "_", with: "-") : "en-US")
            ?? AVSpeechSynthesisVoice(language: "en-US")
        var utterances: [AVSpeechUtterance] = []
        for (i, line) in lines.enumerated() where !line.isStanzaBreak {
            let u = AVSpeechUtterance(string: line.text)
            u.voice = voice
            u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
            let nextIsBreak = lines[safe: i + 1]?.isStanzaBreak ?? false
            u.postUtteranceDelay = nextIsBreak ? 0.9 : 0.35
            utterances.append(u)
        }
        guard !utterances.isEmpty else { return }
        remaining = utterances.count
        speaking = true
        utterances.forEach { synth.speak($0) }
    }

    func stop() {
        run += 1
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        let wasSpeaking = speaking
        remaining = 0
        speaking = false
        if wasSpeaking { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            guard self.speaking else { return }
            self.remaining -= 1
            if self.remaining <= 0 {
                self.speaking = false
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
    }
}

/// The poem as set type: the writer's line breaks kept, long lines wrapped with a hanging indent.
struct ReadingText: UIViewRepresentable {
    let title: String
    let subtitle: String
    let lines: [String]
    /// Passed in so the text is set again when the person changes their text size.
    let typeSize: DynamicTypeSize

    func makeUIView(context: Context) -> UITextView {
        let v = CenteringTextView()
        v.isEditable = false
        v.isSelectable = true
        v.backgroundColor = .clear
        v.textContainerInset = UIEdgeInsets(top: 28, left: 24, bottom: 40, right: 24)
        v.alwaysBounceVertical = true
        v.adjustsFontForContentSizeCategory = true
        return v
    }

    func updateUIView(_ v: UITextView, context: Context) {
        v.attributedText = Self.attributed(title: title, subtitle: subtitle, lines: lines)
    }

    static func attributed(title: String, subtitle: String, lines: [String],
                           ornament: StanzaOrnament = .current) -> NSAttributedString {
        let out = NSMutableAttributedString()
        let titleFont = Theme.poemFont(.title1, weight: .medium)
        let titlePara = NSMutableParagraphStyle()
        titlePara.paragraphSpacing = 4
        out.append(NSAttributedString(string: title + "\n", attributes: [
            .font: titleFont, .foregroundColor: Theme.text, .paragraphStyle: titlePara]))
        let subPara = NSMutableParagraphStyle()
        subPara.paragraphSpacing = 24
        out.append(NSAttributedString(string: subtitle + "\n", attributes: [
            .font: UIFont.preferredFont(forTextStyle: .footnote), .foregroundColor: Theme.textSecondary,
            .paragraphStyle: subPara]))
        let font = Theme.poemFont(.title3)
        let para = NSMutableParagraphStyle()
        para.headIndent = min(font.pointSize * 1.2, 32)
        para.lineSpacing = 6
        para.paragraphSpacing = 8
        let centered = NSMutableParagraphStyle()
        centered.setParagraphStyle(para)
        centered.alignment = .center
        centered.headIndent = 0
        let mark = ornament.glyph
        for (i, line) in lines.enumerated() {
            let isBreak = line.trimmingCharacters(in: .whitespaces).isEmpty
            let text = (isBreak ? (mark ?? "") : line) + (i < lines.count - 1 ? "\n" : "")
            out.append(NSAttributedString(string: text, attributes: [
                .font: font,
                .foregroundColor: isBreak ? Theme.textSecondary : Theme.poemInk,
                .paragraphStyle: isBreak && mark != nil ? centered : para]))
        }
        return out
    }
}

/// A short poem sits a little above the middle, as on a pressed page; a long one starts at the top and scrolls.
final class CenteringTextView: UITextView {
    override func layoutSubviews() {
        super.layoutSubviews()
        let content = contentSize.height
        let room = bounds.height - safeAreaInsets.top - safeAreaInsets.bottom
        let top = content < room ? max(0, (room - content) * 0.4) : 0
        if abs(contentInset.top - top) > 1 {
            contentInset.top = top
            if content < room { contentOffset.y = -adjustedContentInset.top }
        }
    }
}
