import Foundation

// MARK: - Phase

enum SRSPhase: String, Codable {
    case learning
    case review
}

// MARK: - Grade

/// User's self-assessment after seeing a card. Drives the next interval.
enum SRSGrade: String, CaseIterable, Codable {
    case again
    case hard
    case good
    case easy

    var displayName: String {
        switch self {
        case .again: return "Again"
        case .hard:  return "Hard"
        case .good:  return "Good"
        case .easy:  return "Easy"
        }
    }
}

// MARK: - Card State

/// Per-card scheduling state, keyed by `Verse.srsKey` (the card's permanent id,
/// shared by both editions).
struct SRSCardState: Codable, Equatable {
    var key:           String
    var phase:         SRSPhase
    /// Days. Only meaningful in `.review` phase.
    var interval:      Double
    /// Ease factor. Floored at `config.easeFloor`. Default `config.startingEase`.
    var ease:          Double
    /// Number of successful review reps so far.
    var reps:          Int
    /// Times the card has lapsed back to learning from review.
    var lapses:        Int
    /// Index into `config.learningSteps` while in `.learning`.
    var learningStep:  Int
    /// Absolute next-due moment.
    var due:           Date
    var lastReviewed:  Date?
    /// Some imported schedules have no review log. Keep them when unmarking a verse.
    var importedWithoutReviewDate: Bool?

    struct Activity: Equatable {
        let timestamp: String
        let label: String
        let nextChange: Date
    }

    static func activity(reviewed: Date?, practised: Date?, now: Date = Date()) -> Activity? {
        let review = reviewed.flatMap { $0 <= now ? $0 : nil }
        let practice = practised.flatMap { $0 <= now ? $0 : nil }
        guard let latest = [review, practice].compactMap({ $0 }).max() else { return nil }
        let action = latest == review ? "Last reviewed" : "Last practised"
        let elapsed = now.timeIntervalSince(latest) + 0.001
        let (seconds, unit) = elapsed < 3600 ? (60.0, "minute")
            : elapsed < 86_400 ? (3600.0, "hour") : (86_400.0, "day")
        let count = Int(elapsed / seconds)
        let label = count == 0 ? "\(action) just now" : "\(action) \(count) \(unit)\(count == 1 ? "" : "s") ago"
        let timestamp = count == 0 ? "Just now" : "\(count)\(unit.prefix(1)) ago"
        return Activity(timestamp: timestamp, label: label, nextChange: latest.addingTimeInterval(Double(count + 1) * seconds))
    }

    /// Initial state for a brand-new card encountered for the first time.
    static func newCard(key: String, now: Date) -> SRSCardState {
        SRSCardState(
            key:          key,
            phase:        .learning,
            interval:     0,
            ease:         SRSConfig.default.startingEase,
            reps:         0,
            lapses:       0,
            learningStep: 0,
            due:          now,            // Available immediately
            lastReviewed: nil
        )
    }

    /// Initial state for a verse the user already knew before the app met it —
    /// one before their starting point. It skips the learning steps and starts
    /// in review with a short interval, so the first Good sends it out about a
    /// week rather than ten minutes.
    static func knownCard(key: String, now: Date, config: SRSConfig = .default) -> SRSCardState {
        SRSCardState(
            key:          key,
            phase:        .review,
            interval:     config.knownCardInterval,
            ease:         config.startingEase,
            reps:         1,
            lapses:       0,
            learningStep: 0,
            due:          now,
            lastReviewed: nil
        )
    }

    /// The schedule a verse gets when the user marks it learnt by hand: like a
    /// known card, but first due after `knownCardInterval` days, since they've
    /// only just learnt it.
    static func justLearnt(key: String, now: Date, config: SRSConfig = .default) -> SRSCardState {
        var s = knownCard(key: key, now: now, config: config)
        s.due = now.addingTimeInterval(config.knownCardInterval * 86_400)
        return s
    }

    /// Scheduled but never graded. Only `justLearnt` leaves a stored state like
    /// this, so removing it loses no review history.
    var isUngraded: Bool { lastReviewed == nil && importedWithoutReviewDate != true }
}

// MARK: - Config

/// All SM-2 tunables. Values default to Anki-like settings.
struct SRSConfig {
    /// Successive learning waits, in seconds. New-card grading walks through these.
    var learningSteps:        [TimeInterval] = [60, 600]   // 1 min, 10 min
    /// First review interval after graduating with Good (days).
    var graduatingInterval:   Double = 1.0
    /// First review interval if the user picks Easy from learning (days).
    var easyInterval:         Double = 4.0
    /// Starting ease for new cards. Graduating keeps whatever ease a card has, so
    /// a lapse still counts after relearning.
    var startingEase:         Double = 2.5
    /// Lower bound on ease.
    var easeFloor:            Double = 1.3
    /// Ease boost on Easy.
    var easeBonus:            Double = 0.15
    /// Ease penalty on Hard.
    var easePenaltyHard:      Double = 0.15
    /// Ease penalty on Again (lapse).
    var easePenaltyAgain:     Double = 0.20
    /// Multiplier for Hard grade in review phase.
    var hardIntervalMultiplier: Double = 1.2
    /// Extra multiplier for Easy grade in review phase.
    var easyMultiplier:       Double = 1.3
    /// Interval (days) a verse the user already knew starts review with.
    var knownCardInterval:    Double = 3.0

    static let `default` = SRSConfig()
}

// MARK: - Key Helper

/// The pre-`cardUid` key (pack + canonical book + normalized reference). Only
/// used to find data stored under the old key — see `Verse.legacyKey` and
/// `IdentityMigration`.
enum SRSKey {
    static func canonicalBook(_ book: String) -> String {
        return book.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func normalizedReference(_ reference: String) -> String {
        reference.filter { !$0.isWhitespace }.lowercased()
    }

    static func make(packName: String, book: String, reference: String) -> String {
        "\(packName)#\(canonicalBook(book))|\(normalizedReference(reference))"
    }
}
