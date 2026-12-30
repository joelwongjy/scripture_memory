package joel.scripturememory.ui.home

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.Dp
import joel.scripturememory.model.Verse
import joel.scripturememory.ui.pouch.PaperAppearance
import joel.scripturememory.ui.pouch.PouchVerseCard

@Composable
internal fun HomeVerseCard(verse: Verse, isLearnt: Boolean, width: Dp) {
    PaperAppearance { PouchVerseCard(verse, isLearnt, width, Modifier.clearAndSetSemantics {}) }
}
