import Foundation

// MARK: - Result

/// A verse matched by a search, carrying enough context to open it in place:
/// which pack it lives in and its index there.
struct VerseSearchResult: Identifiable {
    var id: String { "\(pack.name)-\(verse.id)" }
    let verse:      Verse
    let pack:       Pack
    let verseIndex: Int
    var matchedOnReference = false
}

/// One pack's share of the results, in the order its best match ranked.
struct VerseSearchGroup: Identifiable {
    let pack: Pack
    var results: [VerseSearchResult]
    var id: String { pack.id }

    static func grouping(_ results: [VerseSearchResult]) -> [VerseSearchGroup] {
        var groups: [VerseSearchGroup] = []
        for result in results {
            if let i = groups.firstIndex(where: { $0.pack.id == result.pack.id }) {
                groups[i].results.append(result)
            } else {
                groups.append(VerseSearchGroup(pack: result.pack, results: [result]))
            }
        }
        return groups
    }
}

// MARK: - Matching

@MainActor
enum VerseSearch {

    /// Cap on rows returned. A short query like "the" matches most of the library,
    /// and this runs on every keystroke — without a ceiling the whole collection is
    /// walked and rendered for a result nobody scrolls to.
    static let resultLimit = 25

    /// One verse, pre-lowercased for matching.
    ///
    /// Lowercasing is why search felt like it had a debounce on it: the old
    /// matcher lowercased three fields of all ~490 verses on *every keystroke*,
    /// inside `body`, on the main thread — roughly 1,500 fresh strings per
    /// character typed, with the keystroke's frame waiting on all of it. Doing it
    /// once per catalogue instead leaves the per-keystroke cost at a substring
    /// scan over strings that already exist.
    private struct Entry {
        let reference: String     // "john 3:16"
        let title:     String
        let body:      String
        let packIndex: Int
        let verseIndex: Int
    }

    /// The built index, tagged with the pack set it was built from. Rebuilt only
    /// when the catalogue itself changes (translation switch, pack reorder or
    /// hide) — not when the query does.
    private static var cached: (token: Int, entries: [Entry])?

    /// Case-insensitive substring match over reference, title and verse body.
    ///
    /// Reference and title matches come first, then body matches, each group in
    /// pack order. Searching "john 3:16" should lead with John 3:16 itself, not
    /// with whichever verse happens to say "John" earliest in the library.
    static func results(for query: String, in packs: [Pack]) -> [VerseSearchResult] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }

        let reference = BibleReference.parse(q)?.display.lowercased() ?? q
        let entries = index(for: packs)
        var primary:   [VerseSearchResult] = []
        var secondary: [VerseSearchResult] = []

        for entry in entries {
            let onReference = entry.reference.contains(reference) || entry.title.contains(q)
            if onReference {
                var match = result(entry, in: packs)
                match.matchedOnReference = true
                primary.append(match)
                if primary.count == resultLimit { return primary }
            } else if secondary.count < resultLimit, entry.body.contains(q) {
                secondary.append(result(entry, in: packs))
            }
        }
        return Array((primary + secondary).prefix(resultLimit))
    }

    /// Build the index ahead of the first query.
    ///
    /// Without this the ~490-verse lowercasing above runs inside `body` on the
    /// first character typed, so the search bar swallowed its own first keystroke.
    /// The screens call it when they appear, off the interaction path. Cheap to
    /// call repeatedly — it no-ops once the fingerprint matches.
    static func prewarm(_ packs: [Pack]) { _ = index(for: packs) }

    static func logOpened(_ result: VerseSearchResult, in results: [VerseSearchResult]) {
        let shown = VerseSearchGroup.grouping(results).flatMap(\.results)
        let rank = (shown.firstIndex { $0.id == result.id } ?? 0) + 1
        Analytics.log(.searchResultOpened(rank: rank, matchedOnReference: result.matchedOnReference))
        Analytics.log(.packOpened(pack: result.pack.name, from: .search))
    }

    private static func result(_ entry: Entry, in packs: [Pack]) -> VerseSearchResult {
        let pack = packs[entry.packIndex]
        return VerseSearchResult(verse: pack.verses[entry.verseIndex],
                                 pack: pack, verseIndex: entry.verseIndex)
    }

    private static func index(for packs: [Pack]) -> [Entry] {
        let token = Catalogue.fingerprint(packs)
        if let cached, cached.token == token { return cached.entries }

        var entries: [Entry] = []
        entries.reserveCapacity(packs.reduce(0) { $0 + $1.verses.count })
        for (packIndex, pack) in packs.enumerated() {
            for (verseIndex, verse) in pack.verses.enumerated() {
                entries.append(Entry(
                    reference: "\(verse.book) \(verse.reference)".lowercased(),
                    title:     verse.title.lowercased(),
                    body:      verse.verse.lowercased(),
                    packIndex: packIndex,
                    verseIndex: verseIndex))
            }
        }
        cached = (token, entries)
        return entries
    }
}
