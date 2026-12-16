package joel.scripturememory.model

data class AnkiImportSummary(
    val packsCreated: Int = 0,
    val versesAdded: Int = 0,
    val progressCarried: Int = 0,
    val matchedBundled: Int = 0,
)

object AnkiImporter {

    data class DeckChoice(val include: Boolean, val name: String, val keepSchedule: Boolean = true)

    fun plan(source: AnkiImport, edition: BibleVersion = BibleVersion.saved()): AnkiImportPlan {
        val cards = edition.bundledPacks.flatMap { pack ->
            val printed = if (edition == BibleVersion.niv11 && pack.name in BibleVersion.niv11PackNames) "NIV" else "NIV84"
            pack.verses.mapNotNull { verse ->
                val uid = verse.cardUid ?: return@mapNotNull null
                AnkiVerseImport.BundledCard(
                    uid, pack.name, verse.book, verse.reference, verse.pinnedVersion ?: printed, verse.verse, verse.title,
                )
            }
        }
        return AnkiVerseImport.plan(source, cards, UserPack.defaultName)
    }

    fun apply(
        plan: AnkiImportPlan,
        decks: List<DeckChoice>,
        includeMatches: Boolean,
        now: Date = Date.now(),
    ): AnkiImportSummary {
        var summary = AnkiImportSummary()
        val states = mutableListOf<SRSCardState>()
        val imported = mutableListOf<Pair<String, List<UserVerse>>>()
        val learnt = mutableSetOf<String>()

        fun carry(candidate: AnkiVerseCandidate, key: String) {
            val schedule = candidate.schedule ?: return
            val state = AnkiVerseImport.state(schedule, key, now) ?: return
            states += state
            learnt += key
            summary = summary.copy(progressCarried = summary.progressCarried + 1)
        }

        plan.decks.forEachIndexed { i, deck ->
            if (i >= decks.size || !decks[i].include) return@forEachIndexed
            val verses = deck.verses.map { candidate ->
                val verse = UserVerse(
                    id = UserVerse.newID(),
                    title = candidate.title,
                    text = candidate.text,
                    book = candidate.reference.book.name,
                    reference = candidate.reference.reference,
                    version = candidate.version,
                )
                if (decks[i].keepSchedule) carry(candidate, verse.id)
                verse
            }
            if (verses.isEmpty()) return@forEachIndexed
            imported += decks[i].name to verses
            summary = summary.copy(
                packsCreated = summary.packsCreated + 1,
                versesAdded = summary.versesAdded + verses.size,
            )
        }

        UserPackStore.shared.createImportedPacks(imported)

        if (includeMatches) {
            for (match in plan.matches) {
                carry(match.candidate, match.cardUid)
                summary = summary.copy(matchedBundled = summary.matchedBundled + 1)
            }
        }

        SRSStore.shared.importStates(states)
        LearningStore.shared.markLearnt(learnt)
        return summary
    }
}
