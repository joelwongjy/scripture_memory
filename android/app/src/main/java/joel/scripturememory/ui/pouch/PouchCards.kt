package joel.scripturememory.ui.pouch

import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.FirstBaseline
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.ParagraphStyle
import androidx.compose.ui.text.PlatformTextStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextIndent
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import joel.scripturememory.R
import joel.scripturememory.model.AppDefaults
import joel.scripturememory.model.CardFooter
import joel.scripturememory.model.Date
import joel.scripturememory.model.PackListLayout
import joel.scripturememory.model.SRSCardState
import joel.scripturememory.model.SRSStore
import joel.scripturememory.model.Verse
import joel.scripturememory.model.VerseNumbering
import joel.scripturememory.model.VerseTranslation
import joel.scripturememory.ui.components.FittedVerseText
import joel.scripturememory.ui.components.Icon
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.packs.ShadowRadiusScale
import joel.scripturememory.ui.study.CardMeasure
import joel.scripturememory.ui.study.TypeScale
import joel.scripturememory.ui.study.printedScale
import joel.scripturememory.ui.study.studyGrowth
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import joel.scripturememory.ui.theme.CardFont
import joel.scripturememory.ui.theme.CardFontStyle
import joel.scripturememory.ui.theme.InterText
import joel.scripturememory.ui.theme.LightColors
import joel.scripturememory.ui.theme.LocalAppColors
import joel.scripturememory.ui.theme.LocalContentColor
import joel.scripturememory.ui.theme.LocalIncreasedContrast
import joel.scripturememory.ui.theme.PouchInk
import joel.scripturememory.ui.theme.sizeInDp
import kotlin.math.ceil
import kotlin.math.max
import kotlinx.coroutines.delay

private const val cardAppearanceKey = "cardAppearance.v1"
private const val matchSystemAppearance = "matchSystem"

private val paperCorner = RoundedCornerShape(2.dp)
private const val shadowWarmup = 0.002f

internal fun Modifier.listCardShadow(amount: () -> Float = { 1f }): Modifier =
    dropShadow(paperCorner) {
        radius = 10.dp.toPx() * ShadowRadiusScale
        color = Color.Black
        alpha = 0.08f * max(amount(), shadowWarmup)
        offset = Offset(0f, 4.dp.toPx())
    }

internal fun Modifier.cardHeightShadow(height: () -> Float): Modifier =
    listCardShadow { 1f - (height() / 0.6f).coerceIn(0f, 1f) }
        .dropShadow(paperCorner) {
            radius = 24.dp.toPx() * ShadowRadiusScale
            color = Color.Black
            alpha = 0.14f * max(height().coerceIn(0f, 1f), shadowWarmup)
            offset = Offset(0f, 14.dp.toPx())
        }

@Composable
internal fun verseActivity(verse: Verse): SRSCardState.Activity? {
    val store = SRSStore.shared
    val key = verse.srsKey
    var now by remember(key, store.states[key]?.lastReviewed, store.lastPractised[key]) { mutableStateOf(Date.now()) }
    val activity = store.activity(verse, now) ?: return null
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    LaunchedEffect(lifecycle, activity.nextChange) {
        lifecycle.repeatOnLifecycle(Lifecycle.State.STARTED) {
            delay(ceil(activity.nextChange.timeIntervalSince(Date.now()) * 1000).toLong())
            now = Date.now()
        }
    }
    return activity
}

@Composable
internal fun ActivityBadge(activity: SRSCardState.Activity, modifier: Modifier = Modifier) {
    PaperAppearance {
        val increasedContrast = LocalIncreasedContrast.current
        val colors = AppTheme.colors
        val ink = colors.label
        val density = LocalDensity.current
        Box(
            modifier.padding(horizontal = 10.dp).offset(y = (-12).dp)
                .height(24.dp)
                .dropShadow(CircleShape) {
                    radius = 4.dp.toPx() * ShadowRadiusScale
                    color = Color.Black
                    alpha = 0.16f
                    offset = Offset(0f, 1.dp.toPx())
                }
                .background(colors.panel, CircleShape)
                .then(if (increasedContrast) Modifier.border(1.dp, ink.copy(alpha = 0.6f), CircleShape) else Modifier)
                .padding(horizontal = 10.dp)
                .clearAndSetSemantics { contentDescription = activity.label },
            contentAlignment = Alignment.Center,
        ) {
            Text(
                activity.timestamp,
                style = AppType.caption.copy(
                    fontWeight = FontWeight.SemiBold,
                    fontSize = with(density) { 12.dp.toSp() },
                    lineHeight = with(density) { 16.dp.toSp() },
                ),
                color = ink,
                maxLines = 1,
            )
        }
    }
}

@Composable
internal fun PaperAppearance(content: @Composable () -> Unit) {
    if (AppDefaults.standard.getString(cardAppearanceKey) == matchSystemAppearance) {
        content()
    } else {
        CompositionLocalProvider(
            LocalAppColors provides LightColors,
            LocalContentColor provides LightColors.label,
            content = content,
        )
    }
}

@Composable
internal fun PaperFace(modifier: Modifier = Modifier, tint: Color = PouchInk.paper(AppTheme.isDark)) {
    val edge = PouchInk.edgeLine(AppTheme.isDark)
    Canvas(modifier) {
        val density = this.density
        drawRoundRect(tint, cornerRadius = CornerRadius(2f * density))
        val line = 0.5f * density
        drawRoundRect(
            edge,
            Offset(line / 2, line / 2),
            Size(size.width - line, size.height - line),
            CornerRadius(1.75f * density),
            style = Stroke(line),
        )
    }
}

@Composable
internal fun PouchVerseCard(
    verse: Verse,
    isLearnt: Boolean,
    width: Dp,
    modifier: Modifier = Modifier,
    height: Dp = width / AppLayout.cardAspect,
    typeScale: Float = 1f,
    accessory: @Composable RowScope.() -> Unit = {},
) {
    val dark = AppTheme.isDark
    val density = LocalDensity.current
    val u = width.value / 100f
    val t = u * typeScale
    fun sp(value: Float): TextUnit = with(density) { (value * t).dp.toSp() }
    val readable = AppType.caption.sizeInDp()
    fun ceiling(share: Float) = PackListLayout.verseTextCeiling(width.value, share, readable) * typeScale
    val footer = CardFooter.label(verse).split(" · ")
    val caption = PouchInk.caption(dark)
    val isPrintedDEP = verse.isPrintedDEP

    Box(modifier.size(width, height)) {
        PaperFace(Modifier.matchParentSize())
        Column(
            Modifier
                .matchParentSize()
                .padding(horizontal = ((if (isPrintedDEP) 6.0f else 7.5f) * u).dp)
                .padding(
                    top = ((if (isPrintedDEP) 5.0f else 3.8f) * u).dp,
                    bottom = ((if (isPrintedDEP) 4.8f else 4.4f) * u).dp,
                ),
        ) {
            val body = PouchInk.body(dark)
            val printInk = if (dark) Color(0xFFE0E0DB) else Color(0xFF363636)
            val reference = "${verse.book} ${verse.reference}"
            if (isPrintedDEP) {
                val printReference = reference.replace(", ", ",")
                val referenceSize = 4.0f * t
                val titleStyle = CardFont.style(CardFontStyle.PrintTitle, sp(4.2f))
                val titleMeasurer = rememberTextMeasurer()
                Row(Modifier.fillMaxWidth()) {
                    val title = VerseNumbering.numberedTitle(verse)
                    val prefix = VerseNumbering.titlePrefix(verse)
                    val displayTitle = remember(title, prefix, titleStyle, density) {
                        if (prefix == null) {
                            buildAnnotatedString { append(title) }
                        } else {
                            val indent = with(density) {
                                titleMeasurer.measure(prefix, titleStyle, maxLines = 1, softWrap = false).size.width.toSp()
                            }
                            buildAnnotatedString {
                                withStyle(ParagraphStyle(textIndent = TextIndent(restLine = indent))) {
                                    append(title)
                                }
                            }
                        }
                    }
                    Text(
                        displayTitle,
                        Modifier.weight(1f).alignBy(FirstBaseline),
                        style = titleStyle,
                        color = printInk,
                        maxLines = 2,
                        autoSize = TextAutoSize.StepBased(sp(3.36f), sp(4.2f), sp(0.1f)),
                    )
                    Spacer(Modifier.size((2 * u).dp, 0.dp))
                    VerseNumbering.printedNumber(verse)?.let { number ->
                        Text(
                            "($number)",
                            Modifier.alignBy(FirstBaseline),
                            style = CardFont.style(CardFontStyle.PrintBody, sp(3.1f)),
                            color = caption,
                        )
                    }
                }
                FittedVerseText(
                    verse.verse,
                    lineSpacing = 0.38f * t,
                    minSize = 2 * t,
                    maxSize = referenceSize,
                    modifier = Modifier.weight(1f).fillMaxWidth().padding(top = (1.8f * u).dp),
                    kind = CardFontStyle.PrintBody,
                    reference = printReference,
                    color = printInk,
                ) { style ->
                    Row(Modifier.fillMaxWidth()) {
                        Text(
                            printReference,
                            Modifier.weight(1f).alignBy(FirstBaseline),
                            style = style,
                            color = printInk,
                        )
                        verse.pinnedVersion?.let { version ->
                            Text(
                                "(${VerseTranslation.badgeLabel(version)})",
                                Modifier.alignBy(FirstBaseline),
                                style = CardFont.style(CardFontStyle.PrintBody, sp(3.2f)),
                                color = caption,
                            )
                        }
                    }
                }
            } else {
                Row(Modifier.fillMaxWidth()) {
                    Text(
                        verse.title.ifEmpty { reference },
                        Modifier.weight(1f).alignBy(FirstBaseline),
                        style = CardFont.style(CardFontStyle.Title, sp(4.6f)),
                        color = PouchInk.title(dark),
                        maxLines = 2,
                        autoSize = TextAutoSize.StepBased(sp(3.68f), sp(4.6f), sp(0.1f)),
                    )
                    Spacer(Modifier.size((2 * u).dp, 0.dp))
                    Text(
                        verse.pinnedVersion?.let(VerseTranslation::badgeLabel) ?: "NIV",
                        Modifier.alignBy(FirstBaseline),
                        style = CardFont.serif(sp(3.4f)),
                        color = caption,
                    )
                }
                if (verse.title.isNotEmpty()) {
                    Text(
                        reference,
                        Modifier.padding(top = (1.4f * u).dp),
                        style = CardFont.style(CardFontStyle.Body, sp(4.6f)),
                        color = body,
                    )
                }
                FittedVerseText(
                    verse.verse,
                    lineSpacing = 0.8f * t,
                    minSize = 2 * t,
                    maxSize = ceiling(PackListLayout.verseTextShare),
                    modifier = Modifier.weight(1f).fillMaxWidth().padding(top = (1.4f * u).dp),
                    color = body,
                )
            }
            Row(
                Modifier.fillMaxWidth()
                    .padding(top = ((if (isPrintedDEP) 1.6f else 0.6f) * u).dp)
                    .heightIn(min = max(16f, (if (isPrintedDEP) 4.8f else 6.0f) * u).dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy((1.6f * u).dp),
            ) {
                val style = TextStyle(
                    fontFamily = InterText,
                    fontSize = sp(2.8f),
                    platformStyle = PlatformTextStyle(includeFontPadding = false),
                )
                CardFooterCaption(footer, isPrintedDEP, style, caption, (1.6f * u).dp, Modifier.weight(1f))
                if (isLearnt) {
                    Icon(R.drawable.ic_check, Modifier.padding(end = (1.6f * u).dp), size = (3.2f * t).dp, tint = PouchInk.green(dark), contentDescription = "Learnt")
                }
                accessory()
            }
        }
    }
}

@Composable
internal fun PackRecallCard(verse: Verse, width: Dp, revealed: Boolean, cardHeight: Dp? = null, height: () -> Float = { 0f }) {
    val density = LocalDensity.current
    val measuredWidth = with(LocalDensity.current) { width.roundToPx().toDp() }
    key(verse.id) {
        PaperAppearance {
            Crossfade(
                targetState = revealed,
                modifier = Modifier.cardHeightShadow(height).background(PouchInk.paper(AppTheme.isDark), paperCorner),
                animationSpec = tween(if (AppMotion.reduceMotion) 0 else 100),
                label = "Reveal verse",
            ) { showAnswer ->
                if (showAnswer) {
                    val face = cardHeight ?: (measuredWidth / AppLayout.cardAspect)
                    val measurer = rememberTextMeasurer()
                    val readable = AppType.caption.sizeInDp()
                    val scale = remember(verse, measuredWidth, face, density) {
                        CardMeasure(measurer, density).printedScale(verse, measuredWidth.value, face.value, density.studyGrowth, readable)
                    }
                    PouchVerseCard(
                        verse, isLearnt = false, width = measuredWidth, height = face,
                        typeScale = scale,
                    )
                } else {
                    PackReferenceCard(verse, measuredWidth, cardHeight ?: (measuredWidth / AppLayout.cardAspect))
                }
            }
        }
    }
}

@Composable
private fun PackReferenceCard(verse: Verse, width: Dp, height: Dp) {
    val kind = if (verse.isPrintedDEP) CardFontStyle.PrintBody else CardFontStyle.Body
    val density = LocalDensity.current
    val measurer = rememberTextMeasurer()
    val scale = remember(verse, width, density) {
        val widest = CardMeasure(measurer, density).widestWord("${verse.book} ${verse.reference}", kind) * width.value * 0.064f
        minOf(density.studyGrowth, width.value * 0.85f / widest).coerceAtLeast(1f)
    }
    val size = with(density) { (width * 0.064f * scale).toSp() }
    Box(Modifier.size(width, height), contentAlignment = Alignment.Center) {
        PaperFace(Modifier.matchParentSize())
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(width * 0.024f),
        ) {
            Text(
                "${verse.book} ${verse.reference}",
                Modifier.padding(horizontal = width * 0.07f),
                style = CardFont.style(kind, size),
                color = PouchInk.body(AppTheme.isDark),
                textAlign = TextAlign.Center,
            )
            Text(
                "Tap to reveal",
                style = AppType.footnote.copy(
                    fontSize = with(density) { (width * 0.036f * TypeScale.small(scale)).toSp() },
                    lineHeight = TextUnit.Unspecified,
                    fontWeight = FontWeight.Medium,
                ),
                color = AppTheme.colors.secondaryLabel,
            )
        }
    }
}

@Composable
internal fun PouchBackPageCard(packName: String, verseCount: Int, learntCount: Int, width: Dp) {
    val dark = AppTheme.isDark
    val density = LocalDensity.current
    val u = width.value / 100f
    fun sp(value: Float): TextUnit = with(density) { (value * u).dp.toSp() }
    val green = PouchInk.green(dark)
    Box(Modifier.size(width, width / AppLayout.cardAspect)) {
        PaperFace(Modifier.matchParentSize(), PouchInk.paperBack(dark))
        Column(
            Modifier
                .matchParentSize()
                .padding(horizontal = (7 * u).dp, vertical = (6.4f * u).dp),
        ) {
            Text("End of $packName", style = CardFont.style(CardFontStyle.Title, sp(5.4f)), color = green)
            Text(
                "You've turned every card in the pack. Turn them back to go over them again.",
                Modifier.padding(top = (2.4f * u).dp),
                style = CardFont.style(CardFontStyle.Body, sp(4.2f)),
                color = PouchInk.body(dark),
            )
            Spacer(Modifier.weight(1f))
            Row(horizontalArrangement = Arrangement.spacedBy((6 * u).dp)) {
                BackPageStat("$learntCount", "learnt", u, green)
                BackPageStat("${verseCount - learntCount}", "to go", u, green)
            }
        }
    }
}

@Composable
private fun BackPageStat(value: String, label: String, u: Float, green: Color) {
    val density = LocalDensity.current
    fun sp(size: Float): TextUnit = with(density) { (size * u).dp.toSp() }
    val base = TextStyle(fontFamily = InterText, platformStyle = PlatformTextStyle(includeFontPadding = false))
    Column {
        Text(value, style = base.copy(fontSize = sp(9f), fontWeight = FontWeight.SemiBold), color = green)
        Text(label, style = base.copy(fontSize = sp(3.2f)), color = PouchInk.caption(AppTheme.isDark))
    }
}

@Composable
internal fun CardFooterCaption(
    footer: List<String>,
    boldFirst: Boolean,
    style: TextStyle,
    color: Color,
    gap: Dp,
    modifier: Modifier = Modifier,
) {
    val measurer = rememberTextMeasurer()
    val first = footer.firstOrNull().orEmpty()
    val second = footer.getOrNull(1)
    val firstStyle = if (boldFirst) style.copy(fontWeight = FontWeight.Bold) else style
    val gapPx = with(LocalDensity.current) { gap.roundToPx() }
    BoxWithConstraints(modifier) {
        fun width(text: String, textStyle: TextStyle) =
            measurer.measure(text, textStyle, maxLines = 1, softWrap = false).size.width
        val room = constraints.maxWidth
        Row(horizontalArrangement = Arrangement.spacedBy(gap)) {
            when {
                second == null -> Text(first, style = firstStyle, color = color, maxLines = 1)
                width(first, firstStyle) + gapPx + width(second, style) <= room -> {
                    Text(first, style = firstStyle, color = color, maxLines = 1)
                    Text(second, style = style, color = color, maxLines = 1)
                }
                width(second, style) <= room -> Text(second, style = style, color = color, maxLines = 1)
                else -> Text(first, style = firstStyle, color = color, maxLines = 1)
            }
        }
    }
}
