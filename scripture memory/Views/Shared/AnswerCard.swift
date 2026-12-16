import SwiftUI

/// DEP Flashcards use the printed pack design. Typing modes keep their usual peek overlay.
struct AnswerCard: View {
    let verse: Verse
    let cardLabel: String
    let revealed: Bool
    let showCardLabel: Bool
    var peeking = false

    var body: some View {
        if verse.isPrintedDEP && !peeking {
            GeometryReader { geo in
                let width = min(geo.size.width, geo.size.height * AppLayout.cardAspect)
                PackRecallCard(verse: verse, width: width, revealed: revealed)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        } else {
            studyCard
        }
    }

    private var studyCard: some View {
        GeometryReader { geo in
            let w = geo.size.width
            VStack(alignment: .leading, spacing: 0) {
                CardReference(verse: verse, size: FlashcardView.scaledTypeSize(base: 18, extra: 3.25, cardWidth: w))
                Spacer().frame(height: peeking ? 12 : 5)
                if revealed {
                    if !verse.title.isEmpty {
                        Text(verse.title)
                            .font(CardFont.font(.title, size: FlashcardView.scaledTypeSize(base: 16, extra: 2.75, cardWidth: w)))
                        Spacer().frame(height: peeking ? 8 : 4)
                    }
                    FittedVerseText(text: verse.verse, lineSpacing: 5, minSize: 10,
                                    maxSize: FlashcardView.scaledTypeSize(base: 16, extra: 3, cardWidth: w))
                } else {
                    Text("Tap to reveal").font(.subheadline).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                if showCardLabel {
                    Text(cardLabel)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(peeking ? 1 : 2)
                        .minimumScaleFactor(0.8)
                        .padding(.top, peeking ? 16 : 6)
                }
            }
            .foregroundStyle(peeking ? Color.secondary : .primary)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .flashcardStyle(compact: !peeking)
        .accessibilityElement(children: .combine)
    }
}
