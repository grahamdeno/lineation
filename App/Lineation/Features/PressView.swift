import SwiftUI
import UIKit

/// Typesets a poem into a Story image, a square image or a PDF page, and shares it.
struct PressView: View {
    let request: PressRequest
    let poem: Poem
    @State private var useSelection: Bool
    @EnvironmentObject private var unlock: UnlockStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("writerName") private var writerName = ""
    @AppStorage("pressStyle") private var styleRaw = ""
    @AppStorage("pressFormat") private var formatRaw = PressFormat.story.rawValue
    /// "Text" shares the poem as plain words instead of a page.
    @State private var asText = false
    @State private var textShare: TextShare?
    @AppStorage("pressShowDate") private var showDate = true
    @AppStorage("pressShowCredit") private var showCredit = true
    @AppStorage("pressFont") private var fontRaw = PressFont.newsreader.rawValue
    @State private var shareItem: ShareItem?
    @State private var showUnlock = false
    @State private var errorText: String?
    /// The format the writer last used, when the Press opened on PDF page because the poem didn't fit it.
    /// Put back on close unless the writer picks a format themselves.
    @State private var openedOnPDFFrom: String?
    /// How far the page has been pressed, 0 to 1.
    @State private var pull: CGFloat = 0
    @State private var landed = 0
    @State private var zoomed = false
    /// While the writer holds the page down: it settles, the ink deepens, and the taps get firmer.
    @State private var holding = false
    @State private var morePapers = false
    @State private var holdTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var copied = 0
    @FocusState private var nameFocused: Bool
    /// The caption under the page shows until the writer has pressed once.
    @AppStorage("pressedOnce") private var pressedOnce = false

    init(request: PressRequest, poem: Poem) {
        self.request = request
        self.poem = poem
        _useSelection = State(initialValue: request.selection != nil)
    }

    private var content: CardContent {
        if useSelection, let s = request.selection { return s }
        return request.whole
    }

    /// The writer's last paper; at first, Plum, the house paper, which is free.
    private var style: PressStyle { PressStyle(rawValue: styleRaw) ?? .plum }
    private var format: PressFormat { PressFormat(rawValue: formatRaw) ?? .story }
    private var options: PressOptions {
        // One field decides the name: empty means no name on the page.
        PressOptions(showName: !writerName.trimmingCharacters(in: .whitespaces).isEmpty && !poem.isExample,
                     showDate: showDate && !poem.isExample,
                     showCredit: showCredit, name: writerName, font: pressFont, ornament: StanzaOrnament.current)
    }
    private var pressFont: PressFont { PressFont(rawValue: fontRaw) ?? .newsreader }
    /// Plain text is never paid for: only a page on an unlock paper or typeface is locked.
    private var locked: Bool { (style.needsUnlock || pressFont.needsUnlock) && !unlock.isUnlocked && !asText }
    private var fits: Bool { asText || layout.fits }
    private var layout: PressCard.Layout { PressCard.layout(content, format: format, options: options) }

    private var needsName: Bool { false }

    var body: some View {
        NavigationStack {
            pressEvents(pressScreen)
        }
    }

    /// Split from the body so the compiler can check each part in reasonable time.
    private var pressScreen: some View {
            ScrollView {
                VStack(spacing: 22) {
                    if request.selection != nil {
                        Picker("What to press", selection: $useSelection) {
                            Text("Selected lines").tag(true)
                            Text("Whole poem").tag(false)
                        }
                        .pickerStyle(.segmented)
                    }

                    // The page is the largest, calmest thing here. Hold it to press; swipe it to change paper.
                    if asText {
                        // Plain text: the words as they'll be shared, line breaks kept.
                        Text(plainText)
                            .font(.poem(.body))
                            .foregroundStyle(Color.lnInk)
                            .padding(20)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: Radius.card).fill(Color.lnSurface))
                            .accessibilityIdentifier("pressTextPreview")
                    } else {
                    HStack {
                        Spacer(minLength: 0)
                        pressablePage
                        Spacer(minLength: 0)
                    }
                    paperName
                    }
                    if !asText && canPress && (holding || !pressedOnce) {
                        Text(holding ? "Keep holding\u{2026}" : "Hold the page to press it")
                            .font(.footnote)
                            .foregroundStyle(Color.lnSecondary)
                            .multilineTextAlignment(.center)
                    }
                    if !asText { styleStrip }
                    if needsName && !poem.isExample {
                        Button("Add your name to the page") { nameFocused = true }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.lnAccent)
                            .buttonStyle(TextActionStyle())
                    }

                    if format.isPDF {
                        let pages = PressCard.pdfLayout(content, options: options).pages.count
                        if pages > 1 {
                            Text("\(pages) pages. The preview shows the first; stanzas stay together where they fit.")
                                .font(.footnote)
                                .foregroundStyle(Color.lnSecondary)
                                .multilineTextAlignment(.center)
                        }
                    }

                    chooser("Format", PressFormat.allCases.map { ($0.rawValue, $0.title) } + [("text", "Text")],
                            selection: Binding(get: { asText ? "text" : formatRaw },
                                               set: { v in
                                                   if v == "text" { asText = true } else { asText = false; formatRaw = v }
                                               }))
                    if asText {
                        Text("Shares the poem as plain text, line breaks kept.")
                            .font(.footnote)
                            .foregroundStyle(Color.lnSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if openedOnPDFFrom != nil && format.isPDF {
                        Text("This poem is longer than one image, so the Press opened on PDF page.")
                            .font(.footnote)
                            .foregroundStyle(Color.lnSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if !fits {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Too long for one image. Use PDF page, or select lines first.",
                                  systemImage: "exclamationmark.circle")
                                .font(.footnote)
                                .foregroundStyle(Color.lnText)
                            Button("Use PDF page") { formatRaw = PressFormat.pdfPage.rawValue }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.lnAccent)
                                .buttonStyle(TextActionStyle())
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.lnSurface))
                    }

                    chooser("Typeface", PressFont.allCases.map { ($0.rawValue, $0.title) }, selection: $fontRaw)
                    if !unlock.isUnlocked {
                        Text("Caslon, Typewriter and Sans are part of the unlock.")
                            .font(.footnote)
                            .foregroundStyle(Color.lnSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if poem.isExample {
                        Text("The example poem is pressed without a name or date.")
                            .font(.footnote)
                            .foregroundStyle(Color.lnSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    detailsWithNote

                    if unlock.isTestBuild && !unlock.purchased {
                        Text("All papers are unlocked in this development build.")
                            .font(.footnote)
                            .foregroundStyle(Color.lnSecondary)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.lnGroundDeep.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                // At the largest text sizes Copy and Share stack, so "Share" never breaks across rows.
                let bar = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
                bar {
                    if !locked {
                        Button { copyPage() } label: {
                            Text(copied > 0 ? "Copied" : "Copy")
                                .font(.headline)
                                .foregroundStyle(Color.lnText)
                                .padding(.horizontal, 18)
                                .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil, minHeight: 48)
                                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.lnBorder))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                            .disabled(!fits || holding)
                            .opacity(holding ? 0.45 : 1)
                            .accessibilityIdentifier("pressCopy")
                            .sensoryFeedback(.success, trigger: copied)
                    }
                    Button {
                        if locked { showUnlock = true } else { share() }
                    } label: {
                        if locked { Text("Unlock all papers") } else { Label("Share", systemImage: "square.and.arrow.up") }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled((!locked && !fits) || holding)
                    .opacity((!locked && !fits) || holding ? 0.45 : 1)
                    .accessibilityHint(!locked && !fits ? "The poem doesn’t fit this format. Choose PDF page or press fewer lines." : "")
                    .accessibilityIdentifier("pressShare")
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(Color.lnGroundDeep)
            }
            .navigationTitle("Press")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }.accessibilityIdentifier("closePress")
                }
            }
    }

    private func pressEvents(_ content: some View) -> some View {
        content
            .sheet(item: $textShare) { t in ShareSheet(items: [t.text]) }
            .sheet(item: $shareItem, onDismiss: { NotebookExport.clearShared() }) { item in
                // A poem counts as pressed only once it's actually shared or saved.
                ShareSheet(items: [item.url]) { completed in if completed { markPressed() } }
            }
            .fullScreenCover(isPresented: $zoomed) {
                PageZoomView(image: PressCard.image(self.content, style: style, format: format, options: options, scale: 3),
                             title: "\(style.title) \(format.title.lowercased())")
            }
            .onAppear {
                if !format.isPDF && !layout.fits {
                    openedOnPDFFrom = formatRaw
                    formatRaw = PressFormat.pdfPage.rawValue
                }
            }
            .onChange(of: formatRaw) { old, new in
                if openedOnPDFFrom != nil && old == PressFormat.pdfPage.rawValue && new != old { openedOnPDFFrom = nil }
            }
            .onDisappear {
                if let previous = openedOnPDFFrom { formatRaw = previous }
            }
            .sheet(isPresented: $showUnlock) { UnlockView(sample: self.content).presentationDetents([.large]) }
            .alert("Couldn’t make the file", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(errorText ?? "") }
    }

    private var canPress: Bool { !locked && fits }

    /// The page itself is the press: hold it down and it settles and inks; let go early and it lifts back.
    /// A tap shows it full size. VoiceOver gets both as named actions.
    private var pressablePage: some View {
        inkedPreview
            .scaleEffect(holding && !reduceMotion ? 0.97 : 1)
            .shadow(color: .black.opacity(holding ? 0.08 : 0), radius: 2, y: 1)
            .animation(Motion.quick, value: holding)
            .contentShape(Rectangle())
            .onTapGesture { zoomed = true }
            .onLongPressGesture(minimumDuration: 1.2, maximumDistance: 30) {
                holdTask?.cancel()
                holding = false
                if canPress { finishPress() }
            } onPressingChanged: { down in
                guard canPress else { return }
                if down { startHold() } else if pull < 0.98 { cancelHold() }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { v in
                        guard pull < 0.98, abs(v.translation.width) > 50, abs(v.translation.width) > abs(v.translation.height) else { return }
                        cancelHold()
                        stepPaper(v.translation.width < 0 ? 1 : -1)
                    }
            )
            .sensoryFeedback(.impact(weight: .light, intensity: 0.4 + Double(pull) * 0.6), trigger: Int(pull * 6))
            .sensoryFeedback(.impact(weight: .heavy), trigger: landed)
            .sensoryFeedback(.selection, trigger: styleRaw)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("The page: \(style.title) paper, \(format.title)")
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Shows the page full screen")
            .accessibilityAction { zoomed = true }
            .accessibilityAction(named: "Press") { if canPress { finishPress() } }
            .accessibilityAction(named: "Next paper") { stepPaper(1) }
            .accessibilityAction(named: "Previous paper") { stepPaper(-1) }
            .accessibilityIdentifier("pressPreview")
    }

    private func startHold() {
        holdTask?.cancel()
        holdTask = Task { @MainActor in
            // A short wait first, so a scroll that starts on the page doesn't dim it.
            try? await Task.sleep(for: .milliseconds(150))
            if Task.isCancelled { return }
            holding = true
            // A little over a second, in steps, so the haptic taps grow firmer as the ink comes up.
            for step in 1...12 {
                try? await Task.sleep(for: .milliseconds(85))
                if Task.isCancelled { return }
                pull = CGFloat(step) / 12
            }
        }
    }

    private func cancelHold() {
        holdTask?.cancel()
        holding = false
        withAnimation(Motion.quick) { pull = 0 }
    }

    /// While the page is held, it inks from the top down.
    private var inkedPreview: some View {
        ZStack(alignment: .top) {
            preview.opacity(pull > 0 ? 0.3 : 1)
            if pull > 0 {
                preview.mask(alignment: .top) {
                    GeometryReader { g in Rectangle().frame(height: g.size.height * pull) }
                }
            }
        }
    }

    /// The paper's name and a dot for each paper, under the page.
    private var paperName: some View {
        VStack(spacing: 6) {
            Text(style.title).font(.poem(.headline, weight: 500)).foregroundStyle(Color.lnText)
            HStack(spacing: 6) {
                ForEach(PressStyle.allCases) { s in
                    Circle().fill(s == style ? Color.lnAccent : Color.lnBorder.opacity(0.5)).frame(width: 7, height: 7)
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(style.title) paper, \((PressStyle.allCases.firstIndex(of: style) ?? 0) + 1) of \(PressStyle.allCases.count)")
    }

    private func stepPaper(_ step: Int) {
        let all = PressStyle.allCases
        guard let i = all.firstIndex(of: style) else { return }
        let next = all[(i + step + all.count) % all.count]
        withAnimation(Motion.quick) { styleRaw = next.rawValue }
    }

    /// The ink lands with a firm tap, the page rests a moment so the writer sees it, then Share rises.
    private func finishPress() {
        pull = 1
        landed += 1
        pressedOnce = true
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            // The paper could have changed during the rest; a locked paper never exports.
            guard canPress else { pull = 0; return }
            share()
            try? await Task.sleep(for: .milliseconds(400))
            pull = 0
        }
    }

    private var preview: some View {
        let image = PressCard.image(content, style: style, format: format, options: options, scale: 2)
        // Capped by the screen, so the paper's name and swatches stay in view under the page.
        let screenH = UIScreen.main.bounds.height
        // Small enough that the Format row stays above Copy and Share on every iPhone (audit walk, Dec 17).
        let maxH: CGFloat = format == .square ? min(280, screenH * 0.32) : screenH * (screenH < 700 ? 0.34 : 0.40)
        return Image(uiImage: image)
            .resizable()
            .aspectRatio(format.size, contentMode: .fit)
            .frame(maxWidth: 300, maxHeight: maxH)
            .clipShape(RoundedRectangle(cornerRadius: Radius.page))
            .shadow(color: .black.opacity(0.22), radius: 14, y: 6)
            .padding(.top, 4)
            .accessibilityLabel("Preview of the pressed \(format.title.lowercased()) on the \(style.title) paper")
    }

    /// Each style shown as a small copy of the real card.
    /// Four papers and More, all in view (nothing cut off at the edge). More shows the rest. Each paper's name is
    /// under the page, so the swatches carry only "Aa" in its ink.
    private var styleStrip: some View {
        let all = PressStyle.allCases
        let shown = morePapers || all.prefix(4).contains(style) == false ? Array(all) : Array(all.prefix(4))
        // One row where it fits: four papers and More, or all six once More is tapped. Fixed squares, so large
        // text can't squeeze them; on a very narrow screen (Display Zoom) the row wraps instead of clipping.
        let side: CGFloat = shown.count < all.count ? 54 : 46
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { stripItems(shown, all.count, side) }
            FlowLayout(spacing: 8) { stripItems(shown, all.count, side) }
        }
    }

    @ViewBuilder private func stripItems(_ shown: [PressStyle], _ total: Int, _ side: CGFloat) -> some View {
            ForEach(shown) { s in swatch(s).frame(width: side, height: side) }
            if shown.count < total {
                Button { withAnimation(reduceMotion ? nil : Motion.quick) { morePapers = true } } label: {
                    Text("More")
                        .font(.footnote.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(Color.lnText)
                        .frame(width: side, height: side)
                        .background(RoundedRectangle(cornerRadius: Radius.control).fill(Color.lnSurface))
                        .overlay(RoundedRectangle(cornerRadius: Radius.control).strokeBorder(Color.lnBorder))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("More papers")
                .accessibilityIdentifier("morePapers")
            }
    }

    private func swatch(_ s: PressStyle) -> some View {
        Button { styleRaw = s.rawValue } label: {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: Radius.control).fill(Color(uiColor: s.ground))
                Text("Aa")
                    .font(.custom(pressFont.font(24).fontName, fixedSize: 24))
                    .foregroundStyle(Color(uiColor: s.ink))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if s.needsUnlock && !unlock.isUnlocked {
                    Image(systemName: "lock.fill").font(.system(size: 9))
                        .foregroundStyle(Color(uiColor: s.ink).opacity(0.7))
                        .padding(5)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Radius.control))
            .overlay(RoundedRectangle(cornerRadius: Radius.control)
                .strokeBorder(style == s ? Color.lnAccent : Color.lnBorder, lineWidth: style == s ? 3 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(s.title + (s.needsUnlock && !unlock.isUnlocked ? ", part of the unlock" : ""))
        .accessibilityAddTraits(style == s ? .isSelected : [])
    }

    /// A row of word chips that wraps at large text sizes, instead of a segmented control that can't grow.
    private func chooser(_ label: String, _ items: [(String, String)], selection: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionTitle(label).accessibilityHidden(true)
            FlowLayout(spacing: 8) {
                ForEach(items, id: \.0) { item in
                    Button(item.1) { selection.wrappedValue = item.0 }
                        .buttonStyle(ChipStyle(selected: selection.wrappedValue == item.0))
                        .accessibilityLabel("\(label): \(item.1)")
                        .accessibilityAddTraits(selection.wrappedValue == item.0 ? .isSelected : [])
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A page that was shared or copied counts as pressed, and a small picture of it joins the Pressed gallery.
    private func markPressed() {
        // Plain text isn't a pressed page.
        guard !asText else { return }
        poem.pressedAt = .now
        let picture = PressCard.image(self.content, style: style, format: format.isPDF ? .story : format,
                                      options: options, scale: 1)
        PressedPages.keep(picture, poemID: poem.id)
    }

    /// The poem as plain text: title, a blank line, then the lines exactly as written.
    private var plainText: String {
        let lines = content.lines.joined(separator: "\n")
        return content.title.trimmingCharacters(in: .whitespaces).isEmpty ? lines : content.title + "\n\n" + lines
    }

    private func copyPage() {
        if asText {
            UIPasteboard.general.setItems([["public.utf8-plain-text": plainText]], options: [.localOnly: true])
            copied += 1
            AccessibilityNotification.Announcement("Copied").post()
            return
        }
        if format.isPDF {
            // Copied pages stay on this iPhone: never sent to other devices through Universal Clipboard.
            UIPasteboard.general.setItems([["com.adobe.pdf": PressCard.pdf(content, style: style, options: options)]],
                                          options: [.localOnly: true])
        } else {
            let img = PressCard.image(content, style: style, format: format, options: options, scale: 3)
            UIPasteboard.general.setItems([["public.png": img.pngData() ?? Data()]], options: [.localOnly: true])
        }
        copied += 1
        markPressed()
        AccessibilityNotification.Announcement("Page copied").post()
    }

    private var details: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Name on the page").foregroundStyle(Color.lnText)
                TextField("Name on the page", text: $writerName,
                          prompt: Text("Your name").foregroundStyle(Color.lnSecondary))
                    .multilineTextAlignment(.trailing)
                    .textContentType(.name)
                    .submitLabel(.done)
                    .focused($nameFocused)
            }
            .frame(minHeight: 48)
            Divider()
            Toggle("Date first written", isOn: $showDate).frame(minHeight: 48)
            Divider()
            Toggle("\u{201C}Pressed with Lineation\u{201D}", isOn: $showCredit).frame(minHeight: 48)
        }
        .padding(.horizontal, Spacing.page)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.lnSurface))
    }

    private var detailsWithNote: some View {
        VStack(alignment: .leading, spacing: 8) {
            details
            Text("Leave the name empty to press without one.")
                .font(.footnote)
                .foregroundStyle(Color.lnSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func share() {
        // A safe, short file name from the title (a very long title would make the file fail to write).
        var taken = Set<String>()
        let base = String(NotebookExport.fileName(for: content.title.trimmingCharacters(in: .whitespaces).isEmpty
                                                  ? "Poem" : content.title, taken: &taken).dropLast(4))
        do {
            let url: URL
            if asText {
                // The words themselves, so Messages and Mail take them as text, not as a file.
                textShare = TextShare(text: plainText)
                return
            } else if format.isPDF {
                url = try NotebookExport.temporaryFile(named: "\(base).pdf",
                                                       data: PressCard.pdf(content, style: style, options: options))
            } else {
                // Full resolution for everyone: export is never paid for.
                let scale: CGFloat = 3
                let img = PressCard.image(content, style: style, format: format, options: options, scale: scale)
                guard let data = img.pngData() else { throw CocoaError(.fileWriteUnknown) }
                url = try NotebookExport.temporaryFile(named: "\(base).png", data: data)
            }
            shareItem = ShareItem(url: url)
        } catch {
            errorText = "Something went wrong writing the file. Try again."
        }
    }
}

struct TextShare: Identifiable {
    let id = UUID()
    let text: String
}

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    /// Called with true when the person shared or saved, false when they closed the sheet.
    var onFinish: (Bool) -> Void = { _ in }
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        vc.completionWithItemsHandler = { _, completed, _, _ in onFinish(completed) }
        return vc
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

struct UnlockView: View {
    /// The writer's own poem, shown on each paper the unlock adds.
    var sample: CardContent? = nil
    @EnvironmentObject private var unlock: UnlockStore
    @Environment(\.dismiss) private var dismiss

    private var shown: CardContent {
        sample ?? CardContent(title: ExamplePoem.title, lines: ExamplePoem.body.components(separatedBy: "\n"),
                              firstWritten: .now)
    }

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            Text("More papers and typefaces")
                .font(.poem(.title2, weight: 500))
                .foregroundStyle(Color.lnText)
                .accessibilityAddTraits(.isHeader)
            TabView {
                ForEach(PressStyle.allCases.filter(\.needsUnlock)) { s in
                    VStack(spacing: 8) {
                        Image(uiImage: PressCard.image(shown, style: s, format: .square,
                                                       options: PressOptions(showName: false, showDate: false, showCredit: false),
                                                       scale: 2))
                            .resizable()
                            .aspectRatio(1, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: Radius.page))
                            .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
                            .padding(.horizontal, 30)
                        Text(s.title).font(.poem(.subheadline, weight: 500)).foregroundStyle(Color.lnText)
                    }
                    // Room under the name for the page dots, so they never sit on it.
                    .padding(.bottom, 48)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Your poem on the \(s.title) paper")
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .frame(height: 360)
            Text("One purchase, yours for good: four more papers and three more typefaces. Writing, versions, export and the Plum and Plain papers are always free.")
                .foregroundStyle(Color.lnText)
                .fixedSize(horizontal: false, vertical: true)
            if let message = unlock.message {
                Text(message).font(.footnote).foregroundStyle(Color.lnSecondary)
            } else if unlock.product == nil {
                Text("The App Store can\u{2019}t be reached right now. Plum and Plain work in every format.")
                    .font(.footnote).foregroundStyle(Color.lnSecondary)
            }
            if let product = unlock.product {
                Button("Unlock for \(product.displayPrice)") {
                    Task { await unlock.buy(); if unlock.isUnlocked { dismiss() } }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(unlock.busy)
            }
            Button("Restore purchases") { Task { await unlock.restore() } }
                .foregroundStyle(Color.lnAccent)
                .buttonStyle(TextActionStyle())
                .frame(maxWidth: .infinity)
                .disabled(unlock.busy)
            Button("Not now") { dismiss() }
                .foregroundStyle(Color.lnSecondary)
                .buttonStyle(TextActionStyle())
                .frame(maxWidth: .infinity)
        }
        .padding(24)
        }
        .background(Color.lnGround)
    }
}

/// A pressed page full screen, with pinch to zoom. Close is a word, and VoiceOver reads what the page is.
struct PageZoomView: View {
    let image: UIImage
    let title: String
    /// A page already pressed (from the gallery) can be shared again from here.
    var shareable = false
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1

    var body: some View {
        NavigationStack {
            GeometryReader { g in
                ScrollView([.horizontal, .vertical], showsIndicators: false) {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: g.size.width * scale * pinch)
                        .frame(minWidth: g.size.width, minHeight: g.size.height)
                        .accessibilityLabel("The pressed page, \(title)")
                }
                .gesture(MagnifyGesture()
                    .updating($pinch) { v, state, _ in state = v.magnification }
                    .onEnded { v in scale = min(4, max(1, scale * v.magnification)) })
                .onTapGesture(count: 2) { withAnimation(Motion.quick) { scale = scale > 1 ? 1 : 2 } }
            }
            .background(Color.lnGroundDeep.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() }.accessibilityIdentifier("closeZoom") }
                ToolbarItem(placement: .primaryAction) {
                    Button(scale > 1 ? "Fit" : "Zoom in") { withAnimation(Motion.quick) { scale = scale > 1 ? 1 : 2 } }
                }
                if shareable {
                    ToolbarItem(placement: .bottomBar) {
                        ShareLink(item: Image(uiImage: image), preview: SharePreview(title, image: Image(uiImage: image))) {
                            Text("Share").font(.headline)
                        }
                        .accessibilityIdentifier("shareZoomed")
                    }
                }
            }
        }
    }
}
