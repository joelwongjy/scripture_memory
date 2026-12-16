package joel.scripturememory.ui.study

import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import joel.scripturememory.model.Verse
import joel.scripturememory.ui.components.FittedVerseText
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.VerseFit
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import joel.scripturememory.ui.theme.CardFontStyle

@Composable
fun AnswerCard(
    verse: Verse,
    cardLabel: String,
    revealed: Boolean,
    showCardLabel: Boolean,
    modifier: Modifier = Modifier,
    peeking: Boolean = false,
) {
    PaperAppearance {
        val colors = AppTheme.colors
        val ink = if (peeking) colors.secondaryLabel else colors.label
        val density = LocalDensity.current
        BoxWithConstraints(modifier.fillMaxSize().flashcardStyle()) {
            val w = maxWidth.value
            val scroll = if (peeking) Modifier else key(verse.id) { Modifier.verticalScroll(rememberScrollState()) }
            Column(Modifier.fillMaxSize().then(scroll)) {
                CardReference(verse, scaledTypeSize(18f, 3.25f, w))
                Spacer(Modifier.height(12.dp))
                if (revealed) {
                    if (verse.title.isNotEmpty()) {
                        Text(
                            verse.title,
                            style = VerseFit.style(CardFontStyle.Title, scaledTypeSize(16f, 2.75f, w), 4f, density),
                            color = ink,
                        )
                        Spacer(Modifier.height(8.dp))
                    }
                    val size = scaledTypeSize(16f, 3f, w)
                    if (peeking) {
                        FittedVerseText(
                            text = verse.verse,
                            lineSpacing = 5f,
                            minSize = 10f,
                            maxSize = size,
                            modifier = Modifier.weight(1f).fillMaxWidth(),
                            color = ink,
                        )
                    } else {
                        Text(verse.verse, style = VerseFit.style(CardFontStyle.Body, size, 4f, density), color = ink)
                        Spacer(Modifier.weight(1f))
                    }
                } else {
                    Text("Tap to reveal", style = AppType.subheadline, color = colors.secondaryLabel)
                    Spacer(Modifier.weight(1f))
                }
                if (showCardLabel) {
                    Spacer(Modifier.height(16.dp))
                    Text(
                        cardLabel,
                        style = AppType.caption.copy(fontSize = 12.5.sp, fontWeight = FontWeight.Medium),
                        color = colors.secondaryLabel,
                        maxLines = if (peeking) 1 else Int.MAX_VALUE,
                    )
                }
            }
        }
    }
}
