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

    private var leftOut: Set<String>
        get() = defaults.getString(leftOutKey)
            ?.let { runCatching { json.decodeFromString<Set<String>>(it) }.getOrNull() }
            .orEmpty()
        set(value) = defaults.putString(leftOutKey, json.encodeToString(value))

    fun includes(pack: Pack): Boolean = pack.userPackID !in leftOut

    fun include(pack: Pack, isIncluded: Boolean) {
        val id = pack.userPackID ?: return
        leftOut = if (isIncluded) leftOut - id else leftOut + id
    }

    fun create(upTo: Verse, packs: List<Pack>, own: List<Pack>, count: Int) {
        val verses = verses(upTo.srsKey, packs) + own.flatMap(::testable)
        val picked = VerseDraw.pickSeparate(count, verses.map { it.passage }).map { verses[it].srsKey }
        if (picked.isEmpty()) return
        val isWholePack = packs.any { it.verses.lastOrNull()?.srsKey == upTo.srsKey }
        val packName = upTo.packName.replace(" · ", ": ")
        val base = if (isWholePack) packName else VerseNumbering.code(upTo) ?: packName
        defaults.putString(lastVerseKey, upTo.srsKey)
        val isEverything = upTo.srsKey == packs.lastOrNull()?.verses?.lastOrNull()?.srsKey && own.size == ownPacks.size
        test = ContestTest(
            if (isEverything) "" else ContestTest.label(base, own.map { it.name }),
            upTo.srsKey,
            picked,
            ownPacks = own.mapNotNull { it.userPackID },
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

        fun learntSoFar(packs: List<Pack>): Verse? {
            val all = packs.flatMap { it.verses }
            val learning = LearningStore.shared
            val next = all.indexOfFirst { it.srsKey == learning.currentKey }
            if (next > 0) return all[next - 1]
            return all.lastOrNull(learning::isLearnt) ?: packs.firstOrNull { it.verses.size >= defaultCount }?.verses?.lastOrNull()
        }

        val ownPacks: List<Pack> get() = UserPackStore.packs.filter { testable(it).isNotEmpty() }

        fun testable(pack: Pack): List<Verse> = pack.verses.filter { it.book.isNotEmpty() && it.reference.isNotEmpty() }

        private const val leftOutKey = "contest.leftOutOwnPacks.v1"
        private const val testKey = "contest.test.v1"
        private const val lastVerseKey = "contest.lastVerse.v1"
    }
}
