package joel.scripturememory.ui.components

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.Hyphens
import androidx.compose.ui.text.style.LineBreak
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import joel.scripturememory.ui.theme.CardFont
import joel.scripturememory.ui.theme.CardFontStyle
import joel.scripturememory.ui.theme.LocalContentColor
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.min

private const val naturalLineHeight = 1.2f

object VerseFit {
    private val sizes = object : LinkedHashMap<String, Float>(128, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, Float>): Boolean = size > 512
    }

    fun style(kind: CardFontStyle, size: Float, lineSpacing: Float, density: Density): TextStyle {
        val px = with(density) { size.dp.toSp() }
        val line = with(density) { (size * naturalLineHeight + lineSpacing).dp.toSp() }
        return CardFont.style(kind, px).copy(lineHeight = line)
    }

    fun passageStyle(kind: CardFontStyle, style: TextStyle): TextStyle =
        if (kind == CardFontStyle.PrintBody) {
            style.copy(textAlign = TextAlign.Justify, hyphens = Hyphens.Auto, lineBreak = LineBreak.Paragraph)
        } else {
            style
        }

    fun height(
        measurer: TextMeasurer,
        text: String,
        width: Dp,
        size: Float,
        kind: CardFontStyle = CardFontStyle.Body,
        lineSpacing: Float,
        density: Density,
        reference: String? = null,
        referenceGap: Float = 0f,
    ): Float {
        if (width <= 1.dp) return Float.MAX_VALUE
        val constraints = Constraints(maxWidth = with(density) { width.roundToPx() })
        val style = style(kind, size, lineSpacing, density)
        val result = measurer.measure(text, passageStyle(kind, style), constraints = constraints)
        val ref = reference?.let { measurer.measure(it, style) }
        val extra = when {
            ref == null -> 0
            sharesLastLine(result, ref, constraints.maxWidth) -> ref.size.height
            else -> 2 * ref.size.height
        }
        val gapPx = if (ref == null) 0 else with(density) { referenceGap.dp.roundToPx() }
        return ceil(with(density) { (result.size.height + extra + gapPx).toDp().value })
    }

    fun fontSize(
        measurer: TextMeasurer,
        text: String,
        width: Dp,
        height: Dp,
        kind: CardFontStyle = CardFontStyle.Body,
        lineSpacing: Float,
        minSize: Float,
        maxSize: Float,
        density: Density,
        reference: String? = null,
        referenceGap: Float = 0f,
    ): Float {
        if (width <= 1.dp || height <= 1.dp || text.isEmpty()) return maxSize
        val key = "$kind|${width.value}|${height.value}|$lineSpacing|$referenceGap|$minSize|$maxSize|${density.density}|${density.fontScale}|$reference|$text"
        return sizes.getOrPut(key) {
            search(measurer, text, width, height.value, kind, lineSpacing, minSize, maxSize, density, reference, referenceGap)
        }
    }

    private fun search(
        measurer: TextMeasurer,
        text: String,
        width: Dp,
        height: Float,
        kind: CardFontStyle,
        lineSpacing: Float,
        minSize: Float,
        maxSize: Float,
        density: Density,
        reference: String?,
        referenceGap: Float,
    ): Float {
        if (height(measurer, text, width, maxSize, kind, lineSpacing, density, reference, referenceGap) <= height) return maxSize
        var low = floor(minSize * 2).toInt()
        var high = ceil(maxSize * 2).toInt()
        while (low + 1 < high) {
            val middle = (low + high) / 2
            if (height(measurer, text, width, middle / 2f, kind, lineSpacing, density, reference, referenceGap) <= height) {
                low = middle
            } else {
                high = middle
            }
        }
        return maxOf(minSize, low / 2f)
    }
}

private fun sharesLastLine(body: TextLayoutResult, closing: TextLayoutResult, width: Int): Boolean =
    body.getLineRight(body.lineCount - 1) + closing.size.width + closing.size.height * 0.5f <= width

@Composable
fun FittedVerseText(
    text: String,
    lineSpacing: Float,
    minSize: Float,
    maxSize: Float,
    modifier: Modifier = Modifier,
    kind: CardFontStyle = CardFontStyle.Body,
    reference: String? = null,
    printedLines: List<String>? = null,
    color: Color = LocalContentColor.current,
    heading: @Composable (TextStyle) -> Unit = {},
) {
    val measurer = rememberTextMeasurer()
    val density = LocalDensity.current
    BoxWithConstraints(modifier) {
        val (style, inline, referenceGap) = remember(text, reference, printedLines, maxWidth, maxHeight, lineSpacing, minSize, maxSize, kind, density) {
            if (printedLines != null) {
                val basePitch = maxSize * naturalLineHeight
                val targetPitch = maxSize * 1.28f
                val inline = basePitch * (printedLines.size + 2) > maxHeight.value
                val rows = printedLines.size + if (inline) 1 else 2
                val available = with(density) { (constraints.maxHeight / rows).toDp().value }
                val pitch = min(targetPitch, available)
                val size = min(maxSize, pitch / naturalLineHeight)
                val extraSpacing = (pitch - size * naturalLineHeight).coerceAtLeast(0f)
                return@remember Triple(VerseFit.style(kind, size, extraSpacing, density), inline, 0f)
            }
            val fullGap = if (kind == CardFontStyle.PrintBody && reference != null) 0.18f * minSize else 0f
            val tightGap = if (kind == CardFontStyle.PrintBody && reference != null) 0.10f * minSize else 0f
            val full = VerseFit.height(measurer, text, maxWidth, maxSize, kind, lineSpacing, density, reference, fullGap)
            val (style, gap) = if (full <= maxHeight.value) {
                VerseFit.style(kind, maxSize, lineSpacing, density) to fullGap
            } else {
                val tight = lineSpacing * 0.3f
                val size = VerseFit.fontSize(measurer, text, maxWidth, maxHeight, kind, tight, minSize, maxSize, density, reference, tightGap)
                VerseFit.style(kind, size, tight, density) to tightGap
            }
            val gapPx = with(density) { gap.dp.roundToPx() }
            val inline = reference != null && run {
                val body = measurer.measure(text, VerseFit.passageStyle(kind, style), constraints = Constraints(maxWidth = constraints.maxWidth))
                val ref = measurer.measure(reference, style)
                body.size.height + gapPx + 2 * ref.size.height > constraints.maxHeight &&
                    sharesLastLine(body, ref, constraints.maxWidth)
            }
            Triple(style, inline, gap)
        }
        Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.End) {
            heading(style)
            Box(Modifier.fillMaxWidth().padding(top = referenceGap.dp)) {
                if (printedLines == null) {
                    val bodyStyle = VerseFit.passageStyle(kind, style)
                    Text(
                        text,
                        Modifier.fillMaxWidth(),
                        style = bodyStyle,
                        color = color,
                        textAlign = bodyStyle.textAlign,
                    )
                } else {
                    Column(Modifier.fillMaxWidth()) {
                        printedLines.forEachIndexed { index, line ->
                            val justify = index != printedLines.lastIndex
                            Text(line, Modifier.printedLine(justify), style = style, color = color, maxLines = 1)
                        }
                    }
                }
                if (inline && reference != null) {
                    Text(reference, Modifier.align(Alignment.BottomEnd), style = style, color = color)
                }
            }
            if (!inline && reference != null) Text(reference, style = style, color = color)
        }
    }
}

private fun Modifier.printedLine(justify: Boolean) = layout { measurable, bounds ->
    val row = measurable.measure(bounds.copy(maxWidth = Constraints.Infinity))
    layout(bounds.maxWidth, row.height) {
        row.placeWithLayer(0, 0) {
            transformOrigin = TransformOrigin(0f, 0.5f)
            val ratio = bounds.maxWidth.toFloat() / row.width.coerceAtLeast(1)
            scaleX = if (justify) ratio else min(1f, ratio)
        }
    }
}
