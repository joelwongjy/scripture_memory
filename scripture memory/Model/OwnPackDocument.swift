import Foundation

/// The user's own packs and the review schedules of the cards in them: what
/// `OwnPackFile` keeps on this device and in iCloud Drive.
struct OwnPackDocument: Codable, Equatable {
    var savedAt: Date
    var packs: [UserPack]
    var states: [String: SRSCardState]
    var removedPackIDs: Set<String>

    static let empty = OwnPackDocument(savedAt: .distantPast, packs: [], states: [:], removedPackIDs: [])

    func sameContent(as other: OwnPackDocument) -> Bool {
        packs == other.packs && states == other.states && removedPackIDs == other.removedPackIDs
    }

    // MARK: - Merging

    /// Combines two copies that both started from `base`, the last copy the two
    /// sides agreed on. What only one side changed, added or deleted carries over;
    /// where both changed the same thing, the later save wins, or the later review
    /// for a schedule.
    ///
    /// Without a `base` only removed packs are known to be deletions, so everything
    /// else either copy has is kept.
    static func merge(_ a: OwnPackDocument, _ b: OwnPackDocument, base: OwnPackDocument? = nil) -> OwnPackDocument {
        if let base {
            if a.sameContent(as: base) { return b }
            if b.sameContent(as: base) { return a }
        }
        let (older, newer) = a.savedAt <= b.savedAt ? (a, b) : (b, a)
        let removed = older.removedPackIDs.union(newer.removedPackIDs)
        let olderPacks = byID(older.packs), newerPacks = byID(newer.packs), basePacks = byID(base?.packs ?? [])

        var packs = newer.packs.map { pack in
            olderPacks[pack.id].map { merge(older: $0, newer: pack, base: basePacks[pack.id]) } ?? pack
        }
        packs += older.packs.filter { newerPacks[$0.id] == nil }
        packs.removeAll { removed.contains($0.id) }

        return OwnPackDocument(savedAt: newer.savedAt, packs: packs,
                               states: mergeStates(older: older.states, newer: newer.states, base: base?.states),
                               removedPackIDs: removed)
    }

    private static func merge(older: UserPack, newer: UserPack, base: UserPack?) -> UserPack {
        var merged = newer
        if let base {
            merged.name  = pick(older: older.name, newer: newer.name, base: base.name)
            merged.color = pick(older: older.color, newer: newer.color, base: base.color)
        }

        let olderVerses = byID(older.verses), newerVerses = byID(newer.verses), baseVerses = byID(base?.verses ?? [])
        // The order of whichever side moved verses, the later save if both did.
        let newerMoved = newer.verses.map(\.id) != base?.verses.map(\.id)
        let (first, second) = newerMoved ? (newer.verses, older.verses) : (older.verses, newer.verses)
        var seen = Set<String>()
        merged.verses = (first + second).compactMap { verse in
            guard seen.insert(verse.id).inserted else { return nil }
            let before = baseVerses[verse.id]
            switch (olderVerses[verse.id], newerVerses[verse.id]) {
            case let (old?, new?):
                return before.map { pick(older: old, newer: new, base: $0) } ?? new
            case let (only?, nil), let (nil, only?):
                // Missing on one side: added here if `base` never had it, else deleted there.
                return before == nil ? only : nil
            case (nil, nil):
                return nil
            }
        }
        return merged
    }

    private static func mergeStates(older: [String: SRSCardState], newer: [String: SRSCardState],
                                    base: [String: SRSCardState]?) -> [String: SRSCardState] {
        var merged: [String: SRSCardState] = [:]
        for key in Set(older.keys).union(newer.keys) {
            let before = base?[key]
            switch (older[key], newer[key]) {
            case let (old?, new?):
                if let before, old == before || new == before {
                    merged[key] = old == before ? new : old
                } else {
                    let oldIsLater = (old.lastReviewed ?? .distantPast) > (new.lastReviewed ?? .distantPast)
                    merged[key] = oldIsLater ? old : new
                }
            case let (only?, nil), let (nil, only?):
                // Deleted on the other side, unless this side changed it since.
                if only != before { merged[key] = only }
            case (nil, nil):
                break
            }
        }
        return merged
    }

    private static func pick<T: Equatable>(older: T, newer: T, base: T) -> T {
        newer == base ? older : newer
    }

    private static func byID<T: Identifiable>(_ items: [T]) -> [T.ID: T] {
        Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }
}
