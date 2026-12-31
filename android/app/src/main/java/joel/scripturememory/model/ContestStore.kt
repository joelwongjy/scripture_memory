package joel.scripturememory.model

import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

class ContestStore(private val defaults: AppDefaults) {

    private val json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = true
    }

    var test: ContestTest?
        get() = defaults.getString(testKey)
            ?.let { runCatching { json.decodeFromString<ContestTest>(it) }.getOrNull() }
            ?.takeIf { it.keys.isNotEmpty() }
        set(value) {
            if (value == null) defaults.remove(testKey) else defaults.putString(testKey, json.encodeToString(value))
        }

    fun create(upTo: Verse, packs: List<Pack>, count: Int) {
        val verses = verses(upTo.srsKey, packs)
        val picked = VerseDraw.pickSeparate(count, verses.map { it.passage }).map { verses[it].srsKey }
        if (picked.isEmpty()) return
        test = ContestTest(
            place(upTo.srsKey) ?: "${upTo.book} ${upTo.reference}",
            upTo.srsKey,
            picked,
        )
    }

    fun upTo(test: ContestTest): String = place(test.lastKey) ?: test.upTo

    private fun place(key: String): String? {
        val packs = BibleVersion.saved().bundledPacks + UserPackStore.packs
        return packs.firstNotNullOfOrNull { pack -> pack.verses.firstOrNull { it.srsKey == key } }
            ?.let { VerseNumbering.place(it, packs) }
    }

    companion object {
        lateinit var shared: ContestStore
            internal set

        const val defaultCount = 15

        fun verses(upTo: String?, packs: List<Pack>): List<Verse> {
            val all = packs.flatMap { it.verses }
            return all.take(all.indexOfFirst { it.srsKey == upTo } + 1)
        }

        val packs: List<Pack>
            get() = BibleVersion.saved().bundledPacks + UserPackStore.packs
                .map { pack -> pack.copy(verses = pack.verses.filter { it.book.isNotEmpty() && it.reference.isNotEmpty() }) }
                .filter { it.verses.isNotEmpty() }

        fun learningUpTo(packs: List<Pack>): Verse? {
            val learning = LearningStore.shared
            val (own, shipped) = packs.partition { it.isUserMade }
                .let { (own, shipped) -> own.flatMap { it.verses } to shipped.flatMap { it.verses } }
            val key = ContestTest.startKey(shipped.map { it.srsKey }, own.map { it.srsKey }, learning.currentKey, learning.learntKeys)
            return (shipped + own).firstOrNull { it.srsKey == key }
        }

        private const val testKey = "contest.test.v1"
    }
}
