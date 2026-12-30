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

    var lastVerse: String?
        get() = defaults.getString(lastVerseKey)
        private set(value) {
            if (value == null) defaults.remove(lastVerseKey) else defaults.putString(lastVerseKey, value)
        }

    fun create(upTo: Verse, packs: List<Pack>, count: Int) {
        val verses = verses(upTo.srsKey, packs)
        val picked = VerseDraw.pickSeparate(count, verses.map { it.passage }).map { verses[it].srsKey }
        if (picked.isEmpty()) return
        val isWholePack = packs.any { it.verses.lastOrNull()?.srsKey == upTo.srsKey }
        lastVerse = upTo.srsKey.takeIf { it != learningUpTo(packs)?.srsKey }
        test = ContestTest(
            if (isWholePack) upTo.packName.replace(" · ", ": ") else "${upTo.book} ${upTo.reference}",
            upTo.srsKey,
            picked,
        )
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
            val all = packs.flatMap { it.verses }
            val learning = LearningStore.shared
            val current = learning.currentKey
            return all.firstOrNull { it.srsKey == current } ?: all.lastOrNull(learning::isLearnt) ?: all.firstOrNull()
        }

        private const val testKey = "contest.test.v1"
        private const val lastVerseKey = "contest.lastVerse.v1"
    }
}
