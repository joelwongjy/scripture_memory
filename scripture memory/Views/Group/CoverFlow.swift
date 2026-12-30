import SwiftUI

struct CoverFlow<ID: Hashable, Card: View>: View {
    let ids: [ID]
    @Binding var selection: ID?
    let cardWidth: CGFloat
    var spread: CGFloat = 1
    @ViewBuilder let card: (ID) -> Card

    @State private var pull: CGFloat = 0
    @State private var grabbed: CGFloat?
    @State private var shown = CoverFlowPosition()

    private var index: Int { selection.flatMap { ids.firstIndex(of: $0) } ?? 0 }
    private var step: CGFloat { cardWidth * 0.5 }

    var body: some View {
        CoverFlowCards(position: CGFloat(index) + pull, spread: spread, ids: ids, cardWidth: cardWidth,
                       shown: shown, card: card)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .highPriorityGesture(drag)
            .onChange(of: selection) { old, _ in
                if old != nil { HapticEngine.light() }
            }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                let start = grabbed ?? shown.value
                grabbed = start
                pull = banded(start - value.translation.width / step) - CGFloat(index)
            }
            .onEnded { value in
                let start = grabbed ?? shown.value
                grabbed = nil
                guard !ids.isEmpty else { return }
                let landing = Int((start - value.predictedEndTranslation.width / step).rounded())
                withAnimation(AppMotion.reduceMotion ? nil : .smooth(duration: 0.35)) {
                    selection = ids[min(max(landing, 0), ids.count - 1)]
                    pull = 0
                }
            }
    }

    private func banded(_ position: CGFloat) -> CGFloat {
        let last = CGFloat(max(0, ids.count - 1))
        if position < 0 { return position * 0.3 }
        if position > last { return last + (position - last) * 0.3 }
        return position
    }
}

private final class CoverFlowPosition { var value: CGFloat = 0 }

private struct CoverFlowCards<ID: Hashable, Card: View>: View, Animatable {
    var position: CGFloat
    var spread: CGFloat
    let ids: [ID]
    let cardWidth: CGFloat
    let shown: CoverFlowPosition
    let card: (ID) -> Card

    private static var reach: Int { 4 }

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(position, spread) }
        set { (position, spread) = (newValue.first, newValue.second) }
    }

    var body: some View {
        shown.value = position
        let middle = Int(position.rounded())
        let window = ids.indices.clamped(to: max(0, middle - Self.reach)..<max(0, middle + Self.reach + 1))
        return ZStack {
            ForEach(window.map { (id: ids[$0], index: $0) }, id: \.id) { item in
                placed(card(item.id), steps: CGFloat(item.index) - position)
                    .zIndex(-Double(abs(CGFloat(item.index) - position)))
                    .accessibilityHidden(item.index != middle)
            }
        }
    }

    private func placed(_ card: Card, steps: CGFloat) -> some View {
        let flat = AppMotion.reduceMotion
        let turn = min(1, max(-1, steps))
        let place = flat ? steps * (cardWidth + 16) : (turn * 0.6 + (steps - turn) * 0.16) * cardWidth
        return card
            .frame(width: cardWidth)
            .scaleEffect(1 - 0.14 * abs(turn) * spread)
            .rotation3DEffect(.degrees(flat ? 0 : -56 * turn * spread), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .offset(x: place * spread)
            .transition(.identity)
    }
}
