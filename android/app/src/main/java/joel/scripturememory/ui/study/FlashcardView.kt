package joel.scripturememory.ui.study

import androidx.compose.animation.core.Animatable
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import joel.scripturememory.R
import joel.scripturememory.model.CardSection
import joel.scripturememory.model.Verse
import joel.scripturememory.model.VerseTranslation
import joel.scripturememory.model.WordHints
import joel.scripturememory.ui.components.Icon
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.VerseFit
import joel.scripturememory.ui.pouch.PaperAppearance
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import joel.scripturememory.ui.theme.CardFont
import joel.scripturememory.ui.theme.CardFontStyle
import joel.scripturememory.ui.theme.InterText
import kotlin.math.max
import kotlin.math.roundToInt

fun scaledTypeSize(base: Float, extra: Float, cardWidth: Float, narrow: Float = 322f, wide: Float = 398f): Float {
    val u = ((cardWidth - narrow) / (wide - narrow)).coerceIn(0f, 1f)
    return base + extra * u
}

private val completionMarkReserve = 14.dp
private val completionMarkSize = 10.dp
private const val footerlessReserve = 4f
private val verseMaskTightening = (-0.064).em

internal fun verseLineSpacing(wordCount: Int, cardWidth: Float): Float {
    val base = when {
        wordCount > 55 -> 2f
        wordCount > 45 -> 3f
        wordCount > 35 -> 4f
        else -> 6f
    }
    val bonus = if (cardWidth >= 382f) 1f else if (cardWidth >= 352f) 0.5f else 0f
    return base + bonus
}

internal fun masked(word: String): String =
    word.map { if (it.isLetter()) '_' else it }.joinToString("")

internal val pinnedVersionStyle = AppType.caption2.copy(fontFamily = InterText, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
private val cardLabelStyle = AppType.caption.copy(fontFamily = InterText, fontSize = 12.5.sp, fontWeight = FontWeight.Medium)
private val currentBadgeStyle = AppType.caption2.copy(fontFamily = InterText, fontSize = 9.sp, lineHeight = 11.sp, fontWeight = FontWeight.Bold)

@Composable
fun FlashcardView(
    verse: Verse,
    cardLabel: String,
    titleRevealedCount: Int,
    verseRevealedCount: Int,
    activeSection: CardSection,
    modifier: Modifier = Modifier,
    faded: Int = 0,
    onSectionTap: ((CardSection) -> Unit)? = null,
    showCardLabel: Boolean = true,
    isCurrentLearning: Boolean = false,
) {
    PaperAppearance {
        Box(modifier.fillMaxSize().flashcardStyle()) {
            BoxWithConstraints(Modifier.fillMaxSize()) {
                val cardWidth = maxWidth
                val cardHeight = maxHeight
                val hasFooter = showCardLabel || isCurrentLearning
                Column(Modifier.fillMaxSize()) {
                    ReviewContent(
                        verse = verse,
                        cardWidth = cardWidth,
                        cardHeight = cardHeight,
                        hasFooter = hasFooter,
                        titleRevealedCount = titleRevealedCount,
                        verseRevealedCount = verseRevealedCount,
                        activeSection = activeSection,
                        faded = faded,
                        onSectionTap = onSectionTap,
                    )
                    if (hasFooter) Spacer(Modifier.height(16.dp))
                    CardFooterRow(
                        cardLabel = cardLabel,
                        showCardLabel = showCardLabel,
                        isCurrentLearning = isCurrentLearning,
                    )
                }
            }
        }
    }
}

@Composable
internal fun CardFooterRow(
    cardLabel: String,
    showCardLabel: Boolean,
    isCurrentLearning: Boolean,
    modifier: Modifier = Modifier,
) {
    val colors = AppTheme.colors
    Row(
        modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Box(Modifier.weight(1f)) {
            if (showCardLabel) {
                Text(cardLabel, style = cardLabelStyle, color = colors.secondaryLabel, maxLines = 1)
            }
        }
        if (isCurrentLearning) CurrentBadge()
    }
}

@Composable
private fun CurrentBadge() {
    val colors = AppTheme.colors
    Row(
        Modifier
            .semantics(mergeDescendants = true) { contentDescription = "Current verse" }
            .clip(CapsuleShape)
            .background(colors.accent)
            .padding(horizontal = 7.dp, vertical = 3.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(3.dp),
    ) {
        Icon(R.drawable.ic_bookmark_fill, size = 9.dp, tint = colors.onAccent)
        Text("Current", style = currentBadgeStyle, color = colors.onAccent, maxLines = 1)
    }
}

@Composable
internal fun CardReference(verse: Verse, size: Float) {
    val colors = AppTheme.colors
    Row(
        Modifier.fillMaxWidth().semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Text(
            "${verse.book} ${verse.reference}",
            Modifier.weight(1f),
            style = VerseFit.style(CardFontStyle.Reference, size, 0f, LocalDensity.current),
            color = colors.label,
        )
        verse.pinnedVersion?.let { code ->
            Text(
                VerseTranslation.badgeLabel(code),
                Modifier
                    .semantics { contentDescription = if (code == "KJV") "King James Version" else VerseTranslation.displayName(code) }
                    .clip(CapsuleShape)
                    .background(colors.fill)
                    .padding(horizontal = 7.dp, vertical = 3.dp),
                style = pinnedVersionStyle,
                color = colors.secondaryLabel,
            )
        }
    }
}

@Composable
private fun ColumnScope.ReviewContent(
    verse: Verse,
    cardWidth: Dp,
    cardHeight: Dp,
    hasFooter: Boolean,
    titleRevealedCount: Int,
    verseRevealedCount: Int,
    activeSection: CardSection,
    faded: Int,
    onSectionTap: ((CardSection) -> Unit)?,
) {
    val density = LocalDensity.current
    val measurer = rememberTextMeasurer(cacheSize = 0)
    val w = cardWidth.value
    val refSize = scaledTypeSize(18f, 3.25f, w)
    val titleSize = scaledTypeSize(16f, 2.75f, w)
    val verseGap = verseLineSpacing(verse.verseWords.size, w)
    val reference = "${verse.book} ${verse.reference}"
    val growth = density.fontScale.coerceIn(1f, 1.3f)

    val verseSize = remember(verse, cardWidth, cardHeight, hasFooter, growth, density) {
        val refWidth = if (verse.pinnedVersion == null) cardWidth else maxOf(1.dp, cardWidth - 76.dp)
        val refH = VerseFit.height(measurer, reference, refWidth, refSize, CardFontStyle.Reference, 0f, density)
        val titleH = if (verse.titleWords.isEmpty()) 0f else
            VerseFit.height(measurer, verse.title, cardWidth, titleSize, CardFontStyle.Title, 4f, density) + 8f
        val reserved = refH + 12f + titleH + (if (hasFooter) 40f else footerlessReserve)
        val avail = max(48f, cardHeight.value - reserved).dp
        val fitWidth = cardWidth - completionMarkReserve
        val largest = scaledTypeSize(16f, 3f, w) * growth
        val widthPx = with(density) { fitWidth.roundToPx() }
        val hidden = buildAnnotatedString {
            verse.verseWords.forEachIndexed { i, word ->
                if (i > 0) append(" ")
                withStyle(SpanStyle(letterSpacing = verseMaskTightening)) { append(masked(word)) }
            }
        }
        var size = VerseFit.fontSize(
            measurer, verse.verse, fitWidth, avail, CardFontStyle.Body, verseGap, 10f, largest, density,
        )
        val room = with(density) { avail.roundToPx() }
        while (size > 10f) {
            val style = VerseFit.style(CardFontStyle.Body, size, verseGap, density)
            val height = measurer.measure(hidden, style, constraints = Constraints(maxWidth = widthPx)).size.height
            if (height <= room) break
            size -= 0.5f
        }
        size
    }

    Column(Modifier.weight(1f).fillMaxWidth()) {
        CardReference(verse, refSize)
        Spacer(Modifier.height(12.dp))
        if (verse.titleWords.isNotEmpty()) {
            SectionView(
                section = CardSection.title,
                verseId = verse.id,
                words = verse.titleWords,
                revealed = titleRevealedCount,
                style = VerseFit.style(CardFontStyle.Title, titleSize, 4f, density),
                activeSection = activeSection,
                faded = faded,
                onSectionTap = onSectionTap,
            )
            Spacer(Modifier.height(8.dp))
        }
        SectionView(
            section = CardSection.verse,
            verseId = verse.id,
            words = verse.verseWords,
            revealed = verseRevealedCount,
            style = VerseFit.style(CardFontStyle.Body, verseSize, verseGap, density),
            activeSection = activeSection,
            faded = faded,
            onSectionTap = onSectionTap,
            modifier = Modifier.weight(1f),
        )
    }
}

@Composable
private fun SectionView(
    section: CardSection,
    verseId: Int,
    words: List<String>,
    revealed: Int,
    style: TextStyle,
    activeSection: CardSection,
    faded: Int,
    onSectionTap: ((CardSection) -> Unit)?,
    modifier: Modifier = Modifier,
) {
    val colors = AppTheme.colors
    val isActive = activeSection == section
    val isComplete = revealed >= words.size && words.isNotEmpty()
    val progress = remember(verseId) { Animatable(revealed.toFloat()) }
    LaunchedEffect(verseId, revealed) { progress.animateTo(revealed.toFloat(), AppMotion.control()) }
    val tapSource = remember { MutableInteractionSource() }
    val accent = colors.accent
    val maskSpacing = if (section == CardSection.verse) verseMaskTightening else TextUnit.Unspecified

    Box(
        modifier
            .fillMaxWidth()
            .then(
                if (onSectionTap != null && !isComplete) {
                    Modifier.clickable(interactionSource = tapSource, indication = null) { onSectionTap(section) }
                } else {
                    Modifier
                },
            ),
    ) {
        Box(
            Modifier.clearAndSetSemantics {
                contentDescription = WordHints.spoken(if (section == CardSection.title) "Title" else "Verse", words, revealed)
                selected = isActive
            }.drawBehind {
                if (isActive && !isComplete) {
                    drawRoundRect(
                        color = accent,
                        topLeft = Offset(-6.dp.toPx(), 0f),
                        size = Size(2.dp.toPx(), size.height),
                        cornerRadius = CornerRadius(0.5.dp.toPx()),
                    )
                }
            },
        ) {
            when {
                isComplete -> CompletedText(words.joinToString(" "), style)
                faded == WordHints.mostFaded && revealed == 0 -> Text(
                    if (section == CardSection.title) "Title" else "Verse",
                    style = placeholderStyle(style),
                    color = colors.tertiaryLabel,
                )
                faded == WordHints.mostFaded -> Text(
                    words.take(revealed).joinToString(" "),
                    style = style,
                    color = if (isActive) colors.label else colors.secondaryLabel,
                )
                isActive -> Text(
                    activeText(words, revealed, faded, progress.value, colors.label, colors.accent, colors.tertiaryLabel, maskSpacing),
                    style = style,
                    color = colors.label,
                )
                else -> Text(
                    inactiveText(words, revealed, faded, colors.secondaryLabel, colors.tertiaryLabel.copy(alpha = 0.6f), maskSpacing),
                    style = style,
                    color = colors.secondaryLabel,
                )
            }
        }
    }
}

@Composable
private fun CompletedText(text: String, style: TextStyle) {
    val colors = AppTheme.colors
    var widest by remember(text) { mutableFloatStateOf(0f) }
    Box {
        Text(
            text,
            Modifier.padding(end = completionMarkReserve),
            style = style,
            color = colors.label,
            onTextLayout = { layout ->
                widest = (0 until layout.lineCount).maxOfOrNull(layout::getLineRight) ?: 0f
            },
        )
        Icon(
            R.drawable.ic_check_circle_fill,
            Modifier.offset { IntOffset((widest + 4.dp.toPx()).roundToInt(), 2.dp.roundToPx()) },
            size = completionMarkSize,
            tint = colors.green,
        )
    }
}

@Composable
private fun placeholderStyle(base: TextStyle): TextStyle {
    val density = LocalDensity.current
    return CardFont.style(CardFontStyle.Body, with(density) { 18.dp.toSp() }).merge(TextStyle(lineHeight = base.lineHeight))
}

private fun activeText(
    words: List<String>,
    revealed: Int,
    faded: Int,
    progress: Float,
    label: Color,
    accent: Color,
    tertiary: Color,
    maskSpacing: TextUnit,
): AnnotatedString = buildAnnotatedString {
    words.forEachIndexed { i, word ->
        val separator = if (i < words.size - 1) " " else ""
        val color = when {
            i < revealed -> lerp(accent, label, (progress - i).coerceIn(0f, 1f))
            !WordHints.showsBlank(i, faded) -> Color.Transparent
            i == revealed -> lerp(tertiary, accent, (progress - (i - 1)).coerceIn(0f, 1f))
            else -> tertiary
        }
        val spacing = if (i < revealed) TextUnit.Unspecified else maskSpacing
        withStyle(SpanStyle(color = color, letterSpacing = spacing)) {
            append(if (i < revealed) word else masked(word))
        }
        append(separator)
    }
}

private fun inactiveText(
    words: List<String>,
    revealed: Int,
    faded: Int,
    secondary: Color,
    quaternary: Color,
    maskSpacing: TextUnit,
): AnnotatedString = buildAnnotatedString {
    words.forEachIndexed { i, word ->
        val separator = if (i < words.size - 1) " " else ""
        val color = when {
            i < revealed -> secondary
            WordHints.showsBlank(i, faded) -> quaternary
            else -> Color.Transparent
        }
        val spacing = if (i < revealed) TextUnit.Unspecified else maskSpacing
        withStyle(SpanStyle(color = color, letterSpacing = spacing)) {
            append(if (i < revealed) word else masked(word))
        }
        append(separator)
    }
}
