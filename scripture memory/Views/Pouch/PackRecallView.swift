import SwiftUI

/// A reference lifted from its place in the pack. A hold checks the words,
/// while dragging the card or its backdrop puts it back in the list.
struct PackRecallView<ListCard: View>: View {
    let verse: Verse
    let source: CGRect
    let onReveal: () -> Void
    let onClose: () -> Void
    @ViewBuilder let listCard: () -> ListCard

    @ObservedObject private var reviews = SRSStore.shared
    @AppStorage("pouch.didReveal.v1") private var didReveal = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var holding = false
    @State private var accessibleAnswer = false
    @State private var lifted = false
    @State private var drag = CGSize.zero

    private var showing: Bool { accessibleAnswer || (holding && drag == .zero) }

    var body: some View {
        GeometryReader { geo in
            let area = geo.frame(in: .global)
            let fitting = PackListLayout.liftedWidth(
                listWidth: source.width, focalWidth: AppLayout.studyColumnWidth - 2 * AppLayout.screenMargin,
                area: area.size, aspect: PouchMetrics.cardAspect, margin: AppLayout.screenMargin)
            let width = max(1, min(fitting, (area.height - 76) * PouchMetrics.cardAspect))
            let activity = reviews.activityLabel(for: verse)
            let centred = lifted || reduceMotion
            ZStack {
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()
                    .opacity(lifted ? 1 : 0)
                    .onTapGesture { close() }
                    .accessibilityHidden(true)

                PackRecallCard(verse: verse, width: width, revealed: showing)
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
                    .gesture(hold)
                    .accessibilityElement(children: .ignore)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel(showing ? "\(verse.spokenHeading). \(verse.verse)" : "\(verse.book) \(verse.reference)")
                    .accessibilityValue(activity ?? "")
                    .accessibilityHint(showing ? "Hide verse" : "Reveal verse")
                    .accessibilityAction { accessibleAnswer.toggle() }
                    .overlay(alignment: .bottom) {
                        VStack(spacing: 4) {
                            if let activity { Text(activity) }
                            if !didReveal { Text("Hold the card to reveal the verse") }
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                        .alignmentGuide(.bottom) { _ in -12 }
                        .opacity(lifted && drag == .zero ? 1 : 0)
                        .allowsHitTesting(false)
                    }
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
                Button { close() } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.medium))
                        .frame(width: 30, height: 30)
                }
                .buttonBorderShape(.circle)
                .systemGlassButton()
                .accessibilityLabel("Close reference")
                .padding(.horizontal, AppLayout.screenMargin)
                .padding(.top, 8)
                .opacity(lifted ? 1 : 0)
            }
            .accessibilityAction(.escape) { close() }
            .onAppear { withAnimation(AppMotion.repeated) { lifted = true } }
            .onChange(of: showing) { _, visible in
                guard visible, lifted else { return }
                if !didReveal { didReveal = true }
                onReveal()
            }
        }
    }

    private var hold: some Gesture {
        LongPressGesture(minimumDuration: 0.12, maximumDistance: 10)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .updating($holding) { value, held, _ in
                if case .second(true, _) = value { held = true }
            }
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
                    close(with: AppMotion.release(initialVelocity: speed))
                } else {
                    withAnimation(AppMotion.settle(initialVelocity: speed)) { drag = .zero }
                }
            }
    }

    private func close(with motion: Animation = AppMotion.repeated) {
        guard lifted else { return }
        // Let the card reach its exact list position before swapping back to the live row.
        withAnimation(motion, completionCriteria: .removed) {
            lifted = false
            drag = .zero
        } completion: {
            onClose()
        }
    }
}
