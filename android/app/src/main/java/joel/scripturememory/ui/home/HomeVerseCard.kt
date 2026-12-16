package joel.scripturememory.ui.home

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import joel.scripturememory.R
import joel.scripturememory.model.Verse
import joel.scripturememory.ui.components.Icon
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.pouch.PaperAppearance
import joel.scripturememory.ui.pouch.PouchVerseCard
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.CardFont
import joel.scripturememory.ui.theme.CardFontStyle

@Composable
internal fun HomeVerseCard(verse: Verse, isLearnt: Boolean, width: Dp) {
    PaperAppearance {
        PouchVerseCard(verse, isLearnt, width, Modifier.clearAndSetSemantics {}) {
            val accent = AppTheme.colors.accent
            val size = with(LocalDensity.current) { (width * 0.029f).toSp() }
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(width * 0.007f),
            ) {
                val style = CardFont.style(CardFontStyle.PrintBody, size).copy(fontWeight = FontWeight.SemiBold)
                Text("Read", style = style, color = accent, maxLines = 1)
                Icon(R.drawable.ic_caret_right, size = width * 0.028f, tint = accent)
            }
        }
    }
}
