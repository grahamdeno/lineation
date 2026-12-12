import SwiftUI
import UIKit

/// The poem full screen with nothing else: no numbers, no editor. Whole, or one line at a time.
struct ReadingView: View {
    let poem: Poem
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("readLineByLine") private var lineByLine = false
    /// How many of the poem's lines (stanza breaks included) are showing in line-by-line mode.
    @State private var shown = 0
    /// The bar fades after a moment so only the poem is left; a tap brings it back.
    @State private var chromeVisible = true
    @State private var chromeTick = 0

    private var lines: [PoemLine] { PoemText.lines(poem.body) }
    private var visible: [PoemLine] {
        lineByLine ? Array(lines.prefix(shown)) : lines
    }
    private var finished: Bool { shown >= lines.count }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                GeometryReader { g in
                    ReadingText(title: poem.displayTitle,
                                subtitle: "First written \(poem.firstWritten.formatted(date: .long, time: .omitted))",
                                lines: visible.map { $0.isStanzaBreak ? "" : $0.text },
                                typeSize: typeSize)
                        .accessibilityIdentifier("readingText")
                        .accessibilityAction(named: "Read with line breaks") { readAloudWithBreaks() }
                        .contentShape(Rectangle())
                        .onTapGesture(coordinateSpace: .local) { point in
                            if !chromeVisible { showChrome(); return }
                            guard lineByLine else { return }
                            // The left third steps back; anywhere else steps on.
                            if point.x < g.size.width / 3 { previous() } else { next() }
                        }
                }

                if lineByLine {
                    HStack(spacing: 12) {
                        if shown > 1 {
                            Button("Previous line") { previous() }
                                .foregroundStyle(Color.lnAccent)
                                .buttonStyle(TextActionStyle())
                        }
                        Button(finished ? "Read again" : "Next line") {
                            if finished { shown = firstStep() } else { next() }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .accessibilityIdentifier("readNext")
                        if !finished {
                            Button("Show the whole poem") { shown = lines.count }
                                .foregroundStyle(Color.lnAccent)
                                .buttonStyle(TextActionStyle())
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .opacity(chromeVisible ? 1 : 0)
                    .allowsHitTesting(chromeVisible)
                }
            }
            .background(Color.lnGround.ignoresSafeArea())
            .toolbar(chromeVisible ? .visible : .hidden, for: .navigationBar)
            .animation(.easeInOut(duration: 0.3), value: chromeVisible)
            .task(id: chromeTick) {
                // VoiceOver users keep the bar, so Close and the reading choice are always reachable.
                guard !UIAccessibility.isVoiceOverRunning else { return }
                try? await Task.sleep(for: .seconds(2))
                chromeVisible = false
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }.accessibilityIdentifier("closeReading")
                }
                ToolbarItem(placement: .principal) {
                    Picker("How to read", selection: $lineByLine) {
                        Text("Whole poem").tag(false)
                        Text("Line by line").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { shown = firstStep() }
            .onChange(of: lineByLine) { shown = firstStep(); showChrome() }
        }
    }

    /// Line by line starts with the first line showing.
    private func firstStep() -> Int { min(1, lines.count) }

    /// Shows the next line, stepping over a stanza break so each step shows words.
    private func next() {
        guard shown < lines.count else { return }
        withAnimation(.easeOut(duration: 0.35)) {
            shown += 1
            while shown < lines.count, lines[shown - 1].isStanzaBreak { shown += 1 }
        }
        if let last = visible.last(where: { !$0.isStanzaBreak }) {
            AccessibilityNotification.Announcement(last.text).post()
        }
    }
}

extension ReadingView {
    private func showChrome() {
        chromeVisible = true
        chromeTick += 1
    }

    /// Steps back one line, skipping over a stanza break.
    private func previous() {
        guard shown > 1 else { return }
        withAnimation(.easeOut(duration: 0.35)) {
            shown -= 1
            while shown > 1, lines[shown - 1].isStanzaBreak { shown -= 1 }
        }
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

/// The poem as set type: the writer's line breaks kept, long lines wrapped with a hanging indent.
struct ReadingText: UIViewRepresentable {
    let title: String
    let subtitle: String
    let lines: [String]
    /// Passed in so the text is set again when the person changes their text size.
    let typeSize: DynamicTypeSize

    func makeUIView(context: Context) -> UITextView {
        let v = UITextView()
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
