package joel.scripturememory.model

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.double
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class WordHintsTests {

    private val vectors by lazy {
        Json.parseToJsonElement(Repo.vectors.resolve("word_hints.json").readText()).jsonObject
    }

    private fun JsonElement.value(key: String) = jsonObject.getValue(key).jsonPrimitive

    @Test
    fun testVectors() {
        val faded = vectors.getValue("faded").jsonArray
        assertTrue(faded.isNotEmpty())
        for (v in faded) {
            val state = v.value("phase").contentOrNull?.let {
                SRSCardState.newCard("a", Date.now()).copy(phase = SRSPhase.valueOf(it), interval = v.value("interval").double)
            }
            assertEquals("$v", v.value("faded").int, WordHints.valueOf(v.value("setting").content).faded(state))
        }
        val blanks = vectors.getValue("blanks").jsonArray.map { it.jsonPrimitive.content }
        assertEquals(WordHints.mostFaded + 1, blanks.size)
        blanks.forEachIndexed { step, row ->
            assertEquals(row, row.indices.joinToString("") { if (WordHints.showsBlank(it, step)) "1" else "0" })
        }
        for (v in vectors.getValue("spoken").jsonArray) {
            val words = v.jsonObject.getValue("words").jsonArray.map { it.jsonPrimitive.content }
            assertEquals(v.value("spoken").content, WordHints.spoken(v.value("section").content, words, v.value("revealed").int))
        }
    }

    @Test
    fun testNoticeOnlyOnceBlanksHaveGone() {
        assertEquals(null, WordHints.notice(0))
        assertEquals("You know this one better now, so there are fewer blanks.", WordHints.notice(1))
        assertEquals("You know this one well now, so there are no blanks.", WordHints.notice(WordHints.mostFaded))
    }

    @Test
    fun testForgettingAVerseBringsEveryBlankBack() {
        val known = SRSCardState.newCard("a", Date.now()).copy(phase = SRSPhase.review, interval = 60.0)
        assertEquals(WordHints.mostFaded, WordHints.fading.faded(known))
        assertEquals(0, WordHints.fading.faded(updateSRS(known, SRSGrade.again, Date.now())))
    }

    @Test
    fun testHardModeCarriesOver() {
        val defaults = InMemoryStore()
        assertEquals(WordHints.fading, WordHints.saved(defaults))
        defaults.putBool(WordHints.hardModeKey, true)
        assertEquals(WordHints.never, WordHints.saved(defaults))
        defaults.putBool(WordHints.hardModeKey, false)
        assertEquals(WordHints.always, WordHints.saved(defaults))
        defaults.putString(WordHints.storageKey, WordHints.fading.name)
        assertEquals(WordHints.fading, WordHints.saved(defaults))
    }
}
