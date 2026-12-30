import SwiftUI

/// Previous / position slider / next, under the card in a test session.
struct VerseScrubberRow: View {
    let verseCount: Int
    @Binding var currentIndex: Int
    @Binding var isScrubbing: Bool
    /// Called when the user drags the slider to a new index (e.g. persist test session).
    var onScrubIndexChange: (() -> Void)?

    let onStepBack: () -> Void
    let onStepForward: () -> Void

    var body: some View {
        if verseCount > 1 {
            HStack(spacing: 12) {
                Button("Previous Verse", systemImage: "chevron.left", action: onStepBack)
                    .disabled(currentIndex == 0)
                track
                    .accessibilityElement()
                    .accessibilityLabel("Verse position")
                    .accessibilityValue("\(currentIndex + 1) of \(verseCount)")
                    .accessibilityAdjustableAction { move(to: Double(currentIndex + ($0 == .increment ? 1 : -1))) }
                Button("Next Verse", systemImage: "chevron.right", action: onStepForward)
                    .disabled(currentIndex >= verseCount - 1)
            }
            .buttonStyle(RoundButtonStyle())
        }
    }

    private static let thumb: CGFloat = 26

    private var track: some View {
        GeometryReader { geo in
            let room = max(1, geo.size.width - Self.thumb)
            ZStack(alignment: .leading) {
                Capsule().fill(AppColour.line).frame(height: 4)
                Circle()
                    .fill(AppColour.ink)
                    .frame(width: Self.thumb, height: Self.thumb)
                    .offset(x: room * CGFloat(currentIndex) / CGFloat(verseCount - 1))
                    .animation(AppMotion.control, value: currentIndex)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        isScrubbing = true
                        move(to: Double((drag.location.x - Self.thumb / 2) / room) * Double(verseCount - 1))
                    }
                    .onEnded { _ in
                        DispatchQueue.main.asyncAfter(deadline: .now() + AppMotion.settle) { isScrubbing = false }
                    }
            )
        }
        .frame(height: 44)
    }

    private func move(to value: Double) {
        guard abs(value - Double(currentIndex)) >= 0.6 else { return }
        let index = min(max(Int(value.rounded()), 0), verseCount - 1)
        guard index != currentIndex else { return }
        currentIndex = index
        onScrubIndexChange?()
        HapticEngine.light()
    }
}
