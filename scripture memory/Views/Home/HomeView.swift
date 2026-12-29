import SwiftUI

/// The Home tab: the verse you're learning, today's review, and testing each other.
struct HomeView: View {

    @AppStorage(BibleVersion.storageKey)       private var bibleVersion: BibleVersion = .niv84

    @AppStorage(StudyMode.storageKey) private var studyMode: StudyMode = .firstLetter
    @AppStorage(StudyMode.flashcardsNoticeKey) private var flashcardsNoticeSeen = false
    @AppStorage(AppIconManager.noticeKey)      private var appIconNoticeSeen    = false

    @ObservedObject private var store     = SRSStore.shared
    @ObservedObject private var packPrefs = PackPreferencesStore.shared
    @ObservedObject private var learning  = LearningStore.shared
    @ObservedObject private var appIcon   = AppIconManager.shared

    @State private var cover: ActiveCover?
    @State private var showPinPicker = false
    @State private var windowSize: CGSize = .zero

    /// One full-screen presentation at a time (two `.fullScreenCover`s on one
    /// view conflict): the daily review or a pack.
    private enum ActiveCover: Identifiable {
        case review(TestSession)
        case pack(Pack, index: Int)
        case contest, verseDraw
        var id: String {
            switch self {
            case .review(let s):          return "review-\(s.id)"
            case .pack(let p, let index): return "pack-\(p.id)-\(index)"
            case .contest:                return "contest"
            case .verseDraw:              return "verseDraw"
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
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink { StreakView() } label: { StreakBadge() }
            }
        }
        .fullScreenCover(item: $cover) { c in
            switch c {
            case .review(let s): DailyReviewScreen(session: s, onFinished: { cover = nil })
            case .pack(let pack, let index): PouchView(pack: pack, startIndex: index)
            case .contest: ContestView()
            case .verseDraw: VerseDrawView(packs: packs)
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
            if isSideBySide {
                HStack(alignment: .top, spacing: AppLayout.spacing) {
                    learningCards
                        .frame(maxWidth: .infinity)
                    dailyReview
                        .frame(maxWidth: .infinity)
                }
            } else {
                learningCards
                dailyReview
                    .padding(.top, 8)
            }
            if !packs.isEmpty {
                GroupCard(onContest: { cover = .contest }, onDraw: { cover = .verseDraw })
                    .padding(.top, 8)
            }
            if !flashcardsNoticeSeen, studyMode != .flashcards {
                flashcardsNotice
            }
            if showAppIconNotice {
                appIconNotice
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
            Text(StudyMode.flashcards.instructions)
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

    private var showAppIconNotice: Bool {
        !appIconNoticeSeen && !appIcon.matchCurrentPack && appIcon.activeIcon == .default
    }

    private static let sampleIcons: [(option: AppIconOption, angle: Double, yOffset: CGFloat, scale: CGFloat, z: Double)] = [
        (.fiveAssurances, -6, 5,   0.95, 1),
        (.dep2,           -3, 1.5, 0.98, 2),
        (.pouchDark,       0, 0,   1.04, 3),
        (.dep6,            3, 1.5, 0.98, 2),
        (.tms180S1,        6, 5,   0.95, 1),
    ]

    private var appIconNotice: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text("Change your app icon")
                    .font(.headline)
                Spacer(minLength: 0)
                Button { appIconNoticeSeen = true } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss App Icon tip")
                .padding(.trailing, -12)
            }

            HStack(spacing: 8) {
                ForEach(Array(Self.sampleIcons.enumerated()), id: \.offset) { _, item in
                    Image(item.option.previewAssetName)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(Color(.separator).opacity(0.35), lineWidth: 0.5)
                        )
                        .shadow(color: .black.opacity(0.14), radius: 4, y: 2)
                        .scaleEffect(item.scale)
                        .rotationEffect(.degrees(item.angle))
                        .offset(y: item.yOffset)
                        .zIndex(item.z)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 6)
            .padding(.bottom, 16)
            .accessibilityHidden(true)

            Text("Pick any pack cover, or match the pack you’re learning.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            NavigationLink {
                AppIconPickerView()
            } label: {
                HStack(spacing: 4) {
                    Text("Choose App Icon")
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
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
                onChangePin: { showPinPicker = true }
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
