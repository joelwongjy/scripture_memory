package joel.scripturememory.ui.study

import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import joel.scripturememory.model.StudyWindow
import joel.scripturememory.model.Verse
import joel.scripturememory.ui.pouch.PackRecallCard
import joel.scripturememory.ui.theme.AppLayout

@Composable
internal fun AnswerCard(verse: Verse, revealed: Boolean, modifier: Modifier = Modifier) {
    BoxWithConstraints(modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
        val width = minOf(maxWidth, maxHeight * AppLayout.cardAspect)
        val normal = width / AppLayout.cardAspect
        val height = StudyWindow.grownHeight(normal.value, LocalDensity.current.studyGrowth, maxOf(normal, maxHeight).value)
        PackRecallCard(verse, width, revealed, cardHeight = height.dp)
    }
}
