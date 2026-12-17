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
    /// "Not now" on the voice card means never again.
    @AppStorage("voiceGuideDismissed") private var guideDismissed = false
    @State private var showGuide = false
    @State private var readyToast: Toast?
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
            .animation(Motion.standard, value: chromeVisible)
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
            .onAppear { current = 0; checkForNewVoice() }
            .onChange(of: lineByLine) { current = 0; showChrome() }
            .onDisappear { voice.stop() }
            // Listening stops when the app is covered, locked or left.
            .onChange(of: scenePhase) {
                if scenePhase != .active { voice.stop() } else { checkForNewVoice() }
            }
            .onReceive(NotificationCenter.default.publisher(for: AVSpeechSynthesizer.availableVoicesDidChangeNotification)) { _ in
                checkForNewVoice()
            }
            // Coming back from the Settings app, also where a presented view misses the scene change.
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                checkForNewVoice()
            }
            .sheet(isPresented: $showGuide) {
                NavigationStack { VoiceGuideView() }
            }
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
        VStack(spacing: 6) {
            // Only the basic voices on this iPhone: after the poem has been heard, one quiet card, once.
            if !lineByLine && voice.heardOnce && !voice.speaking && !guideDismissed && PoemVoice.onlyBasicVoices {
                voiceCard
            }
            if let t = readyToast {
                ToastView(toast: t) { withAnimation(reduceMotion ? nil : Motion.quick) { readyToast = nil } }
                    .id(t.id)
            }
            bottomButtons
        }
    }

    private var voiceCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Poems deserve a better voice.")
                .font(.poem(.title3, weight: 500))
                .foregroundStyle(Color.lnText)
                .fixedSize(horizontal: false, vertical: true)
            Text("Your iPhone has natural voices, free to download.")
                .font(.subheadline)
                .foregroundStyle(Color.lnSecondary)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 22) { showMeButton; notNowButton }
                VStack(alignment: .leading, spacing: 0) { showMeButton; notNowButton }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Radius.card).fill(Color.lnGroundDeep))
        .overlay(RoundedRectangle(cornerRadius: Radius.card).strokeBorder(Color.lnRule))
        .overlay(alignment: .leading) { Rectangle().fill(Color.lnAccent).frame(width: 3).padding(.vertical, 1) }
        .clipShape(RoundedRectangle(cornerRadius: Radius.card))
        .padding(.horizontal, Spacing.page)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("voiceCard")
    }

    private var showMeButton: some View {
        Button("Show me how") { showGuide = true }
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.lnAccent)
            .buttonStyle(TextActionStyle())
            .accessibilityIdentifier("voiceShowMe")
    }

    private var notNowButton: some View {
        Button("Not now") { withAnimation(reduceMotion ? nil : Motion.quick) { guideDismissed = true } }
            .foregroundStyle(Color.lnSecondary)
            .buttonStyle(TextActionStyle())
            .accessibilityIdentifier("voiceNotNow")
    }

    /// Back from the Settings app with a new natural voice: say so, and offer to hear the poem in it.
    private func checkForNewVoice() {
        guard PoemVoice.waitingForBetterVoice, let v = PoemVoice.newBetterVoice() else { return }
        PoemVoice.waitingForBetterVoice = false
        guideDismissed = true
        showGuide = false   // close the directions so the news is seen
        // A basic voice chosen earlier in Settings gives way to the new natural one.
        if let id = UserDefaults.standard.string(forKey: "readingVoice"),
           AVSpeechSynthesisVoice(identifier: id)?.quality == .default {
            UserDefaults.standard.removeObject(forKey: "readingVoice")
        }
        let name = PoemVoice.bestVoice()?.name ?? v.name
        withAnimation(reduceMotion ? nil : Motion.quick) {
            readyToast = Toast(message: "\(name) is ready.", actionTitle: voice.heardOnce ? "Listen again" : "Listen") {
                if lineByLine { lineByLine = false }
                voice.speak(lines)
            }
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private var bottomButtons: some View {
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

    private var fade: Animation? { reduceMotion ? nil : Motion.standard }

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
    @Published private(set) var heardOnce = false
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
        let voice = Self.bestVoice()
        // One utterance per stanza, so the voice carries its sentences across line breaks the way a reader would,
        // instead of closing every line like a sentence. Line ends get a short breath; stanzas a longer pause.
        var stanzas: [[String]] = [[]]
        for line in lines {
            if line.isStanzaBreak { if !(stanzas.last ?? []).isEmpty { stanzas.append([]) } }
            else { stanzas[stanzas.count - 1].append(line.text) }
        }
        var utterances: [AVSpeechUtterance] = []
        for stanza in stanzas where !stanza.isEmpty {
            let u = Self.utterance(for: stanza)
            u.voice = voice
            u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
            u.postUtteranceDelay = 0.8
            utterances.append(u)
        }
        guard !utterances.isEmpty else { return }
        remaining = utterances.count
        speaking = true
        heardOnce = true
        utterances.forEach { synth.speak($0) }
    }

    /// The most natural voice on this iPhone: the one chosen in Settings, else the best Premium or Enhanced
    /// English voice installed, else the system's own voice for the language. All of them run on the phone.
    static func bestVoice() -> AVSpeechSynthesisVoice? {
        // Only a chosen voice that is still fit to read; one since left out falls back to the automatic choice.
        if let id = UserDefaults.standard.string(forKey: "readingVoice"), !id.isEmpty,
           let v = englishVoices().first(where: { $0.identifier == id }) { return v }
        return automaticVoice()
    }

    /// The voice "Best available" means: the best natural voice, else the system's own voice.
    static func automaticVoice() -> AVSpeechSynthesisVoice? {
        let code = AVSpeechSynthesisVoice.currentLanguageCode()
        let region = code.hasPrefix("en") ? code : "en-US"
        let better = englishVoices().filter { $0.quality != .default }
        if let top = better.first {
            return better.first { $0.quality == top.quality && $0.language == region } ?? top
        }
        return AVSpeechSynthesisVoice(language: region) ?? AVSpeechSynthesisVoice(language: "en-US")
    }

    /// English voices fit to read a poem, best first. Left out: the novelty voices, the old Eloquence voices
    /// (Eddy, Flo, Grandma, Reed, Rocko, Sandy, Shelley and the like) and the old Mac voices (Fred, Albert and
    /// the like), which all sound mechanical. What remains are Apple's Siri-style voices, basic and natural.
    static func englishVoices() -> [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices().filter { v in
            fitToRead(identifier: v.identifier, language: v.language, novelty: v.voiceTraits.contains(.isNoveltyVoice))
        }
        .sorted { $0.quality.rawValue != $1.quality.rawValue ? $0.quality.rawValue > $1.quality.rawValue : $0.name < $1.name }
    }

    /// Set when the writer reads the directions; cleared once a natural voice arrives.
    static var waitingForBetterVoice: Bool {
        get { UserDefaults.standard.bool(forKey: "voiceGuideWaiting") }
        set { UserDefaults.standard.set(newValue, forKey: "voiceGuideWaiting") }
    }

    /// The best Premium or Enhanced English voice, if one is on the phone now.
    static func newBetterVoice() -> AVSpeechSynthesisVoice? {
        englishVoices().first { $0.quality != .default }
    }

    /// The Settings page that holds the voices, by the name this version of iOS uses.
    static var spokenPage: String {
        if #available(iOS 26, *) { return "Read & Speak" } else { return "Spoken Content" }
    }


    nonisolated static func fitToRead(identifier: String, language: String, novelty: Bool) -> Bool {
        language.hasPrefix("en") && !novelty && !identifier.contains("eloquence") && !identifier.contains("speech.synthesis")
    }


    /// True when only the basic built-in voices are installed: the app suggests downloading a better one.
    static var onlyBasicVoices: Bool {
        !englishVoices().contains { $0.quality != .default }
    }

    /// A stanza as speech: a short breath at each line end, a little longer where the line ends a sentence.
    /// The poem's words are escaped, so they are only ever read, never taken as markup.
    nonisolated static func ssml(for stanza: [String]) -> String {
        func esc(_ raw: String) -> String {
            // Characters XML can't hold (pasted control characters) are dropped first.
            let t = String(String.UnicodeScalarView(raw.unicodeScalars.filter {
                $0 == "\t" || ($0.value >= 0x20 && $0.value != 0xFFFE && $0.value != 0xFFFF)
            }))
            return t.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
             .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
             .replacingOccurrences(of: "'", with: "&apos;")
        }
        var body = ""
        for (i, line) in stanza.enumerated() {
            body += esc(line.trimmingCharacters(in: .whitespaces))
            if i < stanza.count - 1 {
                let ends = line.trimmingCharacters(in: .whitespaces).last.map { ".!?;:".contains($0) } ?? false
                body += ends ? "<break time=\"450ms\"/> " : "<break time=\"220ms\"/> "
            }
        }
        // With markup the pace comes from the markup: an utterance's rate is ignored for SSML.
        return "<speak><prosody rate=\"92%\">\(body)</prosody></speak>"
    }

    static func utterance(for stanza: [String]) -> AVSpeechUtterance {
        AVSpeechUtterance(ssmlRepresentation: ssml(for: stanza)) ?? AVSpeechUtterance(string: stanza.joined(separator: "\n"))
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
    /// Copy from Reading stays on this iPhone too.
    override func copy(_ sender: Any?) {
        guard let r = selectedTextRange, let t = text(in: r), !t.isEmpty else { return super.copy(sender) }
        UIPasteboard.general.setItems([["public.utf8-plain-text": t]], options: [.localOnly: true])
    }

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


/// How to get a natural voice. An app can't download a voice or open the Voices page, so this gives the path in the
/// words this version of iOS uses, and Lineation notices the new voice when the writer comes back.
struct VoiceGuideView: View {
    @Environment(\.dismiss) private var dismiss

    private var steps: [String] {
        ["Accessibility", PoemVoice.spokenPage, "Voices, then English", "A voice marked Premium"]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("A voice for your poems")
                    .font(.poem(.title, weight: 500))
                    .foregroundStyle(Color.lnText)
                    .accessibilityAddTraits(.isHeader)
                Text("Apple makes natural voices that read on your iPhone. They\u{2019}re free and take about a minute.")
                    .foregroundStyle(Color.lnSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                SectionTitle("In the Settings app").padding(.top, 10)
                VStack(spacing: 0) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text("\(i + 1)").font(.body.weight(.semibold).monospacedDigit()).foregroundStyle(Color.lnAccent)
                            Text(step).foregroundStyle(Color.lnText).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 48)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("Step \(i + 1): \(step)")
                        if i < steps.count - 1 { Divider().padding(.leading, 16) }
                    }
                }
                .background(RoundedRectangle(cornerRadius: Radius.card).fill(Color.lnSurface))
                Text("Ava and Zoe are good places to start. Come back when it\u{2019}s downloaded: Lineation will notice, and use it.")
                    .font(.subheadline)
                    .foregroundStyle(Color.lnSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Every voice reads on this iPhone. Nothing is sent anywhere.")
                    .font(.footnote)
                    .foregroundStyle(Color.lnSecondary)
            }
            .padding(Spacing.page)
        }
        .background(Color.lnGround.ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        .onAppear { if PoemVoice.onlyBasicVoices { PoemVoice.waitingForBetterVoice = true } }
        .accessibilityIdentifier("voiceGuide")
    }
}


/// Choose the voice Listen reads with, hearing each one first. Tap a voice to hear a line in it and to choose it.
struct VoicePickerView: View {
    @AppStorage("readingVoice") private var readingVoice = ""
    @State private var voices: [AVSpeechSynthesisVoice] = []
    @State private var playing: String?
    @StateObject private var sampler = VoiceSampler()

    private var natural: [AVSpeechSynthesisVoice] { voices.filter { $0.quality != .default } }
    private var basic: [AVSpeechSynthesisVoice] { voices.filter { $0.quality == .default } }

    var body: some View {
        List {
            Section {
                row(id: "", title: "Best available",
                    detail: PoemVoice.automaticVoice().map { "Now \($0.name)" } ?? "")
            } footer: {
                Text("Tap a voice to hear it. The one with the check reads your poems.")
            }
            if !natural.isEmpty {
                Section("Natural voices") {
                    ForEach(natural, id: \.identifier) { v in voiceRow(v) }
                }
            }
            Section {
                ForEach(basic, id: \.identifier) { v in voiceRow(v) }
                NavigationLink("Get a better voice") { VoiceGuideView() }
            } header: {
                Text("Basic voices")
            } footer: {
                Text(natural.isEmpty ? "Natural voices sound far more like a person reading. They\u{2019}re free in the Settings app."
                                     : "Every voice reads on this iPhone. Nothing is sent anywhere.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.lnGround)
        .navigationTitle("Reading voice")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { voices = PoemVoice.englishVoices() }
        .onDisappear { sampler.stop() }
        .onReceive(NotificationCenter.default.publisher(for: AVSpeechSynthesizer.availableVoicesDidChangeNotification)) { _ in
            voices = PoemVoice.englishVoices()
        }
    }

    private func voiceRow(_ v: AVSpeechSynthesisVoice) -> some View {
        let regionCode = Locale(identifier: v.language).region?.identifier ?? ""
        let region = Locale.current.localizedString(forRegionCode: regionCode) ?? v.language
        let quality = v.quality == .premium ? "Premium" : v.quality == .enhanced ? "Enhanced" : ""
        return row(id: v.identifier, title: v.name, detail: [region, quality].filter { !$0.isEmpty }.joined(separator: " \u{00B7} "))
    }

    private func row(id: String, title: String, detail: String) -> some View {
        Button {
            readingVoice = id
            if sampler.speaking && playing == id { sampler.stop(); return }
            sampler.play(voice: id.isEmpty ? PoemVoice.automaticVoice() : AVSpeechSynthesisVoice(identifier: id))
            playing = id
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(Color.lnText)
                    if !detail.isEmpty { Text(detail).font(.footnote).foregroundStyle(Color.lnSecondary) }
                }
                Spacer(minLength: 8)
                if sampler.speaking && playing == id {
                    Image(systemName: "speaker.wave.2.fill").foregroundStyle(Color.lnAccent).accessibilityHidden(true)
                }
                if readingVoice == id {
                    Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(Color.lnAccent)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(readingVoice == id ? .isSelected : [])
        .accessibilityHint("Plays a line in this voice and chooses it")
    }
}

/// Plays one short public-domain line in a given voice, for choosing a voice.
@MainActor
final class VoiceSampler: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var speaking = false
    private let synth = AVSpeechSynthesizer()
    /// Wordsworth, 1807: public domain everywhere.
    static let sample = ["I wandered lonely as a cloud", "That floats on high o\u{2019}er vales and hills,"]

    func play(voice: AVSpeechSynthesisVoice?) {
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }   // no deactivate between two samples
        synth.delegate = self
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        let u = PoemVoice.utterance(for: Self.sample)
        u.voice = voice
        speaking = true
        synth.speak(u)
    }

    func stop() {
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        guard speaking else { return }
        speaking = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func ended() {
        // A callback from a sample that was replaced arrives while the next one is speaking: ignore it.
        guard speaking, !synth.isSpeaking else { return }
        speaking = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.ended() }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.ended() }
    }
}
