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
                     showCredit: showCredit, name: writerName, font: pressFont)
    }
    private var pressFont: PressFont { PressFont(rawValue: fontRaw) ?? .newsreader }
    private var locked: Bool { (style.needsUnlock || pressFont.needsUnlock) && !unlock.isUnlocked }
    private var layout: PressCard.Layout { PressCard.layout(content, format: format, options: options) }

    private var needsName: Bool {
        showName && writerName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    if request.selection != nil {
                        Picker("What to press", selection: $useSelection) {
                            Text("Selected lines").tag(true)
                            Text("Whole poem").tag(false)
                        }
                        .pickerStyle(.segmented)
                    }

                    preview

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
            .sheet(item: $shareItem) { item in
                // A poem counts as pressed only once it's actually shared or saved.
                ShareSheet(items: [item.url]) { completed in
                    if completed { poem.pressedAt = .now }
                }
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
            .sheet(isPresented: $showUnlock) { UnlockView().presentationDetents([.medium]) }
            .alert("Couldn't make the file", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(errorText ?? "") }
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
