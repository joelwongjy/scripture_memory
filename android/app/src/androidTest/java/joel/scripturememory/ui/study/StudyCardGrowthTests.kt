package joel.scripturememory.ui.study

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import joel.scripturememory.model.CardSection
import joel.scripturememory.model.Verse
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppTheme
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class StudyCardGrowthTests {
    @get:Rule
    val compose = createComposeRule()

    private data class Shown(val verse: Verse, val width: Float, val grown: Float, val scale: Float, val revealed: Boolean)

    @Test
    fun largeTextIsNeverCutOff() {
        val verses = listOf(
            Verse(-1, "Christ the Center", "Therefore, if anyone is in Christ, he is a new creation; the old has gone, the new has come!", "2 Corinthians", "5:17", ""),
            Verse(-2, "Assurance of Victory", "No temptation has seized you except what is common to man. And God is faithful; he will not let you be tempted beyond what you can bear. But when you are tempted, he will also provide a way out so that you can stand up under it.", "1 Corinthians", "10:13", ""),
            Verse(-3, "", "May God himself, the God of peace, sanctify you through and through.", "1 Thessalonians", "5:23-24", "", version = "NASB95"),
        )
        var shown by mutableStateOf(Shown(verses.first(), 330f, 1f, 1f, false))
        compose.setContent {
            val base = LocalDensity.current
            CompositionLocalProvider(LocalDensity provides Density(base.density, shown.scale)) {
                AppTheme {
                    Box(Modifier.size(shown.width.dp, (shown.width / AppLayout.cardAspect * shown.grown).dp)) {
                        val words = if (shown.revealed) 200 else 0
                        FlashcardView(shown.verse, "A-1 · Live the New Life", words, words, CardSection.verse, isCurrentLearning = true)
                    }
                }
            }
        }
        val problems = mutableListOf<String>()
        for (verse in verses) for (width in listOf(288f, 328f, 379f)) {
            for ((scale, grown) in listOf(1f to 1f, 1.3f to 1.69f, 2f to 2f, 2f to 3f)) for (revealed in listOf(false, true)) {
                if (width < 320f && scale == 1f) continue
                compose.runOnIdle { shown = Shown(verse, width, grown, scale, revealed) }
                compose.waitForIdle()
                val nodes = compose.onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsActions.GetTextLayoutResult), useUnmergedTree = true)
                    .fetchSemanticsNodes()
                assertTrue(nodes.isNotEmpty())
                for (node in nodes) {
                    val layouts = mutableListOf<TextLayoutResult>()
                    node.config[SemanticsActions.GetTextLayoutResult].action?.invoke(layouts)
                    layouts.filter { if (it.layoutInput.maxLines == 1) it.isLineEllipsized(0) else it.didOverflowHeight }
                        .mapTo(problems) { "${shown.verse.reference} ${shown.width} x${shown.grown} text x${shown.scale} ${shown.revealed}: ${it.layoutInput.text.take(24)}" }
                }
            }
        }
        assertTrue(problems.joinToString("\n"), problems.isEmpty())
    }
}
