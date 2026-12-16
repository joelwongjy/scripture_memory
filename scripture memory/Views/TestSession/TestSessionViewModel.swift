import SwiftUI

// MARK: - Persisted Progress

/// Codable snapshot of a session, saved at checkpoints and when leaving the app.
/// JSON requires string dictionary keys, so Int IDs are stringified.
private struct SessionProgress: Codable {
    var currentIndex:        Int
    var mistakeCounts:       [String: Int]
    var titleRevealedCounts: [String: Int]
    var verseRevealedCounts: [String: Int]
    /// IDs of verses correctly submitted in submit mode (all correct).
    var completedVerseIds:   [String]
    var shownAnswers: Set<Int>?
    /// Full Entire Verse diff state per verse (wrong + correct attempts). Nil on older saves.
    var submitResultsSnapshot: [String: SubmitResultPersistence.StoredResult]?
}

// MARK: - Test Session View Model

/// A scored quiz or review session: `RecallCardViewModel` plus mistake counts,
/// completion and checkpoints so a session survives dismissal and app restarts.
@MainActor
final class TestSessionViewModel: RecallCardViewModel {

    // MARK: - Initialisation

    let kind: SessionKind

    init(verses: [Verse], kind: SessionKind, startIndex: Int = 0) {
        self.kind = kind
        super.init(verses: verses, initialIndex: startIndex)
        restoreProgress()
    }

    // MARK: - Published State

    @Published private(set) var mistakeCounts:       [Int: Int]          = [:]
    /// Verse IDs correctly submitted — persisted so submit-mode progress survives dismissal.
    @Published private(set) var completedVerseIds:   Set<Int>            = []

    // MARK: - SRS Grading State (see TestSessionViewModel+Grading.swift)

    /// Ratings given this session, by verse id.
    @Published var sessionGrades:  [Int: SRSGrade]     = [:]
    /// The state each rated card was first rated from: its schedule, or for a
    /// card with none yet, the state rating it started from (new or known).
    @Published var preGradeStates: [Int: SRSCardState] = [:]
    /// Rated cards that had no schedule before this session, and whether the user
    /// already knew the verse then. Undo uses it to remove the schedule again
    /// and, for a genuinely new card, hand back the new-card slot.
    var unscheduledAtStart:        [Int: Bool]         = [:]
    /// Verse ids in the order they were rated: the Undo stack.
    @Published var gradedOrder:    [Int]               = []
    /// Verses whose rating advanced the learning cursor, so Undo can put it back.
    var autoLearntIds:             Set<Int>            = []
    /// Verses revealed with hold-to-peek this session.
    @Published var peekedVerseIds: Set<Int>            = []

    // MARK: - Derived State

    var isSessionComplete: Bool {
        if kind == .srs && studyMode == .flashcards { return !verses.isEmpty && allCardsGraded }
        // Most calls happen mid-word. Avoid scanning the pack until this card is complete.
        guard isCardComplete else { return false }
        let mode = studyMode
        return verses.allSatisfy { verse in
            mode == .submit ? submitResults[verse.id]?.isAllCorrect == true : isComplete(verse, mode: mode)
        }
    }

    /// Mistakes count up to this many per verse.
    private static let maxMistakesPerVerse = 5

    func mistakes(for verseId: Int) -> Int { min(mistakeCounts[verseId, default: 0], Self.maxMistakesPerVerse) }

    /// Zero is perfect; each mistake takes one off.
    var sessionScore:   Int { -verses.reduce(0) { $0 + mistakes(for: $1.id) } }
    var perfectCount: Int {
        let mode = studyMode
        return verses.lazy.filter { self.mistakes(for: $0.id) == 0 && self.isComplete($0, mode: mode) }.count
    }
    var completedCount: Int {
        let mode = studyMode
        return verses.lazy.filter { self.isComplete($0, mode: mode) }.count
    }

    private var pendingWords = 0
    private var pendingPractice: [String: Date] = [:]

    override func didAnswer(_ verse: Verse) {
        if kind != .srs { pendingPractice[verse.srsKey] = Date() }
    }

    private func savePractice() {
        guard !pendingPractice.isEmpty else { return }
        SRSStore.shared.recordPractice(pendingPractice)
        pendingPractice.removeAll()
    }

    override func progressDidChange() {
        if kind == .srs && studyMode == .flashcards { return }
        saveProgress()
    }

    // Persist the boundaries even for short sections. The view also flushes
    // before leaving the screen or moving into the background.
    override func wordRevealed(first: Bool, last: Bool) {
        guard progressKey != nil else { return }
        pendingWords += 1
        if first || last || pendingWords >= 8 { saveProgress() }
    }

    func flushProgress() {
        savePractice()
        if pendingWords > 0 { saveProgress() }
    }

    func finishProgress() {
        savePractice()
        pendingWords = 0
        Self.clearPersistedProgress(for: kind)
    }

    // MARK: - Card Label

    func cardLabel(for verse: Verse) -> String { CardFooter.label(for: verse) }

    // MARK: - Input Processing

    /// On top of the shared scoring: count the mistakes and remember a perfect
    /// submission, which is what the session's score and completion read.
    @discardableResult
    override func handleSubmit() -> SubmitResult? {
        guard let verse = currentVerse, let result = super.handleSubmit() else { return nil }

        // Count mistakes from wrong/missing/extra diffs
        let totalMistakes = result.titleDiffs.filter { $0.kind != .correct }.count
                          + result.verseDiffs.filter { $0.kind != .correct }.count
        if totalMistakes > 0, studyMode == .submit {
            mistakeCounts[verse.id] = min(Self.maxMistakesPerVerse, mistakes(for: verse.id) + totalMistakes)
        }

        if result.isAllCorrect { completedVerseIds.insert(verse.id) }
        saveProgress()
        return result
    }

    override func retrySubmit() {
        guard let verse = currentVerse else { return }
        super.retrySubmit()
        // Reset this card's mistakes so the score reflects the new attempt
        mistakeCounts.removeValue(forKey: verse.id)
        completedVerseIds.remove(verse.id)
        saveProgress()
    }

    // MARK: - Session Reset (Try Again)

    /// Resets all progress and mistake counts, then saves the clean state.
    func resetAllProgress() {
        savePractice()
        var t = Transaction(); t.disablesAnimations = true
        withTransaction(t) {
            currentIndex        = 0
            mistakeCounts       = [:]
            titleRevealedCounts = [:]
            verseRevealedCounts = [:]
            submitResults       = [:]
            completedVerseIds   = []
            shownAnswers        = []
            syncActiveSection()
            clearInputs()
        }
        saveProgress()
    }

    // MARK: - Persistence

    /// Quiz and daily review save to separate slots, so starting a review never
    /// wipes a quiz the user has in progress. The quiz keeps the original key so
    /// sessions saved by earlier versions still resume.
    private static func progressKey(for kind: SessionKind) -> String? {
        switch kind {
        case .srs:    return "srsSessionProgress"
        case .custom: return "currentSessionProgress"
        case .pack:   return nil
        }
    }

    private var progressKey: String? { Self.progressKey(for: kind) }

    /// Wipes saved progress: when a session ends, and before a new one starts so
    /// stale progress is never restored.
    static func clearPersistedProgress(for kind: SessionKind) {
        guard let key = progressKey(for: kind) else { return }
        UserDefaults.standard.removeObject(forKey: key)
    }

    /// How many of `verses` the saved session of this kind has finished.
    static func savedCompletedCount(for kind: SessionKind, verses: [Verse]) -> Int {
        guard let key = progressKey(for: kind), UserDefaults.standard.data(forKey: key) != nil else { return 0 }
        let saved = TestSessionViewModel(verses: verses, kind: kind)
        return saved.completedCount
    }

    func saveProgress() {
        pendingWords = 0
        guard let progressKey else { return }
        let snapshot = submitResults.isEmpty
            ? nil
            : SubmitResultPersistence.encodeToMap(submitResults)
        let sp = SessionProgress(
            currentIndex:        currentIndex,
            mistakeCounts:       toStringKeys(mistakeCounts),
            titleRevealedCounts: toStringKeys(titleRevealedCounts),
            verseRevealedCounts: toStringKeys(verseRevealedCounts),
            completedVerseIds:   completedVerseIds.map { String($0) },
            shownAnswers:        shownAnswers.isEmpty ? nil : shownAnswers,
            submitResultsSnapshot: snapshot
        )
        if let data = try? JSONEncoder().encode(sp) {
            UserDefaults.standard.set(data, forKey: progressKey)
        }
    }

    private func restoreProgress() {
        guard let progressKey,
              let data = UserDefaults.standard.data(forKey: progressKey),
              let sp   = try? JSONDecoder().decode(SessionProgress.self, from: data) else { return }
        currentIndex        = min(sp.currentIndex, max(0, verses.count - 1))
        mistakeCounts       = toIntKeys(sp.mistakeCounts)
        titleRevealedCounts = toIntKeys(sp.titleRevealedCounts)
        verseRevealedCounts = toIntKeys(sp.verseRevealedCounts)
        completedVerseIds   = Set(sp.completedVerseIds.compactMap { Int($0) })

        let byID = Dictionary(verses.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let validIds = Set(byID.keys)
        // Only a saved quiz resumes on an answer. Daily review always asks before grading.
        if kind == .custom { shownAnswers = (sp.shownAnswers ?? []).intersection(validIds) }
        var restored = SubmitResultPersistence.decodeFromMap(sp.submitResultsSnapshot, validVerseIds: validIds)

        // Older sessions only stored perfect completions — rebuild all-green diffs for those.
        for verseId in completedVerseIds where restored[verseId] == nil {
            if let verse = byID[verseId] {
                restored[verseId] = SubmitResult(
                    titleDiffs: verse.titleWords.map { DiffWord(text: $0, kind: .correct) },
                    verseDiffs: verse.verseWords.map { DiffWord(text: $0, kind: .correct) }
                )
            }
        }
        submitResults = restored

        // Jump to the first incomplete card so the user picks up where they left off
        let mode = studyMode
        if let firstIncomplete = verses.indices.first(where: { !isComplete(verses[$0], mode: mode) }) {
            currentIndex = firstIncomplete
        }
        // Counts were restored after currentIndex was set — re-point the highlight.
        syncActiveSection()
    }

    // MARK: - Private Helpers

    private func isComplete(_ verse: Verse, mode: StudyMode) -> Bool {
        switch mode {
        case .flashcards: return kind == .srs ? sessionGrades[verse.id] != nil : shownAnswers.contains(verse.id)
        case .submit: return submitResults[verse.id] != nil
        default:
            return titleRevealedCounts[verse.id, default: 0] >= verse.titleWords.count
                && verseRevealedCounts[verse.id, default: 0] >= verse.verseWords.count
        }
    }

    private func toStringKeys(_ d: [Int: Int]) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: d.map { (String($0.key), $0.value) })
    }

    private func toIntKeys(_ d: [String: Int]) -> [Int: Int] {
        Dictionary(uniqueKeysWithValues: d.compactMap { k, v in Int(k).map { ($0, v) } })
    }
}
