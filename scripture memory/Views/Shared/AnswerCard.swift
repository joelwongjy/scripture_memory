import SwiftUI

/// Peeking and self-rated cards share the same answer. Keep the reference fixed on reveal.
struct AnswerCard: View {
    let verse: Verse
    let cardLabel: String
    let revealed: Bool
    let showCardLabel: Bool
    var peeking = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let content = VStack(alignment: .leading, spacing: 0) {
                CardReference(verse: verse, size: FlashcardView.scaledTypeSize(base: 18, extra: 3.25, cardWidth: w))
                Spacer().frame(height: 12)
                if revealed {
                    if !verse.title.isEmpty {
                        Text(verse.title)
                            .font(CardFont.font(.title, size: FlashcardView.scaledTypeSize(base: 16, extra: 2.75, cardWidth: w)))
                        Spacer().frame(height: 8)
                    }
                    let size = FlashcardView.scaledTypeSize(base: 16, extra: 3, cardWidth: w)
                    if peeking {
                        FittedVerseText(text: verse.verse, lineSpacing: 5, minSize: 10, maxSize: size)
                    } else {
                        Text(verse.verse)
                            .font(CardFont.font(.body, size: size))
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                } else {
                    Text("Tap to reveal").font(.subheadline).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                if showCardLabel {
                    Text(cardLabel)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(peeking ? 1 : nil)
                        .minimumScaleFactor(0.8)
                        .padding(.top, 16)
                }
            }
            .foregroundStyle(peeking ? Color.secondary : .primary)
            .frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .topLeading)

            if peeking {
                content
            } else {
                ScrollView { content }
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollIndicatorsFlash(trigger: revealed)
                    .id(verse.id)
            }
        }
        .flashcardStyle()
        .accessibilityElement(children: .combine)
    }
}
