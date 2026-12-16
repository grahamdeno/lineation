import SwiftUI

/// The first screen: a pressed poem first (what the app makes), then what Lineation is, and one way in.
struct WelcomeView: View {
    let onStart: (NotebookView.StartAction) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// "Start writing": the tilted page straightens and grows toward the writer before the editor opens.
    @State private var starting = false

    /// The example poem, pressed on the house paper, as the first thing a new writer sees.
    private var pressedExample: UIImage {
        let content = CardContent(title: ExamplePoem.title, lines: ExamplePoem.body.components(separatedBy: "\n"),
                                  firstWritten: .now)
        return PressCard.image(content, style: .plum, format: .story,
                               options: PressOptions(showName: false, showDate: true, showCredit: false), scale: 2)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Image(uiImage: pressedExample)
                    .resizable()
                    .aspectRatio(PressFormat.story.size, contentMode: .fit)
                    .frame(maxHeight: typeSize.isAccessibilitySize ? 220 : 300)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.page))
                    .shadow(color: .black.opacity(0.18), radius: 16, y: 8)
                    .rotationEffect(.degrees(starting ? 0 : -2))
                    .scaleEffect(starting ? 1.25 : 1)
                    .opacity(starting ? 0 : 1)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 28)
                    .accessibilityLabel("A poem pressed into a page: Low Tide, set in plum on white")
                VStack(alignment: .leading, spacing: 10) {
                    // At the accessibility sizes the name stays at 44 points, so the promise below still shows.
                    Text("Lineation")
                        .font(typeSize.isAccessibilitySize
                              ? Font.custom(Fonts.regularName, fixedSize: 44).weight(.medium)
                              : .poem(size: 44, weight: 500))
                        .foregroundStyle(Color.lnText)
                        .accessibilityAddTraits(.isHeader)
                    Text("A notebook for poems.")
                        .font(.poem(.title3, italic: true))
                        .foregroundStyle(Color.lnSecondary)
                }

                // One line: the three promises, so the privacy promise is never below the fold.
                Text("Your line breaks stay yours. Every draft is kept. Nothing leaves this iPhone unless you share it.")
                    .font(.body)
                    .foregroundStyle(Color.lnText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, Spacing.page)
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

    private func start() {
        guard !starting else { return }
        guard !reduceMotion else { onStart(.newPoem); return }
        withAnimation(.easeIn(duration: 0.35)) { starting = true }
        Task {
            try? await Task.sleep(for: .milliseconds(320))
            onStart(.newPoem)
        }
    }

    private var startButtons: some View {
            VStack(spacing: 6) {
                Button("Start writing") { start() }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("startWriting")
                Button("See an example poem first") { onStart(.example) }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.lnAccent)
                    .buttonStyle(TextActionStyle())
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("seeExample")
            }
            .padding(.horizontal, Spacing.page)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .background(Color.lnGround)
    }
}
