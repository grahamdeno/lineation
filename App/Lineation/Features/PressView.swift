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
    @AppStorage("pressStyle") private var styleRaw = PressStyle.plain.rawValue
    @AppStorage("pressFormat") private var formatRaw = PressFormat.story.rawValue
    @AppStorage("pressShowName") private var showName = true
    @AppStorage("pressShowDate") private var showDate = true
    @AppStorage("pressShowCredit") private var showCredit = true
    @State private var shareItem: ShareItem?
    @State private var showUnlock = false
    @State private var errorText: String?

    init(request: PressRequest, poem: Poem) {
        self.request = request
        self.poem = poem
        _useSelection = State(initialValue: request.selection != nil)
    }

    private var content: CardContent {
        if useSelection, let s = request.selection { return s }
        return request.whole
    }

    private var style: PressStyle { PressStyle(rawValue: styleRaw) ?? .plain }
    private var format: PressFormat { PressFormat(rawValue: formatRaw) ?? .story }
    private var options: PressOptions {
        PressOptions(showName: showName, showDate: showDate, showCredit: showCredit, name: writerName)
    }
    private var locked: Bool { style.needsUnlock && !unlock.isUnlocked }
    private var layout: PressCard.Layout { PressCard.layout(content, format: format, options: options) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if request.selection != nil {
                        Picker("What to press", selection: $useSelection) {
                            Text("Selected lines").tag(true)
                            Text("Whole poem").tag(false)
                        }
                        .pickerStyle(.segmented)
                    }
                    preview
                    if !layout.fits {
                        Text("This poem is too long for one \(format.title.lowercased()) card. Try a PDF page, or select a stanza and press just that.")
                            .font(.footnote)
                            .foregroundStyle(Color.lnText)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.lnSurface))
                    }
                    controls
                }
                .padding(20)
            }
            .background(Color.lnGroundDeep)
            .navigationTitle("Press")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }.accessibilityIdentifier("closePress")
                }
            }
            .sheet(item: $shareItem) { item in ShareSheet(items: [item.url]) }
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
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
            .accessibilityLabel("Preview of the pressed \(format.title.lowercased()) in the \(style.title) style")
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 18) {
            group("Style") {
                ForEach(PressStyle.allCases) { s in
                    Button {
                        styleRaw = s.rawValue
                    } label: {
                        VStack(spacing: 2) {
                            Text(s.title).font(.system(.subheadline, design: .serif).weight(.medium))
                            if s.needsUnlock && !unlock.isUnlocked {
                                Text("Unlock").font(.caption2)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .foregroundStyle(Color(uiColor: s.ink))
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(uiColor: s.ground)))
                        .overlay(RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(style == s ? Color.lnText : Color.lnBorder, lineWidth: style == s ? 2 : 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(style == s ? .isSelected : [])
                    .accessibilityHint(s.needsUnlock && !unlock.isUnlocked ? "Part of the one-time unlock" : "")
                }
            }
            group("Format") {
                ForEach(PressFormat.allCases) { f in
                    Button { formatRaw = f.rawValue } label: {
                        Text(f.title)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.lnText)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color.lnSurface))
                            .overlay(RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(format == f ? Color.lnText : Color.lnBorder, lineWidth: format == f ? 2 : 1))
                    }
                    .buttonStyle(.plain)
                        .accessibilityAddTraits(format == f ? .isSelected : [])
                }
            }
            VStack(spacing: 0) {
                TextField("Your name", text: $writerName, prompt: Text("Your name, as it appears on the card").foregroundStyle(Color.lnSecondary))
                    .textContentType(.name)
                    .frame(minHeight: 44)
                Divider()
                Toggle("Show my name", isOn: $showName).frame(minHeight: 44)
                Divider()
                Toggle("Show first-written date", isOn: $showDate).frame(minHeight: 44)
                Divider()
                Toggle("Show \"Pressed with Lineation\"", isOn: $showCredit).frame(minHeight: 44)
            }
            .padding(.horizontal, 14)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.lnSurface))

            if unlock.isTestBuild && !unlock.purchased {
                Text("All styles are unlocked in this test build.")
                    .font(.footnote)
                    .foregroundStyle(Color.lnSecondary)
            }

            Button(locked ? "Unlock \(style.title)" : "Share") {
                if locked { showUnlock = true } else { share() }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    private func group<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(Color.lnSecondary)
            HStack(spacing: 8) { content() }
        }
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
            poem.pressedAt = .now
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
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

struct UnlockView: View {
    @EnvironmentObject private var unlock: UnlockStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Unlock Letterpress and Night")
                .font(.system(.title2, design: .serif).weight(.medium))
                .foregroundStyle(Color.lnText)
            Text("A one-time purchase adds the Letterpress and Night styles and full-resolution images. Plain stays free in every format. Writing, versions and export are always free.")
                .foregroundStyle(Color.lnText)
            if let message = unlock.message {
                Text(message).font(.footnote).foregroundStyle(Color.lnSecondary)
            }
            Spacer()
            Button(unlock.product.map { "Unlock for \($0.displayPrice)" } ?? "Unlock") {
                Task { await unlock.buy(); if unlock.isUnlocked { dismiss() } }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(unlock.busy)
            Button("Restore purchases") { Task { await unlock.restore() } }
                .frame(maxWidth: .infinity, minHeight: 44)
                .disabled(unlock.busy)
        }
        .padding(24)
        .background(Color.lnGround)
    }
}
