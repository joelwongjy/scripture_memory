import SwiftUI

// MARK: - Packs in Review

/// Dedicated screen for choosing which packs are included in Daily Review.
/// Every pack is on by default; this is the rarely-needed place to turn some off.
/// Each pack shows what it has waiting, like Anki's deck list.
struct PacksReviewView: View {
    @AppStorage(BibleVersion.storageKey) private var bibleVersion: BibleVersion = .niv84
    @ObservedObject private var store     = SRSStore.shared
    @ObservedObject private var packPrefs = PackPreferencesStore.shared
    @AppStorage(NewCardCap.amountKey) private var newCapAmount: Int        = NewCardCap.fallback.amount
    @AppStorage(NewCardCap.unitKey)   private var newCapUnit:   NewCapUnit = NewCardCap.fallback.unit
    @AppStorage(NewCardCap.dailyReviewCapKey) private var dailyReviewCap: Int = NewCardCap.dailyReviewCapDefault

    @ScaledMetric(relativeTo: .subheadline) private var columnWidth: CGFloat = 30
    @Environment(\.dynamicTypeSize) private var dynamicType

    private var packs: [Pack] { packPrefs.visible(from: bibleVersion.packs) }

    var body: some View {
        AppList {
            Group {
                let today = todaysReview
                AppSection(note: "All packs are reviewed by default. Turn one off to skip its verses in Daily Review.") {
                    if !dynamicType.isAccessibilitySize { columnHeadings }
                    ForEach(packs) { pack in
                        Toggle(isOn: Binding(
                            get: { store.isActive(pack.name) },
                            set: { store.setActive(pack.name, $0) }
                        )) {
                            if dynamicType.isAccessibilitySize {
                                VStack(alignment: .leading, spacing: 4) {
                                    label(pack, lines: 3)
                                    waiting(in: pack, today: today)
                                }
                            } else {
                                HStack(spacing: 0) {
                                    label(pack, lines: 2)
                                    waiting(in: pack, today: today)
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Packs in Review")
        .bareBackButton()
        .pageBar()
    }

    private func label(_ pack: Pack, lines: Int) -> some View {
        PackRowLabel(pack: pack, title: pack.shortName, showsBadge: true, titleLineLimit: lines) { EmptyView() }
    }

    /// New, Learn and Due over the pack rows' numbers, like the column titles
    /// on Anki's deck list. A hidden switch keeps the columns lined up.
    private var columnHeadings: some View {
        HStack(spacing: 8) {
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                ForEach(["New", "Learn", "Due"], id: \.self) { title in
                    Text(title).fixedSize().frame(width: columnWidth)
                }
            }
            Toggle("", isOn: .constant(true)).labelsHidden().hidden()
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(AppColour.grey)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 10, leading: AppLayout.screenMargin, bottom: 0, trailing: AppLayout.screenMargin))
        .accessibilityHidden(true)
    }

    /// New (blue), Learn (red) and Due (green), with zeros greyed as on Home.
    /// Each pack shows its share of today's actual review, so the rows add up
    /// to Home's counts and a switched-off pack shows nothing.
    private func waiting(in pack: Pack, today: [Verse]) -> some View {
        let keys = Set(pack.verses.map(\.srsKey))
        let mine = today.filter { keys.contains($0.srsKey) }
        let learnt = LearningStore.shared.learntKeys
        let new = mine.filter { store.state(for: $0) == nil && !learnt.contains($0.srsKey) }.count
        let learn = mine.filter { store.state(for: $0)?.phase == .learning }.count
        let review = mine.count - new - learn
        return Group {
            if dynamicType.isAccessibilitySize {
                Text("\(new) new, \(learn) learn, \(review) due").foregroundStyle(AppColour.grey)
            } else {
                HStack(spacing: 0) {
                    column(new, ReviewColor.new)
                    column(learn, ReviewColor.learn)
                    column(review, ReviewColor.due)
                }
            }
        }
        .font(.subheadline.weight(.semibold))
        .monospacedDigit()
        .opacity(store.isActive(pack.name) ? 1 : 0.4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(new) new, \(learn) learning, \(review) due")
    }

    private var todaysReview: [Verse] {
        SRSQueueBuilder.buildAllPacksSession(
            packs: store.activePacks(packs), store: store,
            newCap: NewCardCap(amount: newCapAmount, unit: newCapUnit),
            dailyReviewCap: dailyReviewCap)
    }

    private func column(_ value: Int, _ color: Color) -> some View {
        Text("\(value)")
            .foregroundStyle(value > 0 ? color : AppColour.grey)
            .frame(width: columnWidth)
    }
}
