import Foundation

// MARK: - New-Card Pacing

/// The period the new-card cap is measured over.
///
/// Two a week is the default because that's the pace the printed programmes
/// set, and it's the one people actually keep. A per-day cap of 1 — the old
/// default — permits seven new verses a week, which mostly succeeds at turning
/// the review queue into a backlog.
enum NewCapUnit: String, CaseIterable {
    case day
    case week

    var settingTitle: String { self == .day ? "New verses per day" : "New verses per week" }
    var pickerLabel:  String { self == .day ? "Day"              : "Week" }
}

/// The global new-card allowance: how many, over what period.
///
/// One value carrying both halves, rather than an `Int` and a unit travelling
/// separately — a cap of 2 means nothing without knowing what it's 2 of, and
/// the queue builder is the last place that should be guessing.
struct NewCardCap: Equatable {
    let amount: Int
    let unit:   NewCapUnit

    static let amountKey = "srs.newCap"
    /// The daily *review* ceiling. Not part of `NewCardCap` itself, but read
    /// alongside it everywhere the two caps are applied, so the key and its
    /// default live here rather than being re-typed at each call site.
    static let dailyReviewCapKey     = "srs.dailyReviewCap"
    static let dailyReviewCapDefault = 5
    static let unitKey   = "srs.newCapUnit"
    /// Pre-day/week setting. Read only by the migration below.
    static let legacyDailyKey = "srs.dailyNewCap"

    static let fallback = NewCardCap(amount: 2, unit: .week)

    static func current(_ defaults: UserDefaults = .standard) -> NewCardCap {
        let amount = defaults.object(forKey: amountKey) as? Int ?? fallback.amount
        let unit   = (defaults.string(forKey: unitKey).flatMap(NewCapUnit.init(rawValue:))) ?? fallback.unit
        return NewCardCap(amount: amount, unit: unit)
    }

    /// Carry a deliberately-set per-day cap over to the new keys.
    ///
    /// The default moved from 1/day to 2/week, which is a real slowdown — fine
    /// for someone who never opened Settings, wrong for someone who chose 5/day
    /// on purpose. `@AppStorage` only writes its key once the user changes the
    /// control, so the presence of the old key is exactly the signal that a
    /// choice was made. Everyone else lands on the new default.
    static func migrateIfNeeded(_ defaults: UserDefaults = .standard) {
        guard defaults.object(forKey: amountKey) == nil,
              let legacy = defaults.object(forKey: legacyDailyKey) as? Int else { return }
        defaults.set(legacy, forKey: amountKey)
        defaults.set(NewCapUnit.day.rawValue, forKey: unitKey)
    }
}

// MARK: - Study Mode

/// Determines how the user interacts with cards during review.
enum StudyMode: String, CaseIterable {
    case firstLetter
    case fullWord
    case submit
    case flashcards

    var usesWordBlanks: Bool { self == .firstLetter || self == .fullWord }

    static let storageKey = Desktop.isMac ? "studyMode.mac.v1" : "studyMode"
    static let standard: StudyMode = Desktop.isMac ? .submit : .firstLetter
    static let flashcardsNoticeKey = "flashcardsNoticeSeen.v1"

    /// The saved choice, for code outside a view (views use `@AppStorage`).
    static func saved(_ defaults: UserDefaults = .standard) -> StudyMode {
        StudyMode(rawValue: defaults.string(forKey: storageKey) ?? "") ?? standard
    }

    var displayName: String {
        switch self {
        case .firstLetter: return "First letter"
        case .fullWord:    return "Full word"
        case .submit:      return "Entire verse"
        case .flashcards:  return "Flashcards"
        }
    }

    var instructions: String {
        switch self {
        case .firstLetter: return "Type the first letter of each word to reveal it."
        case .fullWord:    return "Type each word in full."
        case .submit:      return Desktop.isMac ? "Type the whole verse, then press Return to check it."
                                              : "Type the whole verse, then tap Submit to check it."
        case .flashcards:  return Desktop.isMac ? "Think of the verse, then press Space to check it. Press it again to hide it."
                                              : "Think of the verse, then tap the card to check it. Tap again to hide it."
        }
    }

    /// Placeholder text for the single text field used in first-letter / full-word input.
    var inputPlaceholder: String {
        self == .fullWord
            ? "Type each word"
            : "First letters"
    }
}

// MARK: - Bible Version

/// The Bible translation used to source verse text.
enum BibleVersion: String, CaseIterable {
    case niv84 = "NIV84"
    case niv11 = "NIV11"

    static let storageKey = "bibleVersion"

    /// The saved choice, for code outside a view (views use `@AppStorage`).
    static func saved(_ defaults: UserDefaults = .standard) -> BibleVersion {
        BibleVersion(rawValue: defaults.string(forKey: storageKey) ?? "") ?? .niv84
    }

    var displayName: String {
        switch self {
        case .niv84: return "NIV 1984"
        case .niv11: return "NIV 2011"
        }
    }

    /// The only packs printed in an NIV 2011 edition in the material we're tested
    /// on. Every other pack stays on NIV 1984 whichever translation is selected —
    /// otherwise the user would memorise wording that the test doesn't accept.
    ///
    /// An allow-list rather than a deny-list so a pack added later defaults to
    /// NIV 1984, which is what nearly all of the printed material uses. Keep in
    /// sync with `VerseLibrary.niv11PackNames` in the widget.
    static let niv11PackNames: Set<String> = ["TMS 60"]

    /// Built once rather than per access. `packs` is read inside `body` on
    /// several screens — which means once per frame of any animation running on
    /// them — and rebuilding 15 pack values each time is enough copying to show
    /// up as dropped frames in a system transition. The two bundles are fixed for
    /// the life of the process (see `VerseCatalog`), so this can be a constant.
    private static let niv11Packs: [Pack] = packsNIV84.map { niv84 in
        guard niv11PackNames.contains(niv84.name),
              let pack = packsNIV11.first(where: { $0.name == niv84.name }) else { return niv84 }
        let ids = Dictionary(niv84.verses.compactMap { v in v.cardUid.map { ($0, v.id) } },
                             uniquingKeysWith: { first, _ in first })
        let verses = pack.verses.map { v in
            Verse(id: v.cardUid.flatMap { ids[$0] } ?? v.id, title: v.title, verse: v.verse,
                  book: v.book, reference: v.reference, subpack: v.subpack,
                  version: v.version, cardUid: v.cardUid, part: v.part, packName: v.packName)
        }
        return Pack(name: pack.name, color: pack.color, accentText: pack.accentText, verses: verses)
    }

    var bundledPacks: [Pack] { self == .niv11 ? Self.niv11Packs : packsNIV84 }

    var packs: [Pack] { bundledPacks + UserPackStore.packs }
}
