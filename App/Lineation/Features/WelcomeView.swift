import SwiftUI

/// The first screen: a pressed poem first (what the app makes), then what Lineation is, and one way in.
struct WelcomeView: View {
    let onStart: (NotebookView.StartAction) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The example poem, pressed on the house paper, as the first thing a new writer sees.
    private var pressedExample: UIImage {
        let content = CardContent(title: ExamplePoem.title, lines: ExamplePoem.body.components(separatedBy: "\n"),
                                  firstWritten: Date(timeIntervalSince1970: 1_765_000_000))
        return PressCard.image(content, style: .plum, format: .story,
                               options: PressOptions(showName: false, showDate: true, showCredit: false), scale: 2)
    }

    private let points: [(String, String)] = [
        ("Your line breaks stay yours", "A long line wraps under itself, indented. Nothing is rearranged."),
        ("Every draft is saved", "Step back through earlier versions whenever you like."),
        ("Press a poem into a page", "Like the one above: a Story, a square or a PDF, with your name and the date."),
        ("It stays on this iPhone", "No account, no tracking. Nothing leaves unless you share it."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                Image(uiImage: pressedExample)
                    .resizable()
                    .aspectRatio(PressFormat.story.size, contentMode: .fit)
                    .frame(maxHeight: typeSize.isAccessibilitySize ? 220 : 300)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .shadow(color: .black.opacity(0.18), radius: 16, y: 8)
                    .rotationEffect(.degrees(-2))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 28)
                    .accessibilityLabel("A poem pressed into a page: Low Tide, set in plum on white")
                VStack(alignment: .leading, spacing: 10) {
                    Text("Lineation")
                        .font(.poem(size: 44, weight: 500))
                        .foregroundStyle(Color.lnText)
                        .accessibilityAddTraits(.isHeader)
                    Text("A notebook for poems.")
                        .font(.poem(.title3, italic: true))
                        .foregroundStyle(Color.lnSecondary)
                }

                VStack(alignment: .leading, spacing: 22) {
                    ForEach(Array(points.enumerated()), id: \.offset) { i, p in
                        HStack(alignment: .firstTextBaseline, spacing: 16) {
                            Text("\(i + 1)")
                                .font(.poem(.title3, weight: 500))
                                .foregroundStyle(Color.lnAccent)
                                .frame(minWidth: 18, alignment: .leading)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(p.0)
                                    .font(.poem(.headline))
                                    .foregroundStyle(Color.lnText)
                                Text(p.1)
                                    .font(.subheadline)
                                    .foregroundStyle(Color.lnSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .padding(.horizontal, 28)
            .frame(maxWidth: .infinity, alignment: .leading)
            // At the largest text sizes the buttons scroll with the page instead of covering it.
            if typeSize.isAccessibilitySize { startButtons.padding(.top, 24) }
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            if !typeSize.isAccessibilitySize { startButtons }
        }
        .background(Color.lnGround.ignoresSafeArea())
    }

    private var startButtons: some View {
            VStack(spacing: 6) {
                Button("Start writing") { onStart(.newPoem) }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("startWriting")
                Button("See an example poem first") { onStart(.example) }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.lnAccent)
                    .buttonStyle(TextActionStyle())
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("seeExample")
            }
            .padding(.horizontal, 28)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .background(Color.lnGround)
    }
}
