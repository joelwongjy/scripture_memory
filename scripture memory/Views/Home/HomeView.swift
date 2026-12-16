import SwiftUI

/// The Home tab: streak, today's review, and the verse you're learning.
struct HomeView: View {

    @AppStorage(BibleVersion.storageKey)       private var bibleVersion: BibleVersion = .niv84

    @AppStorage(StudyMode.storageKey) private var studyMode: StudyMode = .firstLetter
    @AppStorage(StudyMode.flashcardsNoticeKey) private var flashcardsNoticeSeen = false

    @ObservedObject private var store     = SRSStore.shared
    @ObservedObject private var packPrefs = PackPreferencesStore.shared
    @ObservedObject private var learning  = LearningStore.shared

    @State private var cover: ActiveCover?
    @State private var showPinPicker = false
    @State private var windowSize: CGSize = .zero

    /// One full-screen presentation at a time (two `.fullScreenCover`s on one
    /// view conflict): the daily review or a pack.
    private enum ActiveCover: Identifiable {
        case review(TestSession)
        case pack(Pack, index: Int)
        var id: String {
            switch self {
            case .review(let s):          return "review-\(s.id)"
            case .pack(let p, let index): return "pack-\(p.id)-\(index)"
            }
        }
    }

    private var packs:       [Pack] { packPrefs.visible(from: bibleVersion.packs) }
    private var activePacks: [Pack] { store.activePacks(packs) }

    /// All visible verses in pack order: the learning sequence.
    private var ordered: [Verse] { Catalogue.verses(in: packs) }

    /// The verse Home features: the pinned one, else the learning cursor.
    private var featured: LearningSpot? {
        guard let d = learning.displayed(in: ordered) else { return nil }
        return spot(for: d.verse, isPinned: d.isPinned)
    }

    /// The learning cursor, ignoring any pin.
    private var current: LearningSpot? {
        guard let c = learning.current(in: ordered) else { return nil }
        return spot(for: c.verse, isPinned: false)
    }

    private func spot(for verse: Verse, isPinned: Bool) -> LearningSpot? {
        guard let pack  = packs.first(where: { $0.name == verse.packName }),
              let index = pack.verses.firstIndex(where: { $0.srsKey == verse.srsKey })
        else { return nil }
        return LearningSpot(verse: verse, pack: pack, indexInPack: index, isPinned: isPinned)
    }

    // MARK: - Body

    var body: some View {
        MountAfterFirstFrame {
            ScrollView { dashboard }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { windowSize = $0 }
        .defaultScrollAnchor(.top)
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Home")
        .analyticsScreen(.home)
        .navigationBarTitleDisplayMode(.large)
        .fullScreenCover(item: $cover) { c in
            switch c {
            case .review(let s): DailyReviewScreen(session: s, onFinished: { cover = nil })
            case .pack(let pack, let index): PouchView(pack: pack, startIndex: index)
            }
        }
        .sheet(isPresented: $showPinPicker) {
            PinVersePicker(packs: packs, pinnedKey: learning.pinnedKey,
                           onPick: { learning.pin($0) }, onUnpin: { learning.unpin() })
        }
    }

    private var isSideBySide: Bool {
        PackListLayout.homeIsSideBySide(contentWidth: windowSize.width - 2 * AppLayout.screenMargin,
                                        height: windowSize.height)
    }

    private var dashboard: some View {
        VStack(spacing: AppLayout.spacing) {
            NavigationLink { StreakView() } label: { HomeStreakCard() }
                .buttonStyle(CardButtonStyle())
            if isSideBySide {
                HStack(alignment: .top, spacing: AppLayout.spacing) {
                    dailyReview
                        .frame(maxWidth: .infinity)
                    learningCards
                        .frame(maxWidth: .infinity)
                }
                .padding(.top, 8)
            } else {
                dailyReview
                    .padding(.top, 8)
                learningCards
                    .padding(.top, 8)
            }
        }
        .padding(.horizontal, AppLayout.screenMargin)
        .padding(.top, 8)
        .padding(.bottom, 24)
        .readableColumn(isSideBySide ? .infinity : AppLayout.readableWidth)
    }

    private var dailyReview: some View {
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Daily Review")
                    .font(.title3.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                packsReviewLink
            }
            .padding(.horizontal, 20)
            DailyReviewCard(activePacks: activePacks) { cover = .review($0) }
            if !flashcardsNoticeSeen, studyMode != .flashcards {
                flashcardsNotice
            }
        }
    }

    private var flashcardsNotice: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "rectangle.stack")
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
                Text("Review without typing")
                    .font(.headline)
                Spacer(minLength: 0)
                Button { flashcardsNoticeSeen = true } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss Flashcards tip")
                .padding(.trailing, -12)
            }
            Text("In Daily Review, tap to reveal the verse and rate your recall. In Packs, tap a card to see the reference, then hold to reveal the verse.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                flashcardsNoticeSeen = true
                studyMode = .flashcards
                Analytics.log(.settingChanged(setting: "studyMode", value: studyMode.rawValue))
            } label: {
                Text("Use Flashcards")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityHint("Sets the study mode for Daily Review, Practice and Quiz. Change it anytime in Settings.")
        }
        .padding(.horizontal, AppLayout.panelPadding)
        .padding(.vertical, 4)
        .groupedPanel()
    }

    // MARK: - Learning

    @ViewBuilder
    private var learningCards: some View {
        if let spot = featured {
            ContinueLearningCard(
                spot: spot,
                onOpen: { openLearning(forceCurrent: false) },
                onChangePin: { showPinPicker = true },
                onUnpin: { learning.unpin() }
            )
            if spot.isPinned, !learning.isCurrent(spot.verse), let cursor = current {
                GoToCurrentVerseCard(verse: cursor.verse) {
                    openLearning(forceCurrent: true)
                }
            }
        } else if !ordered.isEmpty {
            AllLearntCard()
        }
    }

    /// `forceCurrent` opens the learning cursor even while another verse is
    /// pinned (the "Go to current verse" shortcut).
    private func openLearning(forceCurrent: Bool) {
        guard let spot = forceCurrent ? current : featured else { return }
        Analytics.log(.packOpened(pack: spot.pack.name, from: .homeCard))
        cover = .pack(spot.pack, index: spot.indexInPack)
    }

    // MARK: - Packs Link

    /// Low-emphasis link to "Packs in Review", on the section header like a
    /// "See All". Every pack is reviewed by default, so it's rarely changed.
    private var packsReviewLink: some View {
        NavigationLink {
            PacksReviewView()
        } label: {
            HStack(spacing: 4) {
                Text(packsLinkLabel)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
            }
            .font(.system(size: 15))
            .foregroundStyle(Color.accentColor)
            .contentShape(Rectangle().inset(by: -12))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Packs in review, \(packsLinkLabel)")
    }

    private var packsLinkLabel: String {
        let active = activePacks.count
        let total  = packs.count
        return active == total
            ? "All \(total) packs"
            : "\(active) of \(total) packs"
    }
}
