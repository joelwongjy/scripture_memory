package joel.scripturememory.ui.study

import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import joel.scripturememory.model.Verse
import joel.scripturememory.ui.components.FittedVerseText
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.VerseFit
import joel.scripturememory.ui.pouch.PackRecallCard
import joel.scripturememory.ui.theme.AppLayout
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
    if (verse.isPrintedDEP && !peeking) {
        BoxWithConstraints(modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
            PackRecallCard(verse, minOf(maxWidth, maxHeight * AppLayout.cardAspect), revealed)
        }
        return
    }
    PaperAppearance {
        val colors = AppTheme.colors
        val ink = if (peeking) colors.secondaryLabel else colors.label
        val density = LocalDensity.current
        BoxWithConstraints(modifier.fillMaxSize().flashcardStyle(compact = !peeking)) {
            val w = maxWidth.value
            Column(Modifier.fillMaxSize()) {
                CardReference(verse, scaledTypeSize(18f, 3.25f, w))
                Spacer(Modifier.height(if (peeking) 12.dp else 5.dp))
                if (revealed) {
                    if (verse.title.isNotEmpty()) {
                        Text(
                            verse.title,
                            style = VerseFit.style(CardFontStyle.Title, scaledTypeSize(16f, 2.75f, w), if (peeking) 4f else 0f, density),
                            color = ink,
                        )
                        Spacer(Modifier.height(if (peeking) 8.dp else 4.dp))
                    }
                    FittedVerseText(
                        text = verse.verse,
                        lineSpacing = 5f,
                        minSize = if (peeking) 10f else minOf(10f, w * 0.027f),
                        maxSize = scaledTypeSize(16f, 3f, w),
                        modifier = Modifier.weight(1f).fillMaxWidth(),
                        color = ink,
                    )
                } else {
                    Text("Tap to reveal", style = AppType.subheadline, color = colors.secondaryLabel)
                    Spacer(Modifier.weight(1f))
                }
                if (showCardLabel) {
                    Spacer(Modifier.height(if (peeking) 16.dp else 6.dp))
                    Text(
                        cardLabel,
                        style = AppType.caption.copy(
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.Medium,
                            lineHeight = if (peeking) AppType.caption.lineHeight else with(density) { 15.dp.toSp() },
                        ),
                        color = colors.secondaryLabel,
                        maxLines = if (peeking) 1 else 2,
                        autoSize = if (peeking) null else with(density) {
                            TextAutoSize.StepBased(9.dp.toSp(), 12.5.dp.toSp(), 0.5.dp.toSp())
                        },
                    )
                }
            }
        }
    }
}
