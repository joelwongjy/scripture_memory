package joel.scripturememory.ui.group

import androidx.compose.animation.Crossfade
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.requiredHeight
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.layout
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.lerp
import androidx.compose.ui.zIndex
import joel.scripturememory.R
import joel.scripturememory.model.AnalyticsScreen
import joel.scripturememory.model.DrawMemory
import joel.scripturememory.model.FavoritesStore
import joel.scripturememory.model.Pack
import joel.scripturememory.model.Verse
import joel.scripturememory.model.VerseDraw
import joel.scripturememory.model.VerseNumbering
import joel.scripturememory.model.VerseSpan
import joel.scripturememory.model.Wording
import joel.scripturememory.model.identity
import joel.scripturememory.model.shortReference
import joel.scripturememory.system.HapticEngine
import joel.scripturememory.ui.components.AppSheet
import joel.scripturememory.ui.components.BarIconButton
import joel.scripturememory.ui.components.BarIconInset
import joel.scripturememory.ui.components.BottomActionBar
import joel.scripturememory.ui.components.BoxShape
import joel.scripturememory.ui.components.ChromeIconButton
import joel.scripturememory.ui.components.DismissOnBack
import joel.scripturememory.ui.components.Divider
import joel.scripturememory.ui.components.Icon
import joel.scripturememory.ui.components.PrimaryButton
import joel.scripturememory.ui.components.RowChevron
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.TextButton
import joel.scripturememory.ui.components.TopBar
import joel.scripturememory.ui.components.TrackScreen
import joel.scripturememory.ui.components.dimOnPress
import joel.scripturememory.ui.components.floatingCard
import joel.scripturememory.ui.components.pressable
import joel.scripturememory.ui.components.readableColumn
import joel.scripturememory.ui.packs.PackBadge
import joel.scripturememory.ui.packs.PackCover
import joel.scripturememory.ui.packs.tint
import joel.scripturememory.ui.pouch.PaperAppearance
import joel.scripturememory.ui.pouch.PlasticGeometry
import joel.scripturememory.ui.pouch.PlasticStyle
import joel.scripturememory.ui.pouch.PouchCard
import joel.scripturememory.ui.pouch.PouchExterior
import joel.scripturememory.ui.pouch.PouchMetrics
import joel.scripturememory.ui.pouch.PouchScene
import joel.scripturememory.ui.pouch.PouchSlots
import joel.scripturememory.ui.pouch.PouchVerseCard
import joel.scripturememory.ui.pouch.listCardShadow
import joel.scripturememory.ui.quiz.shortName
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import kotlin.math.max
import kotlin.math.min
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private const val maxPacks = 2
private const val rangeHeight = 48f
private val noSlots = PouchSlots(PouchCard.None, PouchCard.None, 0, 0)

private val Pack.titleDepth: Float
    get() = when {
        name == "TMS 60" -> 0.62f
        name.startsWith("TMS 180") || name == FavoritesStore.packName -> 0.46f
        else -> 0.27f
    }

private fun metrics(width: Float) =
    PouchMetrics.fitting(width + 2 * AppLayout.screenMargin.value, Float.MAX_VALUE)

private class StackFrames {
    var container: LayoutCoordinates? = null
    val byPack = HashMap<String, LayoutCoordinates>()

    fun frame(pack: Pack): Rect? {
        val outer = container?.takeIf { it.isAttached } ?: return null
        val inner = byPack[pack.id]?.takeIf { it.isAttached } ?: return null
        return outer.localBoundingBoxOf(inner, clipBounds = false)
    }
}

@Composable
internal fun VerseDrawScreen(packs: List<Pack>, onClose: () -> Unit) {
    TrackScreen(AnalyticsScreen.verseDraw)
    val scope = rememberCoroutineScope()
    val colors = AppTheme.colors
    val density = LocalDensity.current
    val style = remember(colors.isDark) { PlasticStyle(colors.isDark) }

    var opened by remember { mutableStateOf(emptyList<Pack>()) }
    var choosing by remember { mutableStateOf(true) }
    var isAdding by remember { mutableStateOf(false) }
    var kept by remember { mutableStateOf(emptyList<Pack>()) }
    var memory by remember { mutableStateOf(DrawMemory.load()) }
    var editing by remember { mutableStateOf<Pack?>(null) }
    var deck by remember { mutableStateOf(emptyList<Verse>()) }
    var flow by remember { mutableStateOf(CoverFlowState(0, 0)) }
    var used by remember { mutableStateOf(emptySet<String>()) }
    var arriving by remember { mutableStateOf<Pair<Pack, Rect>?>(null) }
    var barHeight by remember { mutableIntStateOf(0) }
    val flight = remember { Animatable(0f) }
    val openness = remember { Animatable(0f) }
    val spread = remember { Animatable(1f) }
    val frames = remember { StackFrames() }
    val stackAlpha by animateFloatAsState(if (choosing) 1f else 0f, AppMotion.smooth(340), label = "stack")

    fun span(pack: Pack) = memory.span(pack)

    fun deal() {
        val verses = opened.flatMap { pack -> span(pack).let { pack.verses.subList(it.first, it.last + 1) } }
        deck = VerseDraw.pick(verses.size, verses.map { it.identity }).map { verses[it] }
        flow = CoverFlowState(deck.size, deck.size / 2)
        used = emptySet()
        memory = memory.copy(packs = opened.map { it.name })
        memory.save()
    }

    val lastTime = memory.packs.mapNotNull { name -> packs.firstOrNull { it.name == name && it.verses.isNotEmpty() } }

    fun resume() {
        if (!choosing) return
        HapticEngine.soft()
        opened = lastTime
        deal()
        choosing = false
    }

    fun open(pack: Pack) {
        if (!choosing || pack in opened) return
        val from = frames.frame(pack)
        HapticEngine.soft()
        if (AppMotion.reduceMotion || from == null) {
            opened = opened + pack
            deal()
            choosing = false
            return
        }
        scope.launch {
            flight.snapTo(1f)
            spread.snapTo(0f)
            openness.snapTo(0f)
            arriving = pack to from
            opened = opened + pack
            deal()
            choosing = false
            launch { flight.animateTo(0f, AppMotion.smooth(340)) }
            launch { spread.animateTo(1f, AppMotion.smooth(400, 320)) }
            openness.animateTo(1f, AppMotion.smooth(300, 120))
            delay(200)
            openness.animateTo(0f, AppMotion.smooth(300))
        }
    }

    fun putAllBack() {
        choosing = true
        isAdding = false
        kept = emptyList()
        opened = emptyList()
        arriving = null
        deck = emptyList()
    }

    fun putBack(pack: Pack) {
        if (opened.size < 2) return putAllBack()
        arriving = null
        opened = opened - pack
        deal()
    }

    fun pick() {
        val identities = deck.map { it.identity }
        if (used.containsAll(identities)) used = emptySet()
        used = used + identities[flow.selected]
        val other = deck.indices.filter { it != flow.selected }
        val choice = VerseDraw.pick(1, other.map(identities::get), used).firstOrNull() ?: return
        scope.launch { flow.go(other[choice], AppMotion.smooth(800)) }
    }

    DismissOnBack {
        when {
            choosing && isAdding -> choosing = false
            choosing -> onClose()
            else -> putAllBack()
        }
    }

    val title = when {
        choosing -> if (isAdding) "Add a Pack" else "Choose a Pack"
        opened.size > 1 -> "${opened.size} Packs"
        else -> opened.firstOrNull()?.shortName.orEmpty()
    }

    Column(Modifier.fillMaxSize().background(colors.background)) {
        TopBar(
            title,
            leading = { BarIconButton(R.drawable.ic_x, "Close", Modifier.offset(x = -BarIconInset), onClick = onClose) },
            actions = {
                if (!choosing) {
                    TextButton("Packs", onClick = ::putAllBack)
                } else if (isAdding) {
                    TextButton("Back") { choosing = false }
                }
            },
        )
        BoxWithConstraints(
            Modifier.weight(1f).fillMaxWidth().clipToBounds().onGloballyPositioned { frames.container = it },
        ) {
            if (stackAlpha > 0f) {
                PackStack(
                    packs = packs.filter { it.verses.isNotEmpty() && it !in kept },
                    opened = opened,
                    width = min((maxWidth - AppLayout.screenMargin * 2).value, AppLayout.studyColumnWidth.value),
                    style = style,
                    frames = frames,
                    onOpen = ::open,
                    header = {
                        if (kept.isEmpty() && lastTime.isNotEmpty()) ResumeRow(lastTime, ::span, ::resume)
                    },
                    modifier = Modifier.graphicsLayer { alpha = stackAlpha },
                )
            }
            val tableHeight = maxHeight - with(density) { barHeight.toDp() }
            if (opened.isNotEmpty()) {
                Table(
                    layout = TableLayout(maxWidth, tableHeight),
                    opened = opened,
                    canAdd = opened.size < maxPacks && packs.size > opened.size,
                    deck = deck,
                    flow = flow,
                    style = style,
                    arriving = arriving,
                    flight = { flight.value },
                    openness = { openness.value },
                    spread = { spread.value },
                    enabled = !choosing,
                    onTapCard = { i -> scope.launch { flow.go(i, AppMotion.movement()) } },
                    onPutBack = ::putBack,
                    span = ::span,
                    onEditSpan = { editing = it },
                    onAdd = {
                        kept = opened
                        isAdding = true
                        choosing = true
                    },
                    modifier = if (isAdding) Modifier.graphicsLayer { alpha = 1f - stackAlpha } else Modifier,
                )
            }
            Box(
                Modifier
                    .align(Alignment.BottomCenter)
                    .onSizeChanged { barHeight = it.height }
                    .graphicsLayer { translationY = size.height * stackAlpha }
                    .then(if (choosing) Modifier.clearAndSetSemantics {} else Modifier),
            ) {
                BottomActionBar(Modifier.background(colors.background).background(colors.chrome).navigationBarsPadding()) {
                    PrimaryButton("Pick a Verse", Modifier.readableColumn(), enabled = deck.isNotEmpty(), onClick = ::pick)
                }
            }
        }
    }

    editing?.let { pack ->
        VerseSpanSheet(
            pack,
            span(pack),
            onChange = {
                memory = memory.remembering(it, pack)
                deal()
            },
            onDismiss = { editing = null },
        )
    }
}

@Composable
private fun PackStack(
    packs: List<Pack>,
    opened: List<Pack>,
    width: Float,
    style: PlasticStyle,
    frames: StackFrames,
    onOpen: (Pack) -> Unit,
    header: @Composable () -> Unit,
    modifier: Modifier = Modifier,
) {
    val m = remember(width) { metrics(width) }
    val geometry = remember(m) { PlasticGeometry(m) }
    Column(
        modifier.fillMaxSize().verticalScroll(rememberScrollState())
            .padding(vertical = AppLayout.screenMargin).navigationBarsPadding(),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(Modifier.width(m.pouchWidth.dp)) { header() }
        packs.forEachIndexed { i, pack ->
            key(pack.id) {
                val shown = if (i == packs.lastIndex) m.halfHeight else m.foldGap + m.cardHeight * pack.titleDepth
                Box(
                    Modifier
                        .layout { measurable, constraints ->
                            val placed = measurable.measure(constraints)
                            layout(placed.width, shown.dp.roundToPx()) { placed.place(0, 0) }
                        }
                        .onGloballyPositioned { frames.byPack[pack.id] = it }
                        .graphicsLayer { alpha = if (pack in opened) 0f else 1f }
                        .semantics(mergeDescendants = true) {
                            contentDescription = "${pack.name}, ${Wording.verses(pack.verses.size)}"
                        }
                        .pressable { onOpen(pack) },
                ) {
                    PouchExterior(geometry, style, shine = { 0.35f }) {
                        PackCover(pack, cornerRadius = 2.dp, showsShadow = false)
                    }
                }
            }
        }
    }
}

private class TableLayout(val width: Dp, height: Dp) {
    private val column = min(width.value, AppLayout.studyColumnWidth.value)
    val m = metrics((column - 2 * AppLayout.screenMargin.value - AppLayout.spacing.value) / 2)
    val cardWidth = max(1f, min(column * 0.84f, height.value * 0.46f * AppLayout.cardAspect))
    val flowHeight = cardWidth / AppLayout.cardAspect
    private val free = max(0f, height.value - flowHeight - 40f - m.halfHeight - rangeHeight)
    val flowTop = free * 0.4f
    val dockTop = height.value - free * 0.25f - rangeHeight - m.halfHeight

    fun dockX(i: Int): Float = width.value / 2 + (i - 0.5f) * (m.pouchWidth + AppLayout.spacing.value) - m.pouchWidth / 2
}

@Composable
private fun Table(
    layout: TableLayout,
    opened: List<Pack>,
    canAdd: Boolean,
    deck: List<Verse>,
    flow: CoverFlowState,
    style: PlasticStyle,
    arriving: Pair<Pack, Rect>?,
    flight: () -> Float,
    openness: () -> Float,
    spread: () -> Float,
    enabled: Boolean,
    onTapCard: (Int) -> Unit,
    onPutBack: (Pack) -> Unit,
    span: (Pack) -> VerseSpan,
    onEditSpan: (Pack) -> Unit,
    onAdd: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val m = layout.m
    Box(modifier.fillMaxSize().then(if (enabled) Modifier else Modifier.clearAndSetSemantics {})) {
        opened.forEachIndexed { i, pack ->
            key(pack.id) {
                val from = arriving?.takeIf { it.first == pack }?.second
                Box(
                    Modifier
                        .graphicsLayer {
                            val x = layout.dockX(i).dp.toPx()
                            val y = layout.dockTop.dp.toPx()
                            val t = if (from == null) 0f else flight()
                            translationX = x + ((from?.center?.x ?: 0f) - x - size.width / 2) * t
                            translationY = y + ((from?.center?.y ?: 0f) - y - size.height / 2) * t
                            scaleX = 1f + ((from?.width ?: size.width) / size.width - 1f) * t
                            scaleY = scaleX
                        }
                        .size(m.pouchWidth.dp, m.halfHeight.dp)
                        .semantics(mergeDescendants = true) { contentDescription = pack.name }
                        .pressable(enabled = enabled, label = "Put this pack back") { onPutBack(pack) },
                ) {
                    val open = { if (from == null) 0f else openness() }
                    PouchScene(
                        m, style, noSlots,
                        openness = open,
                        lift = { 0f },
                        modifier = Modifier
                            .wrapContentHeight(unbounded = true)
                            .requiredHeight((m.halfHeight * 2).dp)
                            .graphicsLayer { translationY = -open() * (m.halfHeight / 2).dp.toPx() },
                        face = {},
                        cover = { PackCover(pack, cornerRadius = 2.dp, showsShadow = false) },
                    )
                }
                SpanButton(
                    pack, span(pack), m, enabled, { onEditSpan(pack) },
                    Modifier.graphicsLayer {
                        translationX = layout.dockX(i).dp.toPx()
                        translationY = (layout.dockTop + m.halfHeight).dp.toPx()
                        alpha = if (from == null) 1f else spread()
                    },
                )
            }
        }
        if (canAdd) {
            AddPackSlot(
                m, enabled, onAdd,
                Modifier.graphicsLayer {
                    translationX = layout.dockX(opened.size).dp.toPx()
                    translationY = layout.dockTop.dp.toPx()
                    alpha = spread()
                },
            )
        }
        Column(
            Modifier
                .zIndex(1f)
                .padding(top = layout.flowTop.dp)
                .fillMaxWidth()
                .graphicsLayer {
                    val s = spread()
                    val away = 1f - s
                    val dockCentre = layout.dockX(max(0, opened.size - 1)) + m.pouchWidth / 2
                    translationX = away * (dockCentre.dp.toPx() - size.width / 2)
                    translationY = away * (layout.dockTop + m.halfHeight / 2 - layout.flowTop - layout.flowHeight / 2).dp.toPx()
                    scaleX = 1f - away * (1f - m.cardWidth / layout.cardWidth)
                    scaleY = scaleX
                    alpha = if (s > 0f) 1f else 0f
                },
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            key(flow) {
                CoverFlow(flow, layout.cardWidth.dp, spread, Modifier.height(layout.flowHeight.dp)) { i ->
                    val verse = deck.getOrNull(i) ?: return@CoverFlow
                    val measured = with(LocalDensity.current) { layout.cardWidth.dp.roundToPx().toDp() }
                    Box(
                        Modifier
                            .semantics(mergeDescendants = true) {
                                contentDescription = "${verse.spokenHeading}. ${verse.verse}"
                                customActions = listOfNotNull(
                                    CustomAccessibilityAction("Next verse") {
                                        onTapCard(i + 1)
                                        true
                                    }.takeIf { i + 1 < deck.size },
                                    CustomAccessibilityAction("Previous verse") {
                                        onTapCard(i - 1)
                                        true
                                    }.takeIf { i > 0 },
                                )
                            }
                            .then(if (enabled && i != flow.selected) Modifier.pressable { onTapCard(i) } else Modifier),
                    ) {
                        PaperAppearance {
                            PouchVerseCard(verse, isLearnt = false, width = measured, modifier = Modifier.listCardShadow())
                        }
                    }
                }
            }
            val source = deck.getOrNull(flow.selected)?.takeIf { opened.size > 1 }
                ?.let { verse -> opened.firstOrNull { it.name == verse.packName }?.shortName }
            Text(
                source.orEmpty(),
                Modifier.graphicsLayer { alpha = spread() },
                style = AppType.subheadline,
                color = AppTheme.colors.secondaryLabel,
                maxLines = 1,
            )
        }
    }
}

private fun Pack.number(index: Int): String =
    VerseNumbering.code(verses[index])?.substringAfterLast(' ') ?: "${index + 1}"

@Composable
private fun SpanButton(
    pack: Pack,
    span: VerseSpan,
    m: PouchMetrics,
    enabled: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val accent = AppTheme.colors.accent
    val label = span.label(pack::number)
    Row(
        modifier
            .size(m.pouchWidth.dp, rangeHeight.dp)
            .semantics(mergeDescendants = true) { contentDescription = "${pack.name}, $label" }
            .dimOnPress(enabled = enabled, onClick = onClick),
        horizontalArrangement = Arrangement.spacedBy(4.dp, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(label, style = AppType.subheadline.copy(fontWeight = FontWeight.Medium), color = accent, maxLines = 1)
        Icon(R.drawable.ic_caret_up_down, size = 14.dp, tint = accent)
    }
}

private val Pack.isMixed: Boolean get() = verses.distinctBy { it.packName }.size > 1

private fun Pack.sections(): List<IntRange> {
    if (isMixed) return listOf(verses.indices)
    val starts = verses.indices.filter { it == 0 || verses[it].part != verses[it - 1].part }
    return starts.mapIndexed { i, start -> start until (starts.getOrNull(i + 1) ?: verses.size) }
}

private enum class SpanStep { First, Last }

@Composable
private fun VerseSpanSheet(pack: Pack, span: VerseSpan, onChange: (VerseSpan) -> Unit, onDismiss: () -> Unit) {
    val colors = AppTheme.colors
    var step by remember { mutableStateOf(SpanStep.First) }
    val firstList = rememberLazyListState((span.first - 1).coerceAtLeast(0))
    val lastList = rememberLazyListState()
    val opening by animateFloatAsState(if (step == SpanStep.First) 0f else 1f, AppMotion.content(), label = "step")

    AppSheet(onDismiss = onDismiss, fullHeight = true) { sheet ->
        Box(Modifier.fillMaxWidth().padding(horizontal = 12.dp).padding(bottom = 12.dp), contentAlignment = Alignment.Center) {
            Column(
                Modifier.padding(horizontal = 52.dp).semantics(mergeDescendants = true) { heading() },
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                PackBadge(pack, width = 60.dp)
                Text(pack.shortName, style = AppType.subheadline.copy(fontWeight = FontWeight.SemiBold), color = colors.label, maxLines = 1)
            }
            ChromeIconButton(R.drawable.ic_x, "Close", Modifier.align(Alignment.CenterEnd), onClick = sheet.dismiss)
        }
        BoxWithConstraints(Modifier.weight(1f).fillMaxWidth().padding(horizontal = 12.dp)) {
            val shut = maxOf(60.dp, with(LocalDensity.current) { AppType.subheadline.fontSize.toDp() * 3 })
            val open = maxHeight - shut - 12.dp
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                SpanCard(
                    title = "Start from?",
                    label = "From",
                    answer = pack.place(span.first),
                    isOpen = step == SpanStep.First,
                    height = lerp(open, shut, opening),
                    onOpen = { step = SpanStep.First },
                ) {
                    SpanChoices(pack, lower = 0, chosen = span.first, state = firstList) {
                        lastList.requestScrollToItem(0)
                        onChange(span.startingAt(it))
                        step = SpanStep.Last
                    }
                }
                SpanCard(
                    title = "Up to?",
                    label = "Up to",
                    answer = if (span.last == span.count - 1) "The last verse" else pack.place(span.last),
                    isOpen = step == SpanStep.Last,
                    height = lerp(shut, open, opening),
                    onOpen = { step = SpanStep.Last },
                ) {
                    SpanChoices(pack, lower = span.first, chosen = span.last, state = lastList, offersEnd = true) {
                        onChange(span.endingAt(it))
                    }
                }
            }
        }
        Row(
            Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            TextButton("Use All") {
                onChange(VerseSpan(span.count))
                sheet.dismiss()
            }
            val isNext = step == SpanStep.First
            Box(
                Modifier
                    .pressable { if (isNext) step = SpanStep.Last else sheet.dismiss() }
                    .background(if (isNext) colors.label else colors.accent, BoxShape)
                    .heightIn(min = 50.dp)
                    .padding(horizontal = 28.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    if (isNext) "Next" else "Draw from ${Wording.verses(span.size)}",
                    style = AppType.headline,
                    color = if (isNext) colors.background else colors.onAccent,
                )
            }
        }
    }
}

private fun Pack.place(index: Int) = "${number(index)} · ${verses[index].shortReference}"

@Composable
private fun SpanCard(
    title: String,
    label: String,
    answer: String,
    isOpen: Boolean,
    height: Dp,
    onOpen: () -> Unit,
    choices: @Composable () -> Unit,
) {
    val colors = AppTheme.colors
    val shape = RoundedCornerShape(if (isOpen) 32.dp else 20.dp)
    Crossfade(
        isOpen,
        Modifier
            .fillMaxWidth()
            .height(height)
            .shadow(
                if (isOpen) 16.dp else 4.dp,
                shape,
                ambientColor = colors.shadow,
                spotColor = colors.shadow,
            )
            .background(colors.panel, shape),
        animationSpec = AppMotion.repeated(),
        label = title,
    ) { showsChoices ->
        if (showsChoices) {
            Column(Modifier.fillMaxSize()) {
                Text(
                    title,
                    Modifier.padding(start = 24.dp, end = 24.dp, top = 22.dp, bottom = 12.dp).semantics { heading() },
                    style = AppType.title1,
                    color = colors.label,
                )
                choices()
            }
        } else {
            Row(
                Modifier
                    .fillMaxSize()
                    .semantics(mergeDescendants = true) {}
                    .dimOnPress(onClick = onOpen)
                    .padding(horizontal = 24.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                Text(label, style = AppType.subheadline, color = colors.secondaryLabel, maxLines = 1)
                Text(
                    answer,
                    style = AppType.subheadline.copy(fontWeight = FontWeight.SemiBold),
                    color = colors.label,
                    maxLines = 1,
                )
            }
        }
    }
}

@Composable
private fun ColumnScope.SpanChoices(
    pack: Pack,
    lower: Int,
    chosen: Int,
    state: LazyListState,
    offersEnd: Boolean = false,
    onPick: (Int) -> Unit,
) {
    val colors = AppTheme.colors
    val scope = rememberCoroutineScope()
    val end = pack.verses.lastIndex
    val lead = if (offersEnd) 1 else 0
    val starts = remember(pack, lower) {
        pack.sections().filter { it.last >= lower }.map { maxOf(lower, it.first) }
    }
    val hasParts = starts.size > 1
    LazyColumn(
        Modifier.weight(1f).fillMaxWidth(),
        state = state,
        contentPadding = PaddingValues(start = 24.dp, end = 24.dp, bottom = 16.dp),
    ) {
        if (offersEnd) item(key = "end") {
            val verse = pack.verses[end]
            SpanChoice(
                "The last verse",
                "${pack.number(end)} · ${verse.book} ${verse.reference}",
                pack.tint,
                isOn = chosen == end,
                onClick = { onPick(end) },
            ) { Icon(R.drawable.ic_arrow_line_up, Modifier.rotate(180f), size = 20.dp, tint = it) }
        }
        items((lower..end).toList(), key = { it }) { index ->
            val verse = pack.verses[index]
            Column {
                if (hasParts && index in starts && verse.part.isNotEmpty()) Text(
                    verse.part,
                    Modifier.padding(top = 12.dp, bottom = 4.dp).semantics { heading() },
                    style = AppType.footnote.copy(fontWeight = FontWeight.Medium),
                    color = colors.secondaryLabel,
                )
                SpanChoice(
                    "${verse.book} ${verse.reference}",
                    verse.title,
                    pack.tint,
                    isOn = index == chosen,
                    onClick = { onPick(index) },
                ) {
                    Text(
                        pack.number(index),
                        style = AppType.subheadline.copy(fontWeight = FontWeight.SemiBold, fontFeatureSettings = "tnum"),
                        color = it,
                        maxLines = 1,
                    )
                }
            }
        }
    }
    if (hasParts) {
        val shown by remember(lower, lead) { derivedStateOf { lower + (state.firstVisibleItemIndex - lead).coerceAtLeast(0) } }
        Divider()
        Row(
            Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(horizontal = 24.dp, vertical = 12.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            starts.forEachIndexed { i, start ->
                val isOn = shown >= start && shown < (starts.getOrNull(i + 1) ?: pack.verses.size)
                Box(
                    Modifier
                        .semantics(mergeDescendants = true) { selected = isOn }
                        .pressable { scope.launch { state.animateScrollToItem(start - lower + lead) } }
                        .border(
                            if (isOn) 1.5.dp else 1.dp,
                            if (isOn) colors.label else colors.line,
                            RoundedCornerShape(percent = 50),
                        )
                        .heightIn(min = 44.dp)
                        .padding(horizontal = 14.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        pack.verses[start].part,
                        style = AppType.footnote.copy(fontWeight = FontWeight.Medium),
                        color = colors.label,
                        maxLines = 1,
                    )
                }
            }
        }
    }
}

@Composable
private fun SpanChoice(
    title: String,
    subtitle: String,
    tint: Color,
    isOn: Boolean,
    onClick: () -> Unit,
    tile: @Composable (Color) -> Unit,
) {
    val colors = AppTheme.colors
    val fill by animateColorAsState(if (isOn) colors.accent else tint.copy(alpha = 0.14f), AppMotion.repeated(), label = "tile")
    Row(
        Modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) { selected = isOn }
            .pressable {
                HapticEngine.soft()
                onClick()
            }
            .padding(vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Box(
            Modifier
                .size(maxOf(52.dp, with(LocalDensity.current) { AppType.subheadline.fontSize.toDp() * 3.4f }))
                .background(fill, BoxShape),
            contentAlignment = Alignment.Center,
        ) { tile(if (isOn) colors.onAccent else colors.label) }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, style = AppType.headline, color = colors.label)
            if (subtitle.isNotEmpty()) Text(subtitle, style = AppType.subheadline, color = colors.secondaryLabel)
        }
        if (isOn) Icon(R.drawable.ic_check, size = 18.dp, tint = colors.accent)
    }
}

@Composable
private fun ResumeRow(packs: List<Pack>, span: (Pack) -> VerseSpan, onClick: () -> Unit) {
    val colors = AppTheme.colors
    Row(
        Modifier
            .fillMaxWidth()
            .padding(bottom = AppLayout.screenMargin)
            .semantics(mergeDescendants = true) {}
            .pressable(onClick = onClick)
            .floatingCard(RoundedCornerShape(20.dp))
            .padding(horizontal = AppLayout.panelPadding, vertical = AppLayout.panelRowPadding),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text("Same as Last Time", style = AppType.body.copy(fontWeight = FontWeight.SemiBold), color = colors.label)
            packs.forEach { pack ->
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    PackBadge(pack)
                    Text(
                        "${pack.shortName} · ${span(pack).label(pack::number)}",
                        style = AppType.subheadline,
                        color = colors.secondaryLabel,
                    )
                }
            }
        }
        RowChevron()
    }
}

@Composable
private fun AddPackSlot(m: PouchMetrics, enabled: Boolean, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val colors = AppTheme.colors
    val shape = RoundedCornerShape(m.corner.dp)
    Column(
        modifier
            .size(m.pouchWidth.dp, m.halfHeight.dp)
            .semantics(mergeDescendants = true) {}
            .pressable(enabled = enabled, onClick = onClick)
            .drawBehind {
                drawRoundRect(
                    colors.line,
                    cornerRadius = CornerRadius(shape.topStart.toPx(size, this)),
                    style = Stroke(1.5.dp.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(6.dp.toPx(), 5.dp.toPx()))),
                )
            },
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp, Alignment.CenterVertically),
    ) {
        Icon(R.drawable.ic_plus, size = 20.dp, tint = colors.accent)
        Text("Add Pack", style = AppType.subheadline.copy(fontWeight = FontWeight.SemiBold), color = colors.accent)
    }
}
