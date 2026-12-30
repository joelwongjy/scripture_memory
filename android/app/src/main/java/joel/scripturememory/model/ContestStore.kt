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

    val lastVerse: String? get() = defaults.getString(lastVerseKey)

    fun create(upTo: Verse, packs: List<Pack>, count: Int) {
        val verses = verses(upTo.srsKey, packs)
        val picked = VerseDraw.pickSeparate(count, verses.map { it.passage }).map { verses[it].srsKey }
        if (picked.isEmpty()) return
        val isWholePack = packs.any { it.verses.lastOrNull()?.srsKey == upTo.srsKey }
        val label = if (isWholePack) upTo.packName else VerseNumbering.code(upTo) ?: upTo.packName
        defaults.putString(lastVerseKey, upTo.srsKey)
        test = ContestTest(label, upTo.srsKey, picked)
    }

    companion object {
        lateinit var shared: ContestStore
            internal set

        const val defaultCount = 15

        fun verses(upTo: String?, packs: List<Pack>): List<Verse> {
            val all = packs.flatMap { it.verses }
            return all.take(all.indexOfFirst { it.srsKey == upTo } + 1)
        }

        private const val testKey = "contest.test.v1"
        private const val lastVerseKey = "contest.lastVerse.v1"
    }
}
