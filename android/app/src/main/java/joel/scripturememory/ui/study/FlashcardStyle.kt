package joel.scripturememory.ui.study

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.unit.dp
import joel.scripturememory.ui.components.PaperShape
import joel.scripturememory.ui.components.softShadow
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.PouchInk

@Composable
internal fun Modifier.flashcardStyle(): Modifier {
    val isDark = AppTheme.isDark
    return this
        .softShadow(PaperShape, 8.dp)
        .clip(PaperShape)
        .background(PouchInk.paper(isDark))
        .border(AppLayout.hairline, PouchInk.edgeLine(isDark), PaperShape)
        .padding(AppLayout.cardPadding)
}
