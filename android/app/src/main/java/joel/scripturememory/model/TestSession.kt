package joel.scripturememory.model

import java.util.UUID

enum class SessionKind { custom, srs, pack }

data class TestSession(
    val verses: List<Verse>,
    val kind: SessionKind = SessionKind.custom,
    val round: Int = 1,
    val startIndex: Int = 0,
    val entry: PracticeEntry? = null,
    val book: String? = null,
    val isLearntReview: Boolean = false,
    val id: UUID = UUID.randomUUID(),
) {
    companion object {
        fun practice(verses: List<Verse>, start: Int, entry: PracticeEntry): TestSession? {
            if (start !in verses.indices) return null
            return TestSession(verses, SessionKind.pack, startIndex = start, entry = entry)
        }

        fun book(book: String, verses: List<Verse>, isLearntReview: Boolean): TestSession =
            TestSession(
                verses, SessionKind.pack, entry = PracticeEntry.book, book = book, isLearntReview = isLearntReview,
            )

        fun dailyReview(
            activePacks: List<Pack>,
            newCap: NewCardCap,
            dailyReviewCap: Int,
        ): TestSession? {
            val verses = SRSQueueBuilder.buildAllPacksSession(
                packs = activePacks,
                store = SRSStore.shared,
                newCap = newCap,
                dailyReviewCap = dailyReviewCap,
            )
            return if (verses.isEmpty()) null else TestSession(verses, SessionKind.srs)
        }
    }
}
