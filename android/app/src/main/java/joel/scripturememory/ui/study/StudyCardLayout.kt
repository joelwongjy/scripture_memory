package joel.scripturememory.ui.study

import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import joel.scripturememory.model.CardSection
import joel.scripturememory.model.DiffWord
import joel.scripturememory.model.PackListLayout
import joel.scripturememory.model.StudyWindow
import joel.scripturememory.model.SubmitField
import joel.scripturememory.model.SubmitResult
import joel.scripturememory.model.Verse
import joel.scripturememory.ui.components.VerseFit
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.CardFontStyle
import kotlin.math.max
import kotlin.math.min

internal val Density.studyGrowth: Float get() = min(fontScale, StudyWindow.largestGrowth)

private val cardPadding = AppLayout.cardPadding.value

internal object TypeScale {
    fun small(scale: Float): Float = min(scale, 1.5f)

    fun largest(growth: Float, fits: (Float) -> Boolean): Float {
        var scale = growth
        while (scale > 1f) {
            if (fits(scale)) return scale
            scale -= 0.05f
        }
        return 1f
    }
}

internal class CardMeasure(private val measurer: TextMeasurer, private val density: Density) {
    fun height(text: String, width: Float, size: Float, kind: CardFontStyle, spacing: Float): Float =
        VerseFit.height(measurer, text, width.dp, size, kind, spacing, density)

    fun hiddenHeight(words: List<String>, width: Float, size: Float, spacing: Float): Float {
        val text = buildAnnotatedString {
            words.forEachIndexed { i, word ->
                if (i > 0) append(" ")
                withStyle(SpanStyle(letterSpacing = verseMaskTightening)) { append(masked(word)) }
            }
        }
        val style = VerseFit.style(CardFontStyle.Body, size, spacing, density)
        val constraints = Constraints(maxWidth = with(density) { width.dp.roundToPx() })
        return with(density) { measurer.measure(text, style, constraints = constraints).size.height.toDp().value }
    }

    fun widestWord(text: String, kind: CardFontStyle): Float {
        val style = VerseFit.style(kind, 100f, 0f, density)
        return text.split(" ").maxOf { word ->
            with(density) { measurer.measure(word, style, softWrap = false, maxLines = 1).size.width.toDp().value }
        } / 100f
    }

    fun fontSize(text: String, width: Float, height: Float, spacing: Float, minSize: Float, maxSize: Float): Float =
        VerseFit.fontSize(measurer, text, width.dp, height.dp, CardFontStyle.Body, spacing, minSize, maxSize, density)
}

private fun CardMeasure.referenceHeight(verse: Verse, width: Float, size: Float, scale: Float): Float =
    height("${verse.book} ${verse.reference}", referenceWidth(verse, width, scale), size * scale, CardFontStyle.Reference, 0f)

private fun referenceWidth(verse: Verse, width: Float, scale: Float): Float =
    if (verse.pinnedVersion == null) width else max(1f, width - 76f * TypeScale.small(max(1f, scale)))

internal class StudyCardLayout(
    private val verse: Verse,
    private val width: Float,
    private val height: Float,
    growth: Float,
    private val hasFooter: Boolean,
    private val measure: CardMeasure,
) {
    private val baseReference = scaledTypeSize(18f, 3.25f, width)
    private val baseTitle = scaledTypeSize(16f, 2.75f, width)
    private val baseSpacing = verseLineSpacing(verse.verseWords.size, width)
    private val textWidth = width - completionMarkReserve.value

    val scale: Float
    val verseSize: Float

    init {
        val normal = (width + 2 * cardPadding) / AppLayout.cardAspect - 2 * cardPadding
        val largest = scaledTypeSize(16f, 3f, width)
        val room = roomForVerse(if (growth > 1f) min(height, normal) else height, 1f)
        var fitted = measure.fontSize(verse.verse, textWidth, room, baseSpacing, 10f, largest)
        while (fitted > 10f && measure.hiddenHeight(verse.verseWords, textWidth, fitted, baseSpacing) > room) fitted -= 0.5f
        if (growth <= 1f) {
            scale = growth
            verseSize = fitted * growth
        } else {
            val widestReference = measure.widestWord(verse.book, CardFontStyle.Reference)
            val widestTitle = measure.widestWord(verse.title, CardFontStyle.Title)
            val widestVerse = measure.widestWord(verse.verse, CardFontStyle.Body)
            scale = TypeScale.largest(growth) { s ->
                widestReference * baseReference * s <= referenceWidth(verse, width, s) &&
                    widestTitle * baseTitle * s <= textWidth &&
                    widestVerse * fitted * s <= textWidth &&
                    fits(fitted * s, s)
            }
            var size = fitted * scale
            while (size + 0.5f <= largest * scale && widestVerse * (size + 0.5f) <= textWidth && fits(size + 0.5f, scale)) size += 0.5f
            verseSize = size
        }
    }

    val referenceSize: Float get() = baseReference * scale
    val titleSize: Float get() = baseTitle * scale
    val titleSpacing: Float get() = 4f * scale
    val verseSpacing: Float get() = baseSpacing * scale

    fun line(section: CardSection, revealed: Int): ClosedFloatingPointRange<Float> {
        val isTitle = section == CardSection.title
        val words = if (isTitle) verse.titleWords else verse.verseWords
        val typed = words.take(revealed) + words.drop(revealed).take(1).map(::masked)
        val size = if (isTitle) titleSize else verseSize
        val kind = if (isTitle) CardFontStyle.Title else CardFontStyle.Body
        val spacing = if (isTitle) titleSpacing else verseSpacing
        val top = cardPadding + measure.referenceHeight(verse, width, baseReference, scale) + 12f +
            if (isTitle) 0f else titleHeight(scale)
        val bottom = top + measure.height(typed.joinToString(" ").ifEmpty { "A" }, width, size, kind, spacing)
        return max(top, bottom - measure.height("A", width, size, kind, spacing))..bottom
    }

    private fun titleHeight(scale: Float): Float {
        if (verse.titleWords.isEmpty()) return 0f
        val texts = if (scale > 1f) listOf(verse.title, verse.titleWords.joinToString(" ", transform = ::masked)) else listOf(verse.title)
        return texts.maxOf {
            measure.height(it, if (scale > 1f) textWidth else width, baseTitle * scale, CardFontStyle.Title, 4f * scale)
        } + 8f
    }

    private fun roomForVerse(height: Float, scale: Float): Float {
        val footer = if (hasFooter) 24f + 16f * TypeScale.small(scale) else footerlessReserve
        return max(48f, height - measure.referenceHeight(verse, width, baseReference, scale) - 12f - titleHeight(scale) - footer)
    }

    private fun fits(size: Float, scale: Float): Boolean {
        val room = roomForVerse(height, scale)
        return measure.height(verse.verse, textWidth, size, CardFontStyle.Body, baseSpacing * scale) <= room &&
            measure.hiddenHeight(verse.verseWords, textWidth, size, baseSpacing * scale) <= room
    }
}

internal class SubmitCardLayout(
    private val verse: Verse,
    private val width: Float,
    private val height: Float,
    growth: Float,
    result: SubmitResult?,
    private val measure: CardMeasure,
) {
    val scale: Float = if (growth <= 1f) growth else {
        val widestReference = measure.widestWord(verse.book, CardFontStyle.Reference)
        TypeScale.largest(growth) { s ->
            val body = if (result != null) {
                val title = if (result.titleDiffs.isEmpty()) 0f else shownHeight(result.titleDiffs, 16f * s, CardFontStyle.Title) + 8f
                title + shownHeight(result.verseDiffs, 15f * s, CardFontStyle.Body)
            } else {
                titleField(s) + 3 * 22f * s
            }
            widestReference * 18f * s <= referenceWidth(verse, width, s) &&
                measure.referenceHeight(verse, width, 18f, s) + 10f + body + 8f + 18f * TypeScale.small(s) <= height
        }
    }

    fun line(field: SubmitField, typed: String): ClosedFloatingPointRange<Float> {
        val top = cardPadding + measure.referenceHeight(verse, width, 18f, scale) + 10f
        val title = titleField(scale)
        if (field == SubmitField.title && title > 0f) return top..(top + title)
        val row = 22f * scale
        val limit = height + cardPadding - 6f - 18f * TypeScale.small(max(1f, scale))
        val end = min(top + title + measure.height(typed.ifEmpty { "A" }, width, 15f * scale, CardFontStyle.Body, 4f * scale), limit)
        return max(top, end - row)..max(top, end)
    }

    private fun titleField(scale: Float): Float =
        if (verse.titleWords.isEmpty()) 0f else measure.height("A", width, 16f * scale, CardFontStyle.Title, 0f) + 13f

    private fun shownHeight(diffs: List<DiffWord>, size: Float, kind: CardFontStyle): Float =
        measure.height(diffs.joinToString(" ") { listOfNotNull(it.text, it.correction).joinToString(" ") }, width, size, kind, 0.1f * size)
}

internal fun CardMeasure.printedScale(verse: Verse, width: Float, height: Float, growth: Float, readable: Float): Float {
    val least = StudyWindow.printScale(height, width / AppLayout.cardAspect, growth)
    if (growth <= least) return least
    val u = width / 100f
    val printed = verse.isPrintedDEP
    val inner = (if (printed) 88f else 85f) * u
    val title = verse.title.ifEmpty { "${verse.book} ${verse.reference}" }
    val titleKind = if (printed) CardFontStyle.PrintTitle else CardFontStyle.Title
    val bodyKind = if (printed) CardFontStyle.PrintBody else CardFontStyle.Body
    val titleSize = (if (printed) 4.2f else 4.6f) * u
    val body = if (printed) 4f * u else PackListLayout.verseTextCeiling(width, PackListLayout.verseTextShare, readable)
    val fitting = TypeScale.largest(growth) { s ->
        s <= least || run {
            val heading = height(title, inner - 14f * u * s, titleSize * s, titleKind, 0f)
            val twoLines = height("A\nA", inner, titleSize * s, titleKind, 0f)
            val line = height("A", inner, (if (printed) 4f else 4.6f) * u * s, bodyKind, 0f)
            val verseHeight = height(verse.verse, inner, body * s, bodyKind, (if (printed) 0.38f else 0.8f) * u * s)
            heading <= twoLines && heading + line * (if (printed) 2 else 1) + verseHeight + 20f * u <= height
        }
    }
    return max(least, fitting)
}
