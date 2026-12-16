import Foundation
import Combine

/// Persists per-card SRS state and the "new cards introduced today" counter.
///
/// **Storage:** built-in cards in `ProgressStorage` (iCloud key-value store with a
/// local mirror, last-writer-wins); every other card in `OwnPackFile`.
@MainActor
final class SRSStore: ObservableObject {

    static let shared = SRSStore(storage: .shared)

    /// One day, in seconds — the unit every due-date and streak calculation counts in.
    static let secondsPerDay: TimeInterval = 86_400

    /// Card state map, keyed by `Verse.srsKey`.
    @Published private(set) var states: [String: SRSCardState] = [:]

    /// Per-day, per-pack count of new cards introduced (so we don't exceed the cap).
    /// Outer key is `yyyy-MM-dd` (device-local). Inner key is pack name.
    @Published private(set) var dailyNewByDate: [String: [String: Int]] = [:]

    /// Review cards answered per day, by key. Outer key is `yyyy-MM-dd`.
    @Published private(set) var reviewedByDate: [String: Set<String>] = [:]

    /// Packs the user has turned OFF for review. Opt-OUT model: every pack is
    /// active by default (users learn all packs in order), so we only persist
    /// the exceptions. New packs are therefore active automatically.
    @Published private(set) var inactivePackNames: Set<String> = []

    private let storage: ProgressStorage

    // A practice date is independent of the schedule. Unrated verses stay new.
    @Published private(set) var lastPractised: [String: Date] = [:]
    private static let practiceKey = "study.lastPractised.v1"
    private static let statesKey        = "srs.cardStates.v1"
    private static let dailyNewKey      = "srs.dailyNewByDate.v1"
    private static let inactivePacksKey = "srs.inactivePackNames.v1"
    private static let reviewedKey      = "srs.reviewedByDate.v1"
    private static let allKeys = [practiceKey, statesKey, dailyNewKey, inactivePacksKey, reviewedKey]

    private init(storage: ProgressStorage) {
        self.storage = storage
        load()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(externalChange(_:)),
            name: ProgressStorage.didChangeExternally,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(ownFileChanged(_:)),
            name: OwnPackFile.didChange,
            object: nil
        )
        let stored = storage.decode([String: SRSCardState].self, forKey: Self.statesKey) ?? [:]
        if stored.keys.contains(where: { !Self.bundledKeys.contains($0) }) { persist() }
    }

    private static let bundledKeys: Set<String> = Set((packsNIV84 + packsNIV11).flatMap { $0.verses.compactMap(\.cardUid) })

    // MARK: - Public Queries

    func state(for verse: Verse) -> SRSCardState? { states[verse.srsKey] }

    func activityLabel(for verse: Verse) -> String? {
        let key = verse.srsKey
        return SRSCardState.activityLabel(reviewed: states[key]?.lastReviewed, practised: lastPractised[key])
    }

    func recordPractice(_ dates: [String: Date]) {
        guard !dates.isEmpty else { return }
        lastPractised.merge(dates, uniquingKeysWith: max)
        storage.encode(lastPractised, forKey: Self.practiceKey)
    }

    /// Cards among `verses` that are due now (or earlier).
    func dueCards(in verses: [Verse], now: Date = Date()) -> [Verse] {
        verses.filter { v in
            guard let s = states[v.srsKey] else { return false }
            return s.due <= now
        }
    }

    /// Total new cards introduced today across ALL packs.
    /// This is what a per-day new-card cap gates against.
    func newIntroducedToday(now: Date = Date()) -> Int {
        dailyNewByDate[Self.dayKey(now)]?.values.reduce(0, +) ?? 0
    }

    /// The same total over the calendar week holding `now` — the week the streak
    /// strip already draws, so "2 this week" means the week the user can see.
    ///
    /// Summed from the per-day buckets rather than counted separately: the daily
    /// record is already the source of truth, so a cap switched between day and
    /// week can't end up disagreeing with itself.
    func newIntroducedThisWeek(now: Date = Date()) -> Int {
        Self.weekDayKeys(containing: now).reduce(0) { total, key in
            total + (dailyNewByDate[key]?.values.reduce(0, +) ?? 0)
        }
    }

    /// Review cards answered on `now`'s day: what the daily review limit counts.
    func reviewedToday(now: Date = Date()) -> Int {
        reviewedByDate[Self.dayKey(now)]?.count ?? 0
    }

    /// Introduced in `unit`'s current period.
    func newIntroduced(in unit: NewCapUnit, now: Date = Date()) -> Int {
        unit == .day ? newIntroducedToday(now: now) : newIntroducedThisWeek(now: now)
    }

    /// Day keys for the calendar week containing `date`, using the locale's own
    /// first weekday so the week starts where the user already sees it start.
    static func weekDayKeys(containing date: Date) -> [String] {
        let cal = Calendar.current
        guard let week = cal.dateInterval(of: .weekOfYear, for: date) else {
            return [dayKey(date)]
        }
        return (0..<7).compactMap { offset in
            cal.date(byAdding: .day, value: offset, to: week.start).map(dayKey)
        }
    }

    // MARK: - Active Packs

    /// The packs in `packs` that are in daily review, in the same order.
    func activePacks(_ packs: [Pack]) -> [Pack] {
        packs.filter { isActive($0.name) }
    }

    func isActive(_ packName: String) -> Bool {
        !inactivePackNames.contains(packName)
    }

    func setActive(_ packName: String, _ active: Bool) {
        if active { inactivePackNames.remove(packName) }
        else      { inactivePackNames.insert(packName) }
        persist()
    }

    func importStates(_ incoming: [SRSCardState]) {
        guard !incoming.isEmpty else { return }
        for state in incoming {
            let existing = states[state.key]
            let existingSeen = existing?.lastReviewed ?? .distantPast
            if existing == nil || (state.lastReviewed ?? .distantPast) > existingSeen {
                states[state.key] = state
            }
        }
        persist()
    }

    func renamePack(from oldName: String, to newName: String) {
        guard inactivePackNames.remove(oldName) != nil else { return }
        inactivePackNames.insert(newName)
        persist()
    }

    // MARK: - Mutation

    /// Grades a card. Creates initial state if none exists.
    ///
    /// A first grade on a brand-new card bumps the new-card counter. A first grade
    /// on a card the user `alreadyKnew` (learnt before their starting point — see
    /// `NewCardPolicy`) seeds it straight into review instead, and doesn't count
    /// as a new card: it was never one.
    @discardableResult
    func grade(verse: Verse, grade: SRSGrade, alreadyKnew: Bool = false, now: Date = Date()) -> SRSCardState {
        let key = verse.srsKey
        let isFirstGrade = (states[key] == nil)
        let prior = states[key] ?? Self.initialState(key: key, alreadyKnew: alreadyKnew, now: now)
        let next = updateSRS(state: prior, grade: grade, now: now)
        states[key] = next

        if isFirstGrade && !alreadyKnew && !verse.packName.isEmpty {
            bumpDailyNew(packName: verse.packName, now: now)
        }
        if prior.phase == .review {
            reviewedByDate[Self.dayKey(now), default: []].insert(key)
        }
        persist()
        return next
    }

    /// The state a never-graded card is graded *from*.
    static func initialState(key: String, alreadyKnew: Bool, now: Date) -> SRSCardState {
        alreadyKnew ? .knownCard(key: key, now: now) : .newCard(key: key, now: now)
    }

    /// Re-grade a card from a KNOWN pre-grade state. Used when the user swipes
    /// back to a card already graded this session and picks a different grade —
    /// the new schedule is computed from the original state, not the
    /// already-advanced one (so re-grading doesn't compound).
    /// Daily-new counter is NOT bumped (the bump happened on the first grade).
    @discardableResult
    func regrade(verse: Verse, grade: SRSGrade, from priorState: SRSCardState, now: Date = Date()) -> SRSCardState {
        let next = updateSRS(state: priorState, grade: grade, now: now)
        states[verse.srsKey] = next
        persist()
        return next
    }

    /// Revert a single card to a known prior state — the review **Undo**. A `nil`
    /// prior state means the card was brand-new, so its state is removed entirely;
    /// when `wasNewlyIntroduced`, today's consumed new-card slot is also given back
    /// so the undo doesn't leave the daily counter inflated.
    /// `wasReview` gives back today's review slot too.
    func revert(verse: Verse, to priorState: SRSCardState?, wasNewlyIntroduced: Bool,
                wasReview: Bool = false, now: Date = Date()) {
        let key = verse.srsKey
        if wasReview { reviewedByDate[Self.dayKey(now)]?.remove(key) }
        if let priorState {
            states[key] = priorState
        } else {
            states.removeValue(forKey: key)
        }
        if wasNewlyIntroduced, !verse.packName.isEmpty {
            unbumpDailyNew(packName: verse.packName, now: now)
        }
        persist()
    }

    /// Puts a verse the user has just marked learnt into review, unless it
    /// already has a schedule.
    func scheduleLearnt(_ verse: Verse, now: Date = Date()) {
        let key = verse.srsKey
        guard !key.isEmpty, states[key] == nil else { return }
        states[key] = .justLearnt(key: key, now: now)
        persist()
    }

    /// Undoes `scheduleLearnt`: drops the schedule if it was never reviewed.
    func unscheduleLearnt(_ verse: Verse) {
        let key = verse.srsKey
        guard states[key]?.isUngraded == true else { return }
        states.removeValue(forKey: key)
        persist()
    }

    /// Only forget the deleted personal IDs. A reference can belong to several cards.
    func removeDeletedCards(_ ids: Set<String>) {
        var removed = ids.subtracting(Self.bundledKeys)
        for pack in UserPackStore.packs { removed.subtract(pack.verses.map(\.srsKey)) }
        guard !removed.isEmpty else { return }
        if removed.contains(where: { lastPractised[$0] != nil }) {
            lastPractised = lastPractised.filter { !removed.contains($0.key) }
            storage.encode(lastPractised, forKey: Self.practiceKey)
        }
        guard removed.contains(where: { states[$0] != nil }) else { return }
        states = states.filter { !removed.contains($0.key) }
        reviewedByDate = reviewedByDate.mapValues { $0.subtracting(removed) }
        persist()
    }

    /// Wipe all SRS state.
    /// Inactive-pack choices are preserved — they're a UI preference, not progress.
    func resetAll() {
        lastPractised = [:]
        storage.encode(lastPractised, forKey: Self.practiceKey)
        states = [:]
        dailyNewByDate = [:]
        reviewedByDate = [:]
        persist()
    }

    // MARK: - Daily Counter

    private func bumpDailyNew(packName: String, now: Date) {
        let day = Self.dayKey(now)
        var perPack = dailyNewByDate[day] ?? [:]
        perPack[packName, default: 0] += 1
        dailyNewByDate[day] = perPack
    }

    /// Undo a `bumpDailyNew` — returns a consumed slot when a brand-new card's
    /// first grade is reverted via `revert`. Floors at zero.
    private func unbumpDailyNew(packName: String, now: Date) {
        let day = Self.dayKey(now)
        guard var perPack = dailyNewByDate[day], let count = perPack[packName], count > 0 else { return }
        perPack[packName] = count - 1
        dailyNewByDate[day] = perPack
    }

    /// Trim daily-new counts older than 14 days so the dictionary doesn't grow unbounded.
    private func pruneDailyNew(now: Date = Date()) {
        let cutoff = Calendar.current.date(byAdding: .day, value: -14, to: now) ?? now
        let cutoffKey = Self.dayKey(cutoff)
        dailyNewByDate = dailyNewByDate.filter { $0.key >= cutoffKey }
        reviewedByDate = reviewedByDate.filter { $0.key >= cutoffKey }
    }

    static func dayKey(_ date: Date) -> String {
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d",
                      comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
    }

    // MARK: - Persistence

    private func persist() {
        pruneDailyNew()
        storage.encode(states.filter { Self.bundledKeys.contains($0.key) }, forKey: Self.statesKey)
        OwnPackFile.shared.saveStates(states.filter { !Self.bundledKeys.contains($0.key) })
        storage.encode(dailyNewByDate, forKey: Self.dailyNewKey)
        storage.encode(Array(inactivePackNames), forKey: Self.inactivePacksKey)
        storage.encode(reviewedByDate, forKey: Self.reviewedKey)
    }

    private func load() {
        lastPractised = storage.decode([String: Date].self, forKey: Self.practiceKey) ?? [:]
        var merged = storage.decode([String: SRSCardState].self, forKey: Self.statesKey) ?? [:]
        for (key, state) in OwnPackFile.shared.document?.states ?? [:] { merged[key] = state }
        states = merged
        if let decoded = storage.decode([String: [String: Int]].self, forKey: Self.dailyNewKey) {
            dailyNewByDate = decoded
        }
        if let decoded = storage.decode([String].self, forKey: Self.inactivePacksKey) {
            inactivePackNames = Set(decoded)
        }
        if let decoded = storage.decode([String: Set<String>].self, forKey: Self.reviewedKey) {
            reviewedByDate = decoded
        }
    }

    @objc private func ownFileChanged(_ note: Notification) {
        load()
    }

    @objc private func externalChange(_ note: Notification) {
        guard note.affectsAny(of: Self.allKeys) else { return }
        // Last-writer-wins: take iCloud's copy wholesale.
        load()
    }
}
