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
    @AppStorage("pressShowName") private var showName = true
    @AppStorage("pressShowDate") private var showDate = true
    @AppStorage("pressShowCredit") private var showCredit = true
    @AppStorage("pressFont") private var fontRaw = PressFont.newsreader.rawValue
    @State private var shareItem: ShareItem?
    @State private var showUnlock = false
    @State private var errorText: String?
    /// The format the writer last used, when the Press opened on PDF page because the poem didn't fit it.
    /// Put back on close unless the writer picks a format themselves.
    @State private var openedOnPDFFrom: String?
    /// How far the press handle has been pulled, 0 to 1.
    @State private var pull: CGFloat = 0
    @State private var landed = 0
    @AppStorage("pressSetupDone") private var setupDone = false
    @State private var showSetup = false

    init(request: PressRequest, poem: Poem) {
        self.request = request
        self.poem = poem
        _useSelection = State(initialValue: request.selection != nil)
    }

    private var content: CardContent {
        if useSelection, let s = request.selection { return s }
        return request.whole
    }

    /// The writer's last style; at first, Letterpress if it's unlocked, otherwise Plain.
    private var style: PressStyle { PressStyle(rawValue: styleRaw) ?? (unlock.isUnlocked ? .letterpress : .plain) }
    private var format: PressFormat { PressFormat(rawValue: formatRaw) ?? .story }
    private var options: PressOptions {
        PressOptions(showName: showName && !poem.isExample, showDate: showDate && !poem.isExample,
                     showCredit: showCredit, name: writerName, font: pressFont, ornament: StanzaOrnament.current)
    }
    private var pressFont: PressFont { PressFont(rawValue: fontRaw) ?? .newsreader }
    private var locked: Bool { (style.needsUnlock || pressFont.needsUnlock) && !unlock.isUnlocked }
    private var layout: PressCard.Layout { PressCard.layout(content, format: format, options: options) }

    private var needsName: Bool {
        showName && writerName.trimmingCharacters(in: .whitespaces).isEmpty
    }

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

                    HStack(alignment: .center, spacing: 14) {
                        inkedPreview
                        if canPress { handle }
                    }
                    if canPress {
                        Text("Pull the handle down to press, or tap Share.")
                            .font(.footnote)
                            .foregroundStyle(Color.lnSecondary)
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

                    Picker("Format", selection: $formatRaw) {
                        ForEach(PressFormat.allCases) { f in Text(f.title).tag(f.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("Format")

                    if openedOnPDFFrom != nil && format.isPDF {
                        Text("This poem is longer than one image, so the Press opened on PDF page.")
                            .font(.footnote)
                            .foregroundStyle(Color.lnSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if !layout.fits {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("This poem is too long for one \(format.title.lowercased()). A PDF runs onto as many pages as it needs. To share part of it as an image, select those lines in the editor, then tap Press.",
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

                    styleStrip

                    Picker("Typeface", selection: $fontRaw) {
                        ForEach(PressFont.allCases) { f in
                            Text(f.title).tag(f.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("Typeface")
                    if !unlock.isUnlocked {
                        Text("Typewriter and Sans are part of the unlock.")
                            .font(.footnote)
                            .foregroundStyle(Color.lnSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if poem.isExample {
                        Text("This is the example poem, so its cards show no name or date.")
                            .font(.footnote)
                            .foregroundStyle(Color.lnSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    details

                    if unlock.isTestBuild && !unlock.purchased {
                        Text("All styles are unlocked in this development build.")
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
                Button(locked ? "Unlock \(style.needsUnlock ? style.title : pressFont.title)" : "Share") {
                    if locked { showUnlock = true } else { share() }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!locked && !layout.fits)
                .opacity(!locked && !layout.fits ? 0.45 : 1)
                .accessibilityHint(!locked && !layout.fits ? "The poem doesn't fit this format. Choose PDF page or press fewer lines." : "")
                .accessibilityIdentifier("pressShare")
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
            .sheet(item: $shareItem) { item in
                // A poem counts as pressed only once it's actually shared or saved.
                ShareSheet(items: [item.url]) { completed in
                    if completed { poem.pressedAt = .now }
                }
            }
            .sheet(isPresented: $showSetup) { pressSetup.presentationDetents([.large]) }
            .onAppear {
                if !setupDone && !UserDefaults.standard.bool(forKey: "LNSkipPressSetup") { showSetup = true }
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
            .sheet(isPresented: $showUnlock) { UnlockView().presentationDetents([.medium, .large]) }
            .alert("Couldn't make the file", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(errorText ?? "") }
    }

    private var canPress: Bool { !locked && layout.fits }
    private var handleHeight: CGFloat { format == .square ? 240 : 320 }

    /// While the handle is pulled, the page inks from the top down.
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

    /// The press handle: drag it down to ink the page; at the bottom it lands with a firm tap and Share opens.
    private var handle: some View {
        ZStack(alignment: .top) {
            Capsule().fill(Color.lnBorder.opacity(0.5)).frame(width: 6, height: handleHeight)
            Capsule().fill(Color.lnAccent).frame(width: 6, height: max(0, handleHeight * pull))
            Circle()
                .fill(Color.lnSurface)
                .overlay(Circle().strokeBorder(Color.lnText, lineWidth: 2))
                .overlay(Image(systemName: "chevron.down").font(.footnote.weight(.bold)).foregroundStyle(Color.lnText))
                .frame(width: 44, height: 44)
                .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
                .offset(y: handleHeight * pull - 22)
        }
        .frame(width: 44, height: handleHeight)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in pull = min(1, max(0, v.location.y / handleHeight)) }
                .onEnded { _ in
                    if pull >= 0.98 { finishPress() } else { withAnimation(.easeOut(duration: 0.2)) { pull = 0 } }
                }
        )
        .sensoryFeedback(.selection, trigger: Int(pull * 8))
        .sensoryFeedback(.impact(weight: .heavy), trigger: landed)
        .accessibilityElement()
        .accessibilityLabel("Press handle")
        .accessibilityValue("\(Int(pull * 100)) percent pressed")
        .accessibilityHint("Swipe up to press further. Pressing all the way opens Share.")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: pull = min(1, pull + 0.25); if pull >= 1 { finishPress() }
            case .decrement: pull = max(0, pull - 0.25)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("pressHandle")
    }

    private func finishPress() {
        pull = 1
        landed += 1
        share()
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            pull = 0
        }
    }

    private var preview: some View {
        let image = PressCard.image(content, style: style, format: format, options: options, scale: 2)
        let maxH: CGFloat = format == .square ? 300 : 380
        return Image(uiImage: image)
            .resizable()
            .aspectRatio(format.size, contentMode: .fit)
            .frame(maxHeight: maxH)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .shadow(color: .black.opacity(0.22), radius: 14, y: 6)
            .padding(.top, 4)
            .accessibilityLabel("Preview of the pressed \(format.title.lowercased()) in the \(style.title) style")
    }

    /// Each style shown as a small copy of the real card.
    private var styleStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(PressStyle.allCases) { s in
                    Button {
                        styleRaw = s.rawValue
                    } label: {
                        VStack(spacing: 8) {
                            Image(uiImage: PressCard.image(content, style: s, format: .square,
                                                           options: PressOptions(showName: false, showDate: false, showCredit: false,
                                                                                 font: pressFont),
                                                           scale: 0.6))
                                .resizable()
                                .aspectRatio(1, contentMode: .fit)
                                .frame(width: 96, height: 96)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8)
                                    .strokeBorder(style == s ? Color.lnAccent : Color.lnBorder, lineWidth: style == s ? 3 : 1))
                            HStack(spacing: 4) {
                                Text(s.title)
                                    .font(.poem(.subheadline, weight: style == s ? 600 : 400))
                                if s.needsUnlock && !unlock.isUnlocked {
                                    Image(systemName: "lock.fill").font(.caption2).accessibilityLabel("Part of the unlock")
                                }
                            }
                            .foregroundStyle(Color.lnText)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(style == s ? .isSelected : [])
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
    }

    /// The first time: set up the press (paper, typeface, your name) instead of a tour.
    private var pressSetup: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Set up your press")
                        .font(.poem(.title, weight: 500))
                        .foregroundStyle(Color.lnText)
                        .accessibilityAddTraits(.isHeader)
                    Text("Pick a paper and a typeface, and the name to print. You can change any of it later, on the Press.")
                        .font(.subheadline)
                        .foregroundStyle(Color.lnSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("PAPER").font(.caption.weight(.semibold)).tracking(1).foregroundStyle(Color.lnSecondary)
                    styleStrip
                    Text("TYPEFACE").font(.caption.weight(.semibold)).tracking(1).foregroundStyle(Color.lnSecondary)
                    Picker("Typeface", selection: $fontRaw) {
                        ForEach(PressFont.allCases) { f in Text(f.title).tag(f.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    Text("NAME ON THE PAGE").font(.caption.weight(.semibold)).tracking(1).foregroundStyle(Color.lnSecondary)
                    TextField("Your name", text: $writerName,
                              prompt: Text("Your name").foregroundStyle(Color.lnSecondary))
                        .textContentType(.name)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 48)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.lnSurface))
                    if !unlock.isUnlocked {
                        Text("Plain paper and Serif type are free in every format. The others are part of the unlock.")
                            .font(.footnote)
                            .foregroundStyle(Color.lnSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(20)
            }
            .background(Color.lnGround)
            .safeAreaInset(edge: .bottom) {
                Button("Start pressing") {
                    setupDone = true
                    showSetup = false
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("startPressing")
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(Color.lnGround)
            }
        }
        .interactiveDismissDisabled(false)
        .onDisappear { setupDone = true }
    }

    private var details: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Name").foregroundStyle(Color.lnText)
                TextField("Your name", text: $writerName,
                          prompt: Text(needsName ? "Add your name to the card" : "Your name").foregroundStyle(Color.lnSecondary))
                    .multilineTextAlignment(.trailing)
                    .textContentType(.name)
                    .submitLabel(.done)
            }
            .frame(minHeight: 48)
            Divider()
            Toggle("Show my name", isOn: $showName).frame(minHeight: 48)
            Divider()
            Toggle("Show the date first written", isOn: $showDate).frame(minHeight: 48)
            Divider()
            Toggle("Show \u{201C}Pressed with Lineation\u{201D}", isOn: $showCredit).frame(minHeight: 48)
        }
        .padding(.horizontal, 16)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.lnSurface))
    }

    private func share() {
        let base = content.title.trimmingCharacters(in: .whitespaces).isEmpty ? "Poem" : content.title
        do {
            let url: URL
            if format.isPDF {
                url = try NotebookExport.temporaryFile(named: "\(base).pdf",
                                                       data: PressCard.pdf(content, style: style, options: options))
            } else {
                let scale: CGFloat = unlock.isUnlocked ? 3 : 2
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
    @EnvironmentObject private var unlock: UnlockStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            Text("Unlock every style")
                .font(.poem(.title2, weight: 500))
                .foregroundStyle(Color.lnText)
            Text("A one-time purchase adds the Letterpress, Night, Sea and Blush styles, the Typewriter and Sans typefaces, and full-resolution images. Plain stays free in every format. Writing, versions and export are always free.")
                .foregroundStyle(Color.lnText)
            if let message = unlock.message {
                Text(message).font(.footnote).foregroundStyle(Color.lnSecondary)
            } else if unlock.product == nil {
                Text("The unlock isn't available yet. Plain works in every format.")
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
