import SwiftUI

/// Fit the same printed card into the space remaining above the study controls.
struct AnswerCard: View {
    let verse: Verse
    let revealed: Bool

    @Environment(\.dynamicTypeSize) private var dynamicType

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width, geo.size.height * AppLayout.cardAspect)
            PackRecallCard(verse: verse, width: width, revealed: revealed,
                           height: StudyWindow.grownHeight(normal: width / AppLayout.cardAspect, growth: dynamicType.studyGrowth,
                                                           room: max(width / AppLayout.cardAspect, geo.size.height)))
                .listCardShadow()
                .frame(maxWidth: .infinity)
        }
    }
}
