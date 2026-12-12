import SwiftUI

/// The first screen: what Lineation is, in four lines, and one way in.
struct WelcomeView: View {
    let onStart: (NotebookView.StartAction) -> Void

    private let points: [(String, String)] = [
        ("Your line breaks stay yours", "A long line wraps under itself, indented. Nothing is rearranged."),
        ("Every draft is saved", "Step back through earlier versions whenever you like."),
        ("Press a poem into a page", "Share it as a Story, a square or a PDF, with your name and the date you wrote it."),
        ("It stays on this iPhone", "No account, no tracking. Nothing leaves unless you share it."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Lineation")
                        .font(.poem(size: 44, weight: 500))
                        .foregroundStyle(Color.lnText)
                        .accessibilityAddTraits(.isHeader)
                    Text("A notebook for poems.")
                        .font(.poem(.title3, italic: true))
                        .foregroundStyle(Color.lnSecondary)
                    Rectangle().fill(Color.lnAccent).frame(width: 48, height: 2).padding(.top, 6)
                        .accessibilityHidden(true)
                }
                .padding(.top, 48)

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
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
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
        .background(Color.lnGround.ignoresSafeArea())
    }
}
