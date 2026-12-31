import SwiftUI

// MARK: - Flashcard Style

extension View {
    /// The printed card: paper stock with near-square corners, a soft shadow,
    /// on light paper unless the Cards setting says otherwise.
    func flashcardStyle() -> some View {
        let shape = RoundedRectangle(cornerRadius: 2, style: .continuous)
        return self
            .padding(AppLayout.cardPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(PaperFace())
            .clipShape(shape)
            .shadow(color: .black.opacity(0.08), radius: 10, x: 0, y: 4)
            .contentShape(shape)
            .paperAppearance()
    }
}

/// The footer shared by the two typing surfaces.
struct StudyCardFooter: View {
    let label: String?
    let isCurrent: Bool
    var scale: CGFloat = 1

    private var growth: CGFloat { TypeScale.small(max(1, scale)) }

    var body: some View {
        HStack(spacing: 6) {
            if let label {
                Text(label)
                    .font(.system(size: 12.5 * growth, weight: .medium))
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(growth > 1 ? 0.5 : 0.8)
            }
            Spacer(minLength: 8)
            if isCurrent {
                HStack(spacing: 3) {
                    Image(systemName: "bookmark.fill").font(.system(size: 8 * growth, weight: .bold))
                    Text("Current").font(.system(size: 9 * growth, weight: .bold)).lineLimit(1).fixedSize()
                }
                .foregroundStyle(AppColour.onInk)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(AppColour.ink))
                .accessibilityLabel("Current verse")
            }
        }
    }
}
