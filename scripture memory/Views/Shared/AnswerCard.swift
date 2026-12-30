import SwiftUI

/// Fit the same printed card into the space remaining above the study controls.
struct AnswerCard: View {
    let verse: Verse
    let revealed: Bool

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width, geo.size.height * AppLayout.cardAspect)
            PackRecallCard(verse: verse, width: width, revealed: revealed)
                .listCardShadow()
                .frame(maxWidth: .infinity)
        }
    }
}
