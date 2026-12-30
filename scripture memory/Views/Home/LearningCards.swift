import SwiftUI

/// A verse resolved to its place in the visible packs.
struct LearningSpot {
    let verse: Verse
    let pack: Pack
    let indexInPack: Int
    /// Featured because the user pinned it, rather than being the learning cursor.
    let isPinned: Bool
}

/// Home's featured verse: the pinned one, else the current learning verse.
/// Tapping the verse opens its pack.
struct ContinueLearningCard: View {
    let spot: LearningSpot
    var fillsWidth = false
    let onOpen: () -> Void
    let onChangePin: () -> Void

    @ObservedObject private var learning = LearningStore.shared
    @Environment(\.dynamicTypeSize) private var dynamicType

    var body: some View {
        let v = spot.verse
        VStack(alignment: .leading, spacing: 12) {
            heading

            Button(action: onOpen) {
                GeometryReader { geo in
                    PouchVerseCard(verse: v, isLearnt: learning.isLearnt(v), width: geo.size.width) {
                        HStack(spacing: 3) {
                            Text("Read")
                                .fontWeight(.semibold)
                            Image(systemName: "chevron.right")
                                .imageScale(.small)
                                .fontWeight(.semibold)
                        }
                        .foregroundStyle(AppColour.ink)
                    }
                    .paperAppearance()
                }
                .aspectRatio(AppLayout.cardAspect, contentMode: .fit)
                .listCardShadow()
            }
            .buttonStyle(CardButtonStyle())
            .accessibilityLabel("Read \(v.book) \(v.reference)")
        }
        .frame(maxWidth: fillsWidth ? .infinity : PackListLayout.focalCardWidth(bodyTextSize: dynamicType.pointSize(of: .body)))
        .frame(maxWidth: .infinity)
    }

    private var heading: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(spot.isPinned ? "Pinned" : "Continue learning")
                    .font(.title2.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                Text("\(spot.indexInPack + 1) of \(spot.pack.verses.count) in \(spot.pack.shortName)")
                    .font(.subheadline)
                    .foregroundStyle(AppColour.grey)
            }
            Spacer(minLength: 0)
            Button(action: onChangePin) { RoundSymbol(name: spot.isPinned ? "pin.fill" : "pin") }
                .buttonStyle(CardButtonStyle())
                .accessibilityLabel(spot.isPinned ? "Change pinned verse" : "Pin a verse")
                .padding(.trailing, RoundSymbol.sideInset)
        }
    }
}

/// Shortcut back to the learning cursor, shown under the card while a different
/// verse is pinned, so it reads as its own action.
struct GoToCurrentVerseCard: View {
    let verse: Verse
    let onOpen: () -> Void

    var body: some View {
        Button {
            onOpen()
            HapticEngine.light()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "arrow.turn.down.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Go to current verse")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("\(verse.book) \(verse.reference)")
                        .font(.footnote)
                        .foregroundStyle(AppColour.grey)
                }
                Spacer(minLength: 8)
                RowChevron()
            }
            .padding(.horizontal, AppLayout.panelPadding)
            .padding(.vertical, AppLayout.panelRowPadding)
            .frame(maxWidth: .infinity)
            .floatingCard(radius: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Go to current verse, \(verse.book) \(verse.reference)")
    }
}

/// Replaces the learning card once every verse is learnt.
struct AllLearntCard: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 26))
                .foregroundStyle(AppColour.good)
            VStack(alignment: .leading, spacing: 2) {
                Text("Every verse learnt")
                    .font(.callout.weight(.semibold))
                Text("Keep them sharp in Daily Review below.")
                    .font(.footnote)
                    .foregroundStyle(AppColour.grey)
            }
            Spacer()
        }
        .padding(AppLayout.cardPadding)
        .frame(maxWidth: .infinity)
        .floatingCard()
    }
}
