package joel.scripturememory.ui.study

import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import joel.scripturememory.model.Verse
import joel.scripturememory.ui.pouch.PackRecallCard
import joel.scripturememory.ui.theme.AppLayout

@Composable
internal fun AnswerCard(verse: Verse, revealed: Boolean, modifier: Modifier = Modifier) {
    BoxWithConstraints(modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
        PackRecallCard(verse, minOf(maxWidth, maxHeight * AppLayout.cardAspect), revealed, showTapHint = true)
    }
}
