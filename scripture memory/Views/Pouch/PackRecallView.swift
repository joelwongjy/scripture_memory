import SwiftUI

/// A reference lifted from its place in the pack. Tap to check the words
/// and swipe the card or its backdrop to return to the list.
struct PackRecallView<ListCard: View>: View {
    let verse: Verse
    let source: CGRect
    let onReveal: () -> Void
    let onClose: () -> Void
    @ViewBuilder let listCard: () -> ListCard

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false
    @State private var lifted = false
    @State private var drag = CGSize.zero

    var body: some View {
        GeometryReader { geo in
            let area = geo.frame(in: .global)
            let fitting = PackListLayout.liftedWidth(
                listWidth: source.width, focalWidth: AppLayout.studyColumnWidth - 2 * AppLayout.screenMargin,
                area: area.size, aspect: PouchMetrics.cardAspect, margin: AppLayout.screenMargin)
            let width = max(1, min(fitting, (area.height - 76) * PouchMetrics.cardAspect))
            let centred = lifted || reduceMotion
            ZStack {
                AppColour.page
                    .ignoresSafeArea()
                    .opacity(lifted ? 1 : 0)
                    .onTapGesture { close() }
                    .accessibilityHidden(true)

                PackRecallCard(verse: verse, width: width, revealed: revealed)
                    .overlay {
                        // The list's controls determine the footer height and the space left for text.
                        // Keep that face at its original layout width even in a multi-column grid.
                        if !lifted && !reduceMotion {
                            listCard()
                                .scaleEffect(width / max(1, source.width))
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                                .transition(.opacity)
                        }
                    }
                    .onTapGesture(perform: toggleAnswer)
                    .background(CardHeightShadow(height: height(cardWidth: width)))
                    .accessibilityElement(children: .ignore)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel(revealed ? "\(verse.spokenHeading). \(verse.verse)" : "\(verse.book) \(verse.reference)")
                    .accessibilityHint(revealed ? "Hide verse" : "Reveal verse")
                    .accessibilityAction { toggleAnswer() }
                    .activityBadge(for: verse)
                    .scaleEffect(centred ? 1 : source.width / width)
                    .scaleEffect(reduceMotion ? 1 : PackListLayout.liftedScale(
                        dragged: hypot(drag.width, drag.height), cardWidth: width))
                    .offset(x: centred ? 0 : source.midX - area.midX, y: centred ? 0 : source.midY - area.midY)
                    .offset(reduceMotion ? .zero : drag)
                    .opacity(!lifted && reduceMotion ? 0 : 1)
            }
            .contentShape(Rectangle())
            .simultaneousGesture(swipe(in: area))
            .overlay(alignment: .topLeading) {
                BarIconButton("Close reference", "xmark") { close() }
                    .padding(.leading, AppLayout.screenMargin)
                    .padding(.top, 8)
                .opacity(lifted ? 1 : 0)
            }
            .accessibilityAction(.escape) { close() }
            .onAppear { withAnimation(AppMotion.repeated) { lifted = true } }
        }
    }

    private func height(cardWidth: CGFloat) -> Double {
        guard lifted, !reduceMotion else { return 0 }
        return 1 - 0.6 * min(1, hypot(drag.width, drag.height) / cardWidth)
    }

    private func toggleAnswer() {
        guard lifted, drag == .zero else { return }
        HapticEngine.soft()
        revealed.toggle()
        if revealed { onReveal() }
    }

    private func swipe(in area: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .onChanged { value in
                if lifted { drag = value.translation }
            }
            .onEnded { value in
                guard lifted else { return }
                let seconds = PackListLayout.flickProjectionSeconds
                let projected = hypot(value.translation.width + value.velocity.width * seconds,
                                      value.translation.height + value.velocity.height * seconds)
                let here = CGPoint(x: area.midX + value.translation.width, y: area.midY + value.translation.height)
                let dismiss = PackListLayout.putsCardBack(projected: projected, area: area.size)
                let target = dismiss ? source : area
                let speed = PackListLayout.springVelocity(value.velocity, from: here,
                                                          to: CGPoint(x: target.midX, y: target.midY))
                if dismiss {
                    close(with: AppMotion.release(initialVelocity: speed),
                          landing: AppMotion.releaseLanding(initialVelocity: speed))
                } else {
                    withAnimation(AppMotion.settle(initialVelocity: speed)) { drag = .zero }
                }
            }
    }

    private func close(with motion: Animation = AppMotion.repeated,
                       landing: TimeInterval = AppMotion.repeatedLanding) {
        guard lifted else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + landing) { HapticEngine.closed() }
        // Let the card reach its exact list position before swapping back to the live row.
        withAnimation(motion, completionCriteria: .removed) {
            lifted = false
            drag = .zero
        } completion: {
            onClose()
        }
    }
}
