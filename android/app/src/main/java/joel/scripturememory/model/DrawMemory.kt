package joel.scripturememory.model

import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

@Serializable
data class DrawMemory(
    val packs: List<String> = emptyList(),
    val ranges: Map<String, List<String>> = emptyMap(),
) {
    fun save() = AppDefaults.standard.putString(key, Json.encodeToString(this))

    fun span(pack: Pack): VerseSpan {
        val whole = VerseSpan(pack.verses.size)
        val ends = ranges[pack.name]?.takeIf { it.size == 2 } ?: return whole
        val first = pack.verses.indexOfFirst { it.srsKey == ends[0] }
        val last = pack.verses.indexOfFirst { it.srsKey == ends[1] }
        return if (first in 0..last) VerseSpan(pack.verses.size, first, last) else whole
    }

    fun remembering(span: VerseSpan, pack: Pack): DrawMemory = copy(
        ranges = if (span.isWhole) {
            ranges - pack.name
        } else {
            ranges + (pack.name to listOf(pack.verses[span.first].srsKey, pack.verses[span.last].srsKey))
        },
    )

    companion object {
        private const val key = "draw.memory.v1"

        fun load(): DrawMemory = AppDefaults.standard.getString(key)
            ?.let { runCatching { Json.decodeFromString<DrawMemory>(it) }.getOrNull() } ?: DrawMemory()
    }
}
