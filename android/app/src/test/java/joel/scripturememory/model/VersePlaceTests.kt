package joel.scripturememory.model

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.boolean
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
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
    fun testContestStartsAtTheVerseBeingLearnt() {
        val cases = Json.parseToJsonElement(Repo.vectors.resolve("contest_start.json").readText())
            .jsonObject.getValue("cases").jsonArray.map { it.jsonObject }
        assertTrue(cases.isNotEmpty())
        for (c in cases) {
            fun keys(name: String) = c.getValue(name).jsonArray.map { it.jsonPrimitive.content }
            assertEquals(
                c.text("name"),
                c.getValue("expected").jsonPrimitive.contentOrNull,
                ContestTest.startKey(keys("shipped"), keys("own"), c.getValue("current").jsonPrimitive.contentOrNull, keys("learnt").toSet()),
            )
        }
    }

    @Test
    fun testOverlaps() {
        val pairs = vectors.getValue("overlaps").jsonArray
        assertTrue(pairs.isNotEmpty())
        for (pair in pairs) {
            val a = VersePassage.of(pair.text("book"), pair.text("a"))
            val b = VersePassage.of(pair.text("book"), pair.text("b"))
            val expected = pair.jsonObject.getValue("overlaps").jsonPrimitive.boolean
            assertEquals("$pair", expected, a.overlaps(b))
            assertEquals("$pair", expected, b.overlaps(a))
        }
        assertFalse(VersePassage.of("John", "3:16").overlaps(VersePassage.of("1 John", "3:16")))
    }

    @Test
    fun testContestNeverPicksOverlappingVerses() {
        val passages = listOf(
            "1 Thessalonians" to "5:17", "1 Thessalonians" to "5:18", "1 Thessalonians" to "5:17-18",
            "Isaiah" to "55:11", "Isaiah" to "55:10-11", "John" to "3:16", "John" to "3:16",
        ).map { (book, reference) -> VersePassage.of(book, reference) }
        assertEquals(3, VersePassage.separateCount(passages))
        repeat(200) {
            assertEquals(3, VerseDraw.pickSeparate(3, passages).size)
            val picked = VerseDraw.pickSeparate(10, passages)
            for (i in picked) for (j in picked) if (i != j) assertFalse(passages[i].overlaps(passages[j]))
        }
        assertEquals(0, VersePassage.separateCount(emptyList()))
        assertEquals(emptyList<Int>(), VerseDraw.pickSeparate(0, passages))
    }

    @Test
    fun testContestSavedByAnEarlierVersionStillOpens() {
        val json = Json { ignoreUnknownKeys = true }
        val old = json.decodeFromString<ContestTest>(
            """{"upTo":"DEP 2 and OYO","lastKey":"a","keys":["a"],"showsAnswers":true,"ownPacks":["1"]}""",
        )
        assertEquals(ContestTest("DEP 2 and OYO", "a", listOf("a"), showsAnswers = true), old)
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
