import SwiftUI

/// Home's daily review panel: how many cards are due, with Start, or the
/// caught-up state with when to come back.
///
/// Owns its own store observation and settings so its counts re-render when a
/// session or a Settings change moves them, even if Home's inputs didn't change.
struct DailyReviewCard: View {
    let activePacks: [Pack]
    let packsLabel: String
    var isTall = false
    let onStart: (TestSession) -> Void

    @ObservedObject private var store = SRSStore.shared

    @AppStorage(StudyMode.storageKey) private var studyMode: StudyMode = .firstLetter
    @AppStorage(NewCardCap.amountKey) private var newCapAmount: Int        = NewCardCap.fallback.amount
    @AppStorage(NewCardCap.unitKey)   private var newCapUnit:   NewCapUnit = NewCardCap.fallback.unit
    @AppStorage(NewCardCap.dailyReviewCapKey) private var dailyReviewCap: Int = NewCardCap.dailyReviewCapDefault
    /// Not read directly; observed so the counts update when the setting flips.
    @AppStorage(SRSQueueBuilder.NewCardPolicy.reviewsKnownKey)
    private var reviewsKnownVerses = SRSQueueBuilder.NewCardPolicy.reviewsKnownDefault

    private var newCap: NewCardCap { NewCardCap(amount: newCapAmount, unit: newCapUnit) }

    @State private var appeared = false

    var body: some View {
        panel(dueCounts())
    }

    private func panel(_ counts: DueCounts) -> some View {
        VStack(spacing: 16) {
            if activePacks.isEmpty {
                noActivePacks
            } else if counts.total > 0 {
                due(counts)
            } else {
                caughtUp(counts)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: isTall ? .infinity : nil)
        .padding(16)
        .floatingCard()
    }

    // MARK: - States

    private var noActivePacks: some View {
        HStack(spacing: 12) {
            Image(systemName: "square.stack.3d.up.slash")
                .font(.system(size: 26))
                .foregroundStyle(AppColour.grey)
            VStack(alignment: .leading, spacing: 2) {
                Text("No active packs")
                    .font(.callout.weight(.semibold))
                Text("Turn on a pack to start your daily review.")
                    .font(.footnote)
                    .foregroundStyle(AppColour.grey)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            packsLink
        }
    }

    /// Anki's three counts, in Anki's colours and words, over one Start button.
    private func due(_ counts: DueCounts) -> some View {
        let action = studyMode == .flashcards ? "Review with Flashcards" : "Start review"
        return VStack(spacing: 16) {
            if isTall {
                PackFan(packs: counts.packs, width: 140)
                    .frame(maxHeight: .infinity)
            }
            let fan: CGFloat? = isTall ? nil : 78
            ViewThatFits(in: .horizontal) {
                summary(counts, fan: fan) { HStack(spacing: 8) { tally(counts) } }
                summary(counts, fan: fan.map { $0 * 0.75 }) { HStack(spacing: 8) { tally(counts) } }
                summary(counts, fan: fan) { VStack(alignment: .leading, spacing: 2) { tally(counts) } }
            }
            Button(action: start) { Text(action) }
                .buttonStyle(InkButtonStyle())
                .accessibilityLabel("\(action), \(counts.total) \(counts.total == 1 ? "card" : "cards")")
        }
    }

    private func summary(_ counts: DueCounts, fan: CGFloat?, @ViewBuilder tally: () -> some View) -> some View {
        HStack(spacing: 10) {
            if let fan { PackFan(packs: counts.packs, width: fan) }
            VStack(alignment: .leading, spacing: 4) {
                title("Daily review")
                tally()
            }
            .layoutPriority(1)
            Spacer(minLength: 0)
            packsLink
        }
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .font(.title3.weight(.bold))
            .accessibilityAddTraits(.isHeader)
    }

    private var packsLink: some View {
        NavigationLink { PacksReviewView() } label: { RoundSymbol(name: "slider.horizontal.3") }
            .buttonStyle(CardButtonStyle())
            .accessibilityLabel("Packs in review, \(packsLabel)")
            .padding(.trailing, RoundSymbol.sideInset)
    }

    @ViewBuilder private func tally(_ counts: DueCounts) -> some View {
        count("new",   counts.newToday, color: ReviewColor.new,   hint: ReviewCountHint.new)
        count("learn", counts.learning, color: ReviewColor.learn, hint: ReviewCountHint.learn)
        count("due",   counts.review,   color: ReviewColor.due,   hint: ReviewCountHint.due)
    }

    private func count(_ label: String, _ value: Int, color: Color, hint: String) -> some View {
        HStack(spacing: 3) {
            Text("\(value)")
                .fontWeight(.semibold)
                .foregroundStyle(value > 0 ? color : AppColour.grey)
                .contentTransition(.numericText())
            Text(label)
                .foregroundStyle(AppColour.grey)
        }
        .font(.subheadline)
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityHint(hint)
    }

    @ViewBuilder private func caughtUp(_ counts: DueCounts) -> some View {
        if isTall {
            VStack(spacing: 10) {
                caughtUpSeal(size: 52)
                caughtUpText(counts, alignment: .center)
                packsLink
            }
            .frame(maxWidth: 280, maxHeight: .infinity)
            .frame(maxWidth: .infinity)
        } else {
            HStack(spacing: 12) {
                caughtUpSeal(size: 30)
                caughtUpText(counts, alignment: .leading)
                Spacer(minLength: 0)
                packsLink
            }
            .padding(.vertical, 6)
        }
    }

    private func caughtUpSeal(size: CGFloat) -> some View {
        Image(systemName: "checkmark.seal.fill")
            .font(.system(size: size))
            .foregroundStyle(AppColour.good)
            .symbolEffect(.bounce, options: .nonRepeating, value: appeared)
            .onAppear { appeared = true }
    }

    private func caughtUpText(_ counts: DueCounts, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(store.reviewedToday() > 0 ? "Done for today" : "All caught up")
                .font(.title3.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            Text(caughtUpMessage(counts))
                .font(.subheadline)
                .foregroundStyle(AppColour.grey)
                .multilineTextAlignment(alignment == .center ? .center : .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Whichever comes back soonest: a card due later today, the next batch of
    /// new verses, or the next scheduled review, or today's limit.
    private func caughtUpMessage(_ counts: DueCounts) -> String {
        let now      = Date()
        let next     = nextDue(after: now)
        let tomorrow = Calendar.current.startOfDay(for: now).addingTimeInterval(SRSStore.secondsPerDay)

        if counts.overLimit > 0 {
            return "You've reached today's limit of \(dailyReviewCap) reviews. "
                + "\(counts.overLimit) more \(counts.overLimit == 1 ? "is" : "are") waiting for tomorrow."
        }

        if let next, next < tomorrow {
            return "Your next review is in \(formatRelative(next))."
        }
        // A weekly cap doesn't reset at midnight, so don't say it does.
        if counts.newCandidates > 0 && newCap.amount > 0 {
            let n    = min(newCap.amount, counts.newCandidates)
            let when = newCap.unit == .day ? "tomorrow" : "next week"
            return n == 1
                ? "Come back \(when) for a new verse."
                : "Come back \(when) for \(n) new verses."
        }
        if let next {
            return "Your next review is in \(formatRelative(next))."
        }
        // New verses remain, but the new-verse limit is zero.
        if counts.newCandidates > 0 {
            return "Raise your daily new verses in Settings to keep going."
        }
        return "You've reviewed every verse in your active packs."
    }

    // MARK: - Counts

    private struct DueCounts {
        var learning      = 0
        var review        = 0
        var newToday      = 0
        /// All unscheduled cards, not just today's share.
        var newCandidates = 0
        /// Reviews waiting that today's limit holds back.
        var overLimit     = 0
        var packs: [Pack] = []
        var total: Int { learning + review + newToday }
    }

    /// Counts the very cards Start would serve, so the number and the session agree.
    private func dueCounts() -> DueCounts {
        let now = Date()
        let policy = SRSQueueBuilder.NewCardPolicy.current
        var counts = DueCounts()
        let served = SRSQueueBuilder.reviewCards(packs: activePacks, store: store,
                                                 dailyReviewCap: dailyReviewCap,
                                                 policy: policy, now: now)
        counts.learning = served.filter { store.state(for: $0)?.phase == .learning }.count
        counts.review   = served.count - counts.learning
        let session = SRSQueueBuilder.buildAllPacksSession(packs: activePacks, store: store, newCap: newCap,
                                                           dailyReviewCap: dailyReviewCap, policy: policy, now: now)
        let cards = Dictionary(grouping: session, by: \.packName).mapValues(\.count)
        counts.packs = activePacks.filter { cards[$0.name] != nil }.sorted { cards[$0.name, default: 0] > cards[$1.name, default: 0] }
        counts.newCandidates = activePacks.reduce(0) { $0 + policy.fresh(in: $1.verses, store: store).count }
        counts.newToday = min(SRSQueueBuilder.globalNewRemaining(store: store, newCap: newCap, now: now),
                              counts.newCandidates)
        let unlimited = SRSQueueBuilder.reviewCards(packs: activePacks, store: store,
                                                    dailyReviewCap: .max, policy: policy, now: now)
        counts.overLimit = unlimited.count - served.count
        return counts
    }

    private func nextDue(after now: Date) -> Date? {
        activePacks.flatMap(\.verses)
            .compactMap { store.state(for: $0)?.due }
            .filter { $0 > now }
            .min()
    }

    private func formatRelative(_ date: Date) -> String {
        let dt = date.timeIntervalSince(Date())
        if dt <= 0 { return "now" }
        if dt < 60 { return "<1m" }
        if dt < 3_600 { return "\(Int(dt / 60))m" }
        if dt < SRSStore.secondsPerDay { return "\(Int(dt / 3_600))h" }
        let days = Int(dt / SRSStore.secondsPerDay)
        return days == 1 ? "1 day" : "\(days) days"
    }

    private func start() {
        guard let session = TestSession.dailyReview(activePacks: activePacks, newCap: newCap,
                                                    dailyReviewCap: dailyReviewCap) else { return }
        TestSessionViewModel.clearPersistedProgress(for: .srs)
        onStart(session)
    }
}
