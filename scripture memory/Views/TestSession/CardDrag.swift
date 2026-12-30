import SwiftUI
import Observation

@Observable
final class CardDrag {
    var offset: CGSize = .zero
}

struct CardDragPlacement: ViewModifier {
    enum Role { case front, next, previous }

    let drag: CardDrag
    let role: Role

    func body(content: Content) -> some View {
        let width = drag.offset.width
        switch role {
        case .front:
            let back = CardSwipeConfig.backwardDragProgress(dragWidth: width)
            let goingBack = width > 0
            content
                .offset(x: goingBack ? 0 : width, y: goingBack ? back * 12 : drag.offset.height * 0.1)
                .scaleEffect(1 - back * 0.05)
                .rotationEffect(goingBack ? .zero : .degrees(Double(width) * 0.03))
        case .next:
            let forward = CardSwipeConfig.forwardDragProgress(dragWidth: width)
            content
                .scaleEffect(0.95 + 0.05 * forward)
                .offset(y: 12 * (1 - forward))
        case .previous:
            let x = width - CardSwipeConfig.prevCardOffset
            content
                .offset(x: x)
                .rotationEffect(.degrees(Double(x) * 0.02))
        }
    }
}

struct WhileDraggingBack<Card: View>: View {
    let drag: CardDrag
    @ViewBuilder let card: () -> Card

    var body: some View {
        if drag.offset.width > 0 { card() }
    }
}
