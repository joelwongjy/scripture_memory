package joel.scripturememory.ui.home

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.layout.FirstBaseline
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import joel.scripturememory.model.Pack
import joel.scripturememory.ui.components.Icon
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.pressable
import joel.scripturememory.ui.packs.PackCover
import joel.scripturememory.ui.packs.ShadowRadiusScale
import joel.scripturememory.ui.pouch.PaperAppearance
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import joel.scripturememory.ui.theme.CardTitleFamily
import joel.scripturememory.ui.theme.InterText
import joel.scripturememory.ui.theme.PouchInk
import joel.scripturememory.ui.theme.isAccessibilityTextSize
import kotlin.math.abs

private fun Modifier.objectShadow(shape: Shape): Modifier = dropShadow(shape) {
    radius = 5.dp.toPx() * ShadowRadiusScale
    color = Color.Black
    alpha = 0.16f
    offset = Offset(0f, 3.dp.toPx())
}

@Composable
internal fun RoundSymbolButton(
    icon: Int,
    label: String,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    onClick: () -> Unit,
) {
    val colors = AppTheme.colors
    Box(
        modifier
            .size(AppLayout.minTapTarget)
            .alpha(if (enabled) 1f else 0.35f)
            .semantics { contentDescription = label }
            .pressable(enabled = enabled, pressedScale = 0.92f, onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Box(Modifier.size(34.dp).clip(CircleShape).background(colors.fill), contentAlignment = Alignment.Center) {
            Icon(icon, size = 17.dp, tint = colors.label)
        }
    }
}

@Composable
internal fun PackFan(packs: List<Pack>, modifier: Modifier = Modifier, width: Dp = 78.dp) {
    val shown = packs.take(3)
    val middle = (shown.size - 1) / 2f
    val shape = RoundedCornerShape(7.dp)
    val spread = if (shown.size < 2) 1f else if (shown.size == 2) 1.245f else 1.45f
    Box(
        modifier.size(width * spread, width * 0.9f).clearAndSetSemantics {},
        contentAlignment = Alignment.Center,
    ) {
        shown.indices.reversed().forEach { i ->
            val turn = i - middle
            PackCover(
                shown[i],
                Modifier
                    .offset(x = width * (turn * 0.2f), y = (abs(turn) * 5 + turn * 3).dp)
                    .rotate(turn * 9)
                    .width(width)
                    .objectShadow(shape)
                    .border(AppLayout.hairline, Color.Black.copy(alpha = 0.08f), shape),
                cornerRadius = 7.dp,
                showsShadow = false,
            )
        }
    }
}

private val verseLines = listOf(66.dp, 66.dp, 66.dp, 38.dp)

@Composable
internal fun VerseCardFan() {
    PaperAppearance {
        Box(Modifier.clearAndSetSemantics {}, contentAlignment = Alignment.Center) {
            VerseCardArt(Modifier.offset(x = 14.dp, y = 5.dp).rotate(9f)) {}
            VerseCardArt(Modifier.offset(x = 3.dp, y = (-2).dp).rotate(1f)) {}
            VerseCardArt(Modifier.offset(x = (-10).dp, y = 2.dp).rotate(-8f)) {
                val ink = PouchInk.body(AppTheme.isDark)
                val size = with(LocalDensity.current) { 9.dp.toSp() }
                Text(
                    "John 3:16",
                    Modifier.layout { measurable, constraints ->
                        val text = measurable.measure(constraints.copy(minHeight = 0, maxHeight = Constraints.Infinity))
                        val capHeight = 6.3.dp.roundToPx()
                        layout(text.width, capHeight) { text.place(0, capHeight - text[FirstBaseline]) }
                    },
                    style = AppType.caption2.copy(fontFamily = CardTitleFamily, fontSize = size, lineHeight = size, fontWeight = FontWeight.Bold),
                    color = ink,
                    maxLines = 1,
                )
                Spacer(Modifier.weight(1f))
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    verseLines.forEach { line ->
                        Box(Modifier.width(line).height(2.dp).background(ink.copy(alpha = 0.22f), CircleShape))
                    }
                }
            }
        }
    }
}

@Composable
private fun VerseCardArt(modifier: Modifier, content: @Composable ColumnScope.() -> Unit) {
    val shape = RoundedCornerShape(3.dp)
    val dark = AppTheme.isDark
    Column(
        modifier
            .size(84.dp, 84.dp / AppLayout.cardAspect)
            .objectShadow(shape)
            .background(PouchInk.paper(dark), shape)
            .border(AppLayout.hairline, PouchInk.edgeLine(dark), shape)
            .padding(9.dp),
    ) { content() }
}

private val lineWidths = listOf(30.dp, 22.dp, 33.dp, 26.dp)

@Composable
internal fun TestPaperArt() {
    Box(Modifier.clearAndSetSemantics {}, contentAlignment = Alignment.Center) {
        PaperSheet(Modifier.offset(x = 9.dp, y = 2.dp).rotate(7f)) {}
        PaperSheet(Modifier.offset(x = (-5).dp).rotate(-4f)) {
            lineWidths.forEachIndexed { i, line ->
                Row(
                    Modifier.height(9.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(5.dp),
                ) {
                    val size = with(LocalDensity.current) { 8.dp.toSp() }
                    Text(
                        "${i + 1}",
                        Modifier.width(7.dp),
                        style = AppType.caption2.copy(fontFamily = InterText, fontSize = size, lineHeight = size, fontWeight = FontWeight.Bold),
                        color = Color(0xFF222222),
                    )
                    Box(Modifier.width(line).height(3.dp).background(Color.Black.copy(alpha = 0.16f), CircleShape))
                }
            }
        }
    }
}

@Composable
private fun PaperSheet(modifier: Modifier, content: @Composable () -> Unit) {
    val shape = RoundedCornerShape(6.dp)
    Column(
        modifier
            .size(62.dp, 78.dp)
            .objectShadow(shape)
            .background(if (AppTheme.isDark) Color(0xFFE6E6E6) else Color(0xFFFEFEFE), shape)
            .border(0.5.dp, Color.Black.copy(alpha = 0.07f), shape),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterVertically),
    ) { content() }
}

@Composable
internal fun StatRow(stats: List<Pair<String, String>>, modifier: Modifier = Modifier) {
    val colors = AppTheme.colors
    val stat = @Composable { index: Int, each: Modifier ->
        val (label, value) = stats[index]
        Column(each.semantics(mergeDescendants = true) {}, horizontalAlignment = Alignment.CenterHorizontally) {
            Text(value, style = AppType.title2.copy(fontFeatureSettings = "tnum"), color = colors.label)
            Text(label, style = AppType.footnote, color = colors.secondaryLabel, textAlign = TextAlign.Center)
        }
    }
    if (isAccessibilityTextSize()) {
        Column(modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            stats.indices.forEach { stat(it, Modifier.fillMaxWidth()) }
        }
    } else {
        Row(modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            stats.indices.forEach { i ->
                if (i > 0) Box(Modifier.width(AppLayout.outline).height(36.dp).background(colors.line))
                stat(i, Modifier.weight(1f))
            }
        }
    }
}
