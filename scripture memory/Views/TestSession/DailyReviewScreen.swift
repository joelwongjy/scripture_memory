import SwiftUI

/// Today's review from start to finish: the cards, another look at any you
/// missed, then a short summary before you're back on Home.
///
/// A missed card goes back into learning a few minutes out. Like Anki, it comes
/// round again before the review ends rather than turning up on Home later.
struct DailyReviewScreen: View {
    let onFinished: () -> Void

    @State private var session: TestSession
    @State private var firstRound: [SRSGrade] = []
    @State private var finished = false
    private let reviewedPacks: [Pack]

    init(session: TestSession, onFinished: @escaping () -> Void) {
        _session = State(initialValue: session)
        self.onFinished = onFinished
        let keys = Set(session.verses.map(\.srsKey))
        reviewedPacks = BibleVersion.saved().packs
            .map { pack in (pack: pack, count: pack.verses.filter { keys.contains($0.srsKey) }.count) }
            .filter { $0.count > 0 }
            .sorted { $0.count > $1.count }
            .prefix(3).map(\.pack)
    }

    var body: some View {
        ZStack {
            if finished {
                ReviewCompleteView(packs: reviewedPacks, grades: firstRound, onContinue: onFinished)
                    .transition(.opacity)
            } else {
                TestSessionView(session: session, onSessionEnded: onFinished, onRoundEnded: roundEnded)
                    .id(session.id)
                    .transition(.opacity)
            }
        }
        .animation(AppMotion.content, value: finished)
        .animation(AppMotion.content, value: session.id)
    }

    private func roundEnded(_ grades: [SRSGrade], _ missed: [Verse]) {
        if session.round == 1 { firstRound = grades }
        if missed.isEmpty {
            HapticEngine.success()
            finished = true
        } else {
            session = TestSession(verses: missed, kind: .srs, round: session.round + 1)
        }
    }
}

/// The end of a review: what you did, your streak, and what's waiting tomorrow.
struct ReviewCompleteView: View {
    let packs: [Pack]
    let grades: [SRSGrade]
    let onContinue: () -> Void

    @AppStorage(BibleVersion.storageKey) private var bibleVersion: BibleVersion = .niv84
    @AppStorage(NewCardCap.amountKey) private var newCapAmount: Int        = NewCardCap.fallback.amount
    @AppStorage(NewCardCap.unitKey)   private var newCapUnit:   NewCapUnit = NewCardCap.fallback.unit
    @AppStorage(NewCardCap.dailyReviewCapKey) private var dailyReviewCap: Int = NewCardCap.dailyReviewCapDefault
    @ObservedObject private var streak = StreakStore.shared

    @State private var appeared = false

    private var remembered: Int { grades.filter { $0 != .again }.count }
    private var percent: Int { grades.isEmpty ? 0 : Int((Double(remembered) / Double(grades.count) * 100).rounded()) }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                    PackFan(packs: packs, width: 150)
                        .scaleEffect(appeared || AppMotion.reduceMotion ? 1 : 0.8)
                        .padding(.bottom, 36)
                    Text("Review complete")
                        .font(.title.weight(.bold))
                    Text(tomorrowLine)
                        .font(.body)
                        .foregroundStyle(AppColour.grey)
                        .multilineTextAlignment(.center)
                        .padding(.top, 6)
                        .padding(.horizontal, 32)

                    StatRow(stats: [
                        (grades.count == 1 ? "card" : "cards", "\(grades.count)"),
                        ("remembered", "\(percent)%"),
                        ("day streak", "\(streak.current)"),
                    ])
                    .padding(.top, 32)
                    .padding(.horizontal, AppLayout.screenMargin)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared || AppMotion.reduceMotion ? 0 : 12)

                }
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            PrimaryActionButton(title: "Continue", action: onContinue)
                .padding(.horizontal, AppLayout.screenMargin)
                .padding(.vertical, 24)
        }
        .readableColumn(520)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColour.page.ignoresSafeArea())
        .task {
            withAnimation(AppMotion.movement.delay(0.05)) { appeared = true }
        }
    }

    /// What tomorrow's review will hold, counted the way Home will count it.
    private var tomorrowLine: String {
        let cal = Calendar.current
        guard let endOfTomorrow = cal.date(byAdding: .day, value: 2, to: cal.startOfDay(for: Date()))?
                .addingTimeInterval(-1) else { return "" }
        let store = SRSStore.shared
        let active = store.activePacks(PackPreferencesStore.shared.visible(from: bibleVersion.packs))
        let n = SRSQueueBuilder.dueSummary(activePacks: active, store: store,
                                           newCap: NewCardCap(amount: newCapAmount, unit: newCapUnit),
                                           dailyReviewCap: dailyReviewCap, now: endOfTomorrow).total
        switch n {
        case 0:  return "That's everything for now. Nothing is due tomorrow."
        case 1:  return "That's it for today. 1 card is waiting tomorrow."
        default: return "That's it for today. \(n) cards are waiting tomorrow."
        }
    }
}
