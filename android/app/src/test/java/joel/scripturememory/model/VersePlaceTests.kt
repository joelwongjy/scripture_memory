package joel.scripturememory.model

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class VersePlaceTests {

    private val vectors by lazy {
        Json.parseToJsonElement(Repo.vectors.resolve("verse_place.json").readText()).jsonObject
    }

    private fun JsonElement.text(key: String) = jsonObject.getValue(key).jsonPrimitive.content

    @Test
    fun testVectors() {
        val references = vectors.getValue("references").jsonArray
        assertTrue(references.isNotEmpty())
        for (r in references) {
            assertEquals(r.text("identity"), VersePlace.identity(r.text("book"), r.text("reference")))
        }
        val expected = vectors.getValue("groups").jsonArray.map { group ->
            Triple(
                group.text("name"),
                group.text("testament"),
                group.jsonObject.getValue("indices").jsonArray.map { it.jsonPrimitive.int },
            )
        }
        val groups = BookGroup.groups(references.map { it.text("book") to it.text("reference") })
        assertEquals(expected, groups.map { Triple(it.name, it.testament.title, it.indices) })
    }

    @Test
    fun testDrawNeverRepeatsAReference() {
        val identities = listOf("a", "b", "a", "c", "b", "d")
        repeat(200) {
            assertEquals(listOf("a", "b", "c", "d"), VerseDraw.pick(10, identities).map { identities[it] }.sorted())
        }
    }

    @Test
    fun testDrawUsesUpFreshVersesFirst() {
        val identities = listOf("a", "b", "c", "d")
        repeat(100) {
            assertEquals(setOf("c", "d"), VerseDraw.pick(2, identities, setOf("a", "b")).map { identities[it] }.toSet())
            val last = VerseDraw.pick(2, identities, setOf("a", "b", "c")).map { identities[it] }
            assertEquals("d", last.first())
            assertEquals(2, last.size)
        }
        assertEquals(emptyList<Int>(), VerseDraw.pick(2, emptyList()))
    }

    @Test
    fun testSpanStaysInOrder() {
        fun label(span: VerseSpan) = span.label { "${it + 1}" }
        val whole = VerseSpan(26)
        assertEquals("All verses", label(whole))
        val from = whole.startingAt(11)
        assertEquals("From 12", label(from))
        assertEquals(15, from.size)
        assertEquals("12 to 20", label(from.endingAt(19)))
        val upTo = from.endingAt(9)
        assertEquals("Up to 10", label(upTo))
        assertEquals("Only 10", label(upTo.startingAt(9)))
        assertEquals("From 21", label(upTo.startingAt(20)))
    }
}
