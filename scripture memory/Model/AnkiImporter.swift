import Foundation

struct AnkiImportSummary: Equatable {
    var packsCreated = 0
    var versesAdded = 0
    var progressCarried = 0
    var matchedBundled = 0
}

@MainActor
enum AnkiImporter {

    nonisolated static func plan(for source: AnkiImport, edition: BibleVersion) -> AnkiImportPlan {
        let cards = edition.bundledPacks.flatMap { pack in
            let printed = edition == .niv11 && BibleVersion.niv11PackNames.contains(pack.name) ? "NIV" : "NIV84"
            return pack.verses.compactMap { verse -> AnkiVerseImport.BundledCard? in
                guard let uid = verse.cardUid else { return nil }
                return .init(uid: uid, pack: pack.name, book: verse.book, reference: verse.reference,
                             version: verse.pinnedVersion ?? printed, text: verse.verse, title: verse.title)
            }
        }
        return AnkiVerseImport.plan(source, bundled: cards, fallbackName: UserPack.defaultName)
    }

    struct DeckChoice: Equatable {
        var include: Bool
        var name: String
        var keepSchedule = true
    }

    static func apply(_ plan: AnkiImportPlan, decks: [DeckChoice], includeMatches: Bool,
                      now: Date = Date()) -> AnkiImportSummary {
        var summary = AnkiImportSummary()
        var states: [SRSCardState] = []
        var imported: [(name: String, verses: [UserVerse])] = []
        var learnt = Set<String>()

        func carry(_ candidate: AnkiVerseCandidate, key: String) {
            guard let schedule = candidate.schedule,
                  let state = AnkiVerseImport.state(for: schedule, key: key, now: now) else { return }
            states.append(state)
            learnt.insert(key)
            summary.progressCarried += 1
        }

        for (i, deck) in plan.decks.enumerated() where i < decks.count && decks[i].include {
            let verses = deck.verses.map { candidate -> UserVerse in
                let verse = UserVerse(id: UserVerse.newID(), title: candidate.title, text: candidate.text,
                                      book: candidate.reference.book.name,
                                      reference: candidate.reference.reference,
                                      version: candidate.version)
                if decks[i].keepSchedule { carry(candidate, key: verse.id) }
                return verse
            }
            guard !verses.isEmpty else { continue }
            imported.append((decks[i].name, verses))
            summary.packsCreated += 1
            summary.versesAdded += verses.count
        }

        UserPackStore.shared.createImportedPacks(imported)

        if includeMatches {
            for match in plan.matches {
                carry(match.candidate, key: match.cardUid)
                summary.matchedBundled += 1
            }
        }

        SRSStore.shared.importStates(states)
        LearningStore.shared.markLearnt(keys: learnt)
        return summary
    }
}
