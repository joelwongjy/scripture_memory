package joel.scripturememory.ui.pouch

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.hasScrollAction
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.test.platform.app.InstrumentationRegistry
import joel.scripturememory.model.Verse
import joel.scripturememory.model.VerseCatalog
import joel.scripturememory.ui.study.AnswerCard
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppTheme
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class CardTextFitTests {
    @get:Rule
    val compose = createComposeRule()

    private data class Shown(val verse: Verse, val width: Float, val fontScale: Float, val front: Boolean)

    private val cards: List<Verse> by lazy {
        val assets = InstrumentationRegistry.getInstrumentation().targetContext.assets
        VerseCatalog.configure({ assets.open(it) }, null, null)
        (VerseCatalog.packs("NIV84", "verseData.json") + VerseCatalog.packs("NIV11", "verseDataNIV11.json"))
            .flatMap { it.verses }
            .distinctBy { listOf(it.packName, it.title, it.book, it.reference, it.verse, it.version, it.subpack) }
    }

    @Test
    fun everyCardFitsItsText() {
        var shown by mutableStateOf(Shown(cards.first(), 256f, 1f, true))
        compose.setContent {
            val base = LocalDensity.current
            CompositionLocalProvider(LocalDensity provides Density(base.density, shown.fontScale)) {
                AppTheme {
                    PaperAppearance {
                        Box(Modifier.testTag("card")) {
                            if (shown.front) PouchVerseCard(shown.verse, isLearnt = true, width = shown.width.dp)
                            else PackRecallCard(shown.verse, shown.width.dp, revealed = false)
                        }
                    }
                }
            }
        }

        val problems = mutableListOf<String>()
        for (width in listOf(256f, 360f)) {
            for (fontScale in listOf(1f, 2f)) {
                for (front in listOf(true, false)) {
                    for (verse in cards) {
                        compose.runOnIdle { shown = Shown(verse, width, fontScale, front) }
                        compose.waitForIdle()
                        val face = if (front) "visible" else "hidden"
                        problems += problems().map {
                            "${verse.packName} · ${verse.book} ${verse.reference} ($face, ${width.toInt()}dp, text ×$fontScale): $it"
                        }
                    }
                }
            }
        }
        problems.forEach { android.util.Log.w("CardTextFit", it) }
        assertTrue("${problems.size} problems:\n" + problems.take(40).joinToString("\n"), problems.isEmpty())
    }

    @Test
    fun longAnswersRemainReadable() {
        val longCards = (cards.sortedByDescending { it.verse.length }.take(12) +
            cards.sortedByDescending { it.title.length }.take(8)).distinct()
        var shown by mutableStateOf(Shown(longCards.first(), 256f, 1f, true))
        compose.setContent {
            val base = LocalDensity.current
            CompositionLocalProvider(LocalDensity provides Density(base.density, shown.fontScale)) {
                AppTheme {
                    val height = shown.width / AppLayout.cardAspect
                    Box(Modifier.size(shown.width.dp, height.dp).testTag("card")) {
                        AnswerCard(shown.verse, revealed = true)
                    }
                }
            }
        }
        val problems = mutableListOf<String>()
        for (width in listOf(256f, 330f)) {
            for (scale in listOf(1f, 2f)) {
                for (verse in longCards) {
                    compose.runOnIdle { shown = Shown(verse, width, scale, true) }
                    compose.waitForIdle()
                    compose.onAllNodesWithText(verse.verse, useUnmergedTree = true).assertCountEquals(1)
                    compose.onAllNodes(hasScrollAction(), useUnmergedTree = true).assertCountEquals(0)
                    problems += problems().map { "${verse.book} ${verse.reference} ($width dp, ×$scale) $it" }
                }
            }
        }
        assertTrue("${problems.size} issues:\n" + problems.take(12).joinToString("\n"), problems.isEmpty())
    }

    @Test
    fun depFlashcardRevealsThePrintedFaceOnlyAfterRecall() {
        val verse = cards.first { it.isPrintedDEP && it.book == "Psalm" && it.reference == "143:8, 10" }
        val reference = "${verse.book} ${verse.reference}"
        var revealed by mutableStateOf(false)
        compose.setContent {
            AppTheme {
                Box(Modifier.size(330.dp, 198.dp).testTag("card")) {
                    AnswerCard(verse, revealed = revealed)
                }
            }
        }

        fun count(text: String, n: Int) = compose.onAllNodesWithText(text, useUnmergedTree = true).assertCountEquals(n)
        count(reference, 1)
        count("Tap to reveal", 1)
        count(verse.verse, 0)
        count("4) ${verse.title}", 0)
        compose.runOnIdle { revealed = true }
        count("4) ${verse.title}", 1)
        count("(2-8)", 1)
        count(reference, 2)
        count("Tap to reveal", 0)
        count(verse.verse, 1)
        count("II. Quiet Time", 1)
        assertTrue(problems().isEmpty())
        compose.runOnIdle { revealed = false }
        count("Tap to reveal", 1)
        count(verse.verse, 0)
        count(reference, 1)
    }

    @Test
    fun flashcardsMatchThePackFaceAcrossDecksAndKeepTheSameSize() {
        val samples = listOf(
            cards.first { it.packName == "5 Assurances" },
            cards.first { it.packName == "TMS 60" },
            cards.first { it.packName.startsWith("TMS 180") },
            cards.first { it.isPrintedDEP && it.pinnedVersion != null },
            Verse(-1, "", "A verse without a title.", "Jude", "1:3", "", version = "NASB95", packName = "OYO"),
        )
        var verse by mutableStateOf(samples.first())
        var reveal by mutableStateOf(false)
        var inPack by mutableStateOf(false)
        compose.setContent {
            AppTheme {
                Box(Modifier.size(330.dp, 198.dp).testTag("card")) {
                    if (inPack) PackRecallCard(verse, 330.dp, revealed = true)
                    else AnswerCard(verse, revealed = reveal)
                }
            }
        }
        val card = compose.onNodeWithTag("card", useUnmergedTree = true)
        val bounds = card.fetchSemanticsNode().boundsInRoot
        for (sample in samples) {
            compose.runOnIdle { verse = sample; reveal = false; inPack = false }
            compose.onAllNodesWithText("Tap to reveal", useUnmergedTree = true).assertCountEquals(1)
            compose.onAllNodesWithText(sample.verse, useUnmergedTree = true).assertCountEquals(0)
            compose.runOnIdle { reveal = true }
            compose.onAllNodesWithText(sample.verse, useUnmergedTree = true).assertCountEquals(1)
            compose.onAllNodes(hasScrollAction(), useUnmergedTree = true).assertCountEquals(0)
            assertTrue(card.fetchSemanticsNode().boundsInRoot == bounds)
            val answer = card.captureToImage().asAndroidBitmap()
            compose.runOnIdle { inPack = true }
            assertTrue(sample.packName, answer.sameAs(card.captureToImage().asAndroidBitmap()))
        }
    }

    @Test
    fun liftingFromANarrowRowPreservesThePrintedVerseAndFooter() {
        val verse = cards.first { it.packName == "5 Assurances" }
        var source by mutableStateOf<Rect?>(null)
        compose.setContent {
            AppTheme {
                Box(Modifier.fillMaxSize()) {
                    val slot = source
                    if (slot == null) {
                        Box(Modifier.offset(16.dp, 100.dp).testTag("row")) {
                            ListCard(verse, 280.dp) { _, _ -> }
                        }
                    } else {
                        PackRecallScreen(verse, slot, onReveal = {}, onClose = {})
                    }
                }
            }
        }

        fun bounds(text: String) = compose.onNodeWithText(text, useUnmergedTree = true).fetchSemanticsNode().boundsInRoot
        val slot = compose.onNodeWithTag("row").fetchSemanticsNode().boundsInRoot
        val labels = listOf(verse.verse, "Beginning with Christ")
        val positions = labels.associateWith(::bounds)
        // The first frame of the lift is also the frame handed back to the row on close.
        compose.mainClock.autoAdvance = false
        compose.runOnIdle { source = slot }
        compose.mainClock.advanceTimeByFrame()
        for ((text, original) in positions) {
            val lifted = bounds(text)
            assertTrue("$text moved from $original to $lifted", original.inflate(1f).contains(lifted) && lifted.inflate(1f).contains(original))
        }
    }

    private fun problems(): List<String> {
        val card = compose.onNodeWithTag("card", useUnmergedTree = true).fetchSemanticsNode()
        val bounds = card.boundsInRoot
        val found = mutableListOf<String>()
        texts(card).forEach { (node, layout) ->
            val text = node.config.getOrNull(SemanticsProperties.Text)?.joinToString("").orEmpty()
            val label = "\"${text.take(40)}${if (text.length > 40) "…" else ""}\""
            val widest = (0 until layout.lineCount).maxOfOrNull { layout.getLineRight(it) - layout.getLineLeft(it) } ?: 0f
            val extraWidth = widest - layout.size.width
            val extraHeight = layout.multiParagraph.height - layout.size.height
            val ellipsized = (0 until layout.lineCount).any(layout::isLineEllipsized)
            if (ellipsized || layout.multiParagraph.didExceedMaxLines || extraHeight > 1f || extraWidth > 1f) found += "$label is cut off"
            if (!bounds.inflate(0.5f).contains(node.boundsInRoot)) found += "$label spills outside the card"
        }
        return found
    }

    private fun Rect.contains(other: Rect) =
        other.left >= left && other.top >= top && other.right <= right && other.bottom <= bottom

    private fun texts(node: SemanticsNode): List<Pair<SemanticsNode, TextLayoutResult>> {
        val own = node.config.getOrNull(SemanticsActions.GetTextLayoutResult)?.action?.let { action ->
            val results = mutableListOf<TextLayoutResult>()
            action(results)
            results.firstOrNull()?.let { node to it }
        }
        return listOfNotNull(own) + node.children.flatMap(::texts)
    }
}
