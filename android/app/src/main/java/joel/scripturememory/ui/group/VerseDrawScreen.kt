package joel.scripturememory.ui.group

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.rememberScrollableState
import androidx.compose.foundation.gestures.scrollable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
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
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.layout
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.ScrollAxisRange
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.horizontalScrollAxisRange
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.scrollBy
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import joel.scripturememory.R
import joel.scripturememory.model.AnalyticsEvent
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
import joel.scripturememory.system.Analytics
import joel.scripturememory.system.HapticEngine
import joel.scripturememory.ui.components.AppSheet
import joel.scripturememory.ui.components.BarIconButton
import joel.scripturememory.ui.components.BottomActionBar
import joel.scripturememory.ui.components.BoxShape
import joel.scripturememory.ui.components.ChoicePill
import joel.scripturememory.ui.components.CloseButton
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
import joel.scripturememory.ui.components.fieldBox
import joel.scripturememory.ui.components.outlined
import joel.scripturememory.ui.components.pressable
import joel.scripturememory.ui.components.readableColumn
import joel.scripturememory.ui.components.rememberScrollEdge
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
import joel.scripturememory.ui.quiz.shortName
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import joel.scripturememory.ui.theme.isAccessibilityTextSize
import kotlin.math.max
import kotlin.math.min
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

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
    var mostPacks by remember { mutableIntStateOf(0) }
    var picks by remember { mutableIntStateOf(0) }
    var narrowed by remember { mutableStateOf(false) }
    var arriving by remember { mutableStateOf<Pair<Pack, Rect>?>(null) }
    var barHeight by remember { mutableIntStateOf(0) }
    val flight = remember { Animatable(0f) }
    val openness = remember { Animatable(0f) }
    val spread = remember { Animatable(1f) }
    val frames = remember { StackFrames() }
    var dockScroll by remember { mutableFloatStateOf(Float.MAX_VALUE) }
    val stackAlpha by animateFloatAsState(if (choosing) 1f else 0f, AppMotion.smooth(340), label = "stack")

    fun span(pack: Pack) = memory.span(pack)

    fun deal() {
        val verses = opened.flatMap { pack -> span(pack).let { pack.verses.subList(it.first, it.last + 1) } }
        deck = VerseDraw.pick(verses.size, verses.map { it.identity }).map { verses[it] }
        flow = CoverFlowState(deck.size, deck.size / 2)
        used = emptySet()
        mostPacks = max(mostPacks, opened.size)
        narrowed = narrowed || opened.any { !span(it).isWhole }
        memory = memory.copy(packs = opened.map { it.name })
        memory.save()
    }

    val lastTime = memory.packs.mapNotNull { name -> packs.firstOrNull { it.name == name && it.verses.isNotEmpty() } }

    fun resume() {
        if (!choosing) return
        HapticEngine.soft()
        opened = lastTime
        dockScroll = Float.MAX_VALUE
        deal()
        choosing = false
    }

    fun open(pack: Pack) {
        if (!choosing || pack in opened) return
        val from = frames.frame(pack)
        HapticEngine.soft()
        dockScroll = Float.MAX_VALUE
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

    fun close() {
        if (mostPacks > 0) Analytics.log(AnalyticsEvent.VerseDrawEnded(mostPacks, picks, narrowed))
        onClose()
    }

    fun pick() {
        picks += 1
        val identities = deck.map { it.identity }
        if (used.containsAll(identities)) used = emptySet()
        used = used + identities[flow.selected]
        val other = deck.indices.filter { it != flow.selected }
        val choice = VerseDraw.pick(1, other.map(identities::get), used).firstOrNull() ?: return
        scope.launch { flow.go(other[choice], AppMotion.glide()) }
    }

    DismissOnBack {
        when {
            choosing && isAdding -> choosing = false
            choosing -> close()
            else -> putAllBack()
        }
    }

    val title = when {
        choosing -> if (isAdding) "Add a pack" else "Choose a pack"
        opened.size > 1 -> "${opened.size} packs"
        else -> opened.firstOrNull()?.shortName.orEmpty()
    }

    val edge = rememberScrollEdge()
    Column(Modifier.fillMaxSize().background(colors.background).nestedScroll(edge)) {
        TopBar(
            title,
            showsBackground = edge.isScrolled,
            leading = { CloseButton(::close) },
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
                    canAdd = packs.any { it.verses.isNotEmpty() && it !in opened },
                    dockScroll = dockScroll,
                    onDockScroll = { dockScroll = it },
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
                    modifier = if (isAdding) Modifier.zIndex(if (choosing) -1f else 0f).graphicsLayer { alpha = 1f - stackAlpha } else Modifier,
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
                    PrimaryButton("Random verse", Modifier.readableColumn(), enabled = deck.isNotEmpty(), onClick = ::pick)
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
    val fan = remember(m, packs) {
        StackSpread(packs.map { m.foldGap + m.cardHeight * it.titleDepth }, m.halfHeight, AppMotion.reduceMotion)
    }
    val scroll = rememberScrollState()
    val progress = { if (scroll.maxValue in 1 until Int.MAX_VALUE) scroll.value.toFloat() / scroll.maxValue else 0f }
    Column(
        modifier.fillMaxSize().verticalScroll(scroll)
            .padding(vertical = AppLayout.screenMargin).navigationBarsPadding(),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(Modifier.graphicsLayer { translationY = fan.headerOffset(progress()).dp.toPx() }.width(m.pouchWidth.dp)) { header() }
        packs.forEachIndexed { i, pack ->
            key(pack.id) {
                val shown = if (i == packs.lastIndex) m.halfHeight else m.foldGap + m.cardHeight * pack.titleDepth
                Box(
                    Modifier
                        .graphicsLayer {
                            alpha = if (pack in opened) 0f else 1f
                            translationY = fan.offset(i, progress()).dp.toPx()
                        }
                        .layout { measurable, constraints ->
                            val placed = measurable.measure(constraints)
                            layout(placed.width, shown.dp.roundToPx()) { placed.place(0, 0) }
                        }
                        .onGloballyPositioned { frames.byPack[pack.id] = it }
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
        Spacer(Modifier.height(fan.tail.dp))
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

    val dockStep = m.pouchWidth + AppLayout.spacing.value

    fun dockX(i: Int): Float = width.value / 2 + (i - 0.5f) * dockStep - m.pouchWidth / 2
}

@Composable
private fun Table(
    layout: TableLayout,
    opened: List<Pack>,
    canAdd: Boolean,
    dockScroll: Float,
    onDockScroll: (Float) -> Unit,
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
    val density = LocalDensity.current
    val addWidth = if (opened.size > 1) 64f else m.pouchWidth
    val gap = AppLayout.spacing.value
    val dockWidth = opened.size * layout.dockStep + if (canAdd) addWidth else -gap
    val dockRange = max(0f, dockWidth - 2 * m.pouchWidth - gap)
    val scrolled = dockScroll.coerceIn(0f, dockRange)
    val scroll by rememberUpdatedState(scrolled)
    val scrollTo by rememberUpdatedState(onDockScroll)
    val range by rememberUpdatedState(dockRange)
    val dock = rememberScrollableState { delta ->
        val from = scroll
        val to = (from - delta / density.density).coerceIn(0f, range)
        scrollTo(to)
        (from - to) * density.density
    }
    val landing = layout.dockX(opened.lastIndex) - dockRange
    Box(
        modifier
            .fillMaxSize()
            .scrollable(dock, Orientation.Horizontal, enabled = enabled && dockRange > 0f)
            .semantics {
                horizontalScrollAxisRange = ScrollAxisRange({ scroll }, { range })
                scrollBy { x, _ ->
                    scrollTo((scroll + x / density.density).coerceIn(0f, range))
                    true
                }
            }
            .then(if (enabled) Modifier else Modifier.clearAndSetSemantics {}),
    ) {
        opened.forEachIndexed { i, pack ->
            key(pack.id) {
                val from = arriving?.takeIf { it.first == pack }?.second
                Box(
                    Modifier
                        .graphicsLayer {
                            val x = (layout.dockX(i) - scrolled).dp.toPx()
                            val y = layout.dockTop.dp.toPx()
                            val t = if (from == null) 0f else flight()
                            translationX = x + ((from?.center?.x ?: 0f) - x - size.width / 2) * t
                            translationY = y + ((from?.center?.y ?: 0f) - y - size.height / 2) * t
                            scaleX = 1f + ((from?.width ?: size.width) / size.width - 1f) * t
                            scaleY = scaleX
                        }
                        .size(m.pouchWidth.dp, m.halfHeight.dp)
                        .semantics(mergeDescendants = true) { contentDescription = pack.name }
                        .pressable(enabled = enabled, label = "Choose which verses to draw from") { onEditSpan(pack) },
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
                if (opened.size > 1) Box(
                    Modifier
                        .graphicsLayer {
                            translationX = (layout.dockX(i) - scrolled + m.pouchWidth - 30).dp.toPx()
                            translationY = (layout.dockTop - 18).dp.toPx()
                            alpha = if (from == null) 1f else spread()
                        }
                        .size(44.dp)
                        .semantics { contentDescription = "Remove ${pack.shortName}" }
                        .pressable(enabled = enabled, pressedScale = 0.92f) { onPutBack(pack) },
                    contentAlignment = Alignment.Center,
                ) {
                    Box(
                        Modifier
                            .size(30.dp)
                            .background(AppTheme.colors.fill, CircleShape)
                            .border(2.dp, AppTheme.colors.background, CircleShape),
                        contentAlignment = Alignment.Center,
                    ) { Icon(R.drawable.ic_x, size = 13.dp, tint = AppTheme.colors.label) }
                }
                SpanButton(
                    pack, span(pack), m, enabled, { onEditSpan(pack) },
                    Modifier.graphicsLayer {
                        translationX = (layout.dockX(i) - scrolled).dp.toPx()
                        translationY = (layout.dockTop + m.halfHeight).dp.toPx()
                        alpha = if (from == null) 1f else spread()
                    },
                )
            }
        }
        if (canAdd) {
            AddPackSlot(
                m, addWidth, opened.size < 2, enabled, onAdd,
                Modifier.graphicsLayer {
                    translationX = (layout.dockX(opened.size) - scrolled).dp.toPx()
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
                    val dockCentre = landing + m.pouchWidth / 2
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
                            PouchVerseCard(verse, isLearnt = false, width = measured)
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
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Row(
            Modifier.heightIn(min = 34.dp).background(AppTheme.colors.fill, CircleShape).padding(horizontal = 14.dp),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(label, Modifier.weight(1f, fill = false), style = AppType.subheadline.copy(fontWeight = FontWeight.SemiBold), color = accent, maxLines = 1)
            Icon(R.drawable.ic_caret_down, size = 12.dp, tint = accent)
        }
    }
}

private val Pack.isMixed: Boolean get() = verses.distinctBy { it.packName }.size > 1

private fun Pack.sections(): List<IntRange> {
    if (isMixed) return listOf(verses.indices)
    val starts = verses.indices.filter { it == 0 || verses[it].part != verses[it - 1].part }
    return starts.mapIndexed { i, start -> start until (starts.getOrNull(i + 1) ?: verses.size) }
}

private enum class SpanEnd { First, Last }

@Composable
private fun VerseSpanSheet(pack: Pack, span: VerseSpan, onChange: (VerseSpan) -> Unit, onDismiss: () -> Unit) {
    val colors = AppTheme.colors
    val scope = rememberCoroutineScope()
    var end by remember { mutableStateOf(SpanEnd.First) }
    val list = rememberLazyListState((span.first - 1).coerceAtLeast(0))

    AppSheet(onDismiss = onDismiss, fullHeight = true) { sheet ->
        Box(Modifier.fillMaxWidth().padding(horizontal = 12.dp).padding(bottom = 16.dp), contentAlignment = Alignment.Center) {
            Column(
                Modifier.padding(horizontal = 52.dp).semantics(mergeDescendants = true) { heading() },
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                PackBadge(pack, width = 60.dp)
                Text(pack.shortName, style = AppType.subheadline.copy(fontWeight = FontWeight.SemiBold), color = colors.label, maxLines = 1)
            }
            BarIconButton(R.drawable.ic_x, "Close", Modifier.align(Alignment.CenterStart).offset(x = (-7).dp), onClick = sheet.dismiss)
        }
        Row(
            Modifier
                .fillMaxWidth()
                .padding(horizontal = AppLayout.screenMargin)
                .padding(bottom = 12.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            SpanEnd.entries.forEach { kind ->
                val index = if (kind == SpanEnd.First) span.first else span.last
                SpanField(
                    label = if (kind == SpanEnd.First) "From" else "Up to",
                    answer = if (kind == SpanEnd.Last && index == span.count - 1) "The last verse" else pack.place(index),
                    isOn = end == kind,
                    modifier = Modifier.weight(1f),
                ) {
                    HapticEngine.light()
                    end = kind
                    scope.launch { list.animateScrollToItem((index - 1).coerceAtLeast(0)) }
                }
            }
        }
        SpanVerses(pack, span, list) {
            if (end == SpanEnd.First) {
                onChange(span.startingAt(it))
                end = SpanEnd.Last
            } else {
                onChange(span.endingAt(it))
            }
        }
        val useAll = @Composable {
            TextButton("Use all verses") {
                onChange(VerseSpan(span.count))
                sheet.dismiss()
            }
        }
        BottomActionBar {
            if (isAccessibilityTextSize()) {
                Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    PrimaryButton("Draw from ${Wording.verses(span.size)}", onClick = sheet.dismiss)
                    useAll()
                }
            } else {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                    useAll()
                    PrimaryButton("Draw from ${Wording.verses(span.size)}", Modifier.weight(1f), onClick = sheet.dismiss)
                }
            }
        }
    }
}

private fun Pack.place(index: Int) = "${number(index)}  ${verses[index].shortReference}"

@Composable
private fun SpanField(label: String, answer: String, isOn: Boolean, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val colors = AppTheme.colors
    Column(
        modifier
            .semantics(mergeDescendants = true) { selected = isOn }
            .dimOnPress(onClick = onClick)
            .fieldBox(isOn)
            .padding(horizontal = 14.dp, vertical = 10.dp),
        verticalArrangement = Arrangement.spacedBy(2.dp),
    ) {
        Text(label, style = AppType.caption.copy(fontWeight = FontWeight.Medium), color = colors.secondaryLabel, maxLines = 1)
        Text(answer, style = AppType.subheadline.copy(fontWeight = FontWeight.SemiBold), color = colors.label, maxLines = 1)
    }
}

@Composable
private fun ColumnScope.SpanVerses(pack: Pack, span: VerseSpan, state: LazyListState, onPick: (Int) -> Unit) {
    val colors = AppTheme.colors
    val scope = rememberCoroutineScope()
    val starts = remember(pack) { pack.sections().map { it.first } }
    val hasParts = starts.size > 1
    val tile = maxOf(52.dp, with(LocalDensity.current) { AppType.subheadline.fontSize.toDp() * 3.4f })
    val band = pack.tint.copy(alpha = 0.14f)
    LazyColumn(
        Modifier.weight(1f).fillMaxWidth(),
        state = state,
        contentPadding = PaddingValues(start = AppLayout.screenMargin, end = AppLayout.screenMargin, bottom = 16.dp),
    ) {
        items(pack.verses.indices.toList(), key = { it }) { index ->
            val verse = pack.verses[index]
            val joinsAbove = index > span.first && index <= span.last
            val joinsBelow = index >= span.first && index < span.last
            Column {
                if (hasParts && index in starts && verse.part.isNotEmpty()) Text(
                    verse.part,
                    Modifier
                        .fillMaxWidth()
                        .drawBehind { if (joinsAbove) drawRect(band, size = Size(tile.toPx(), size.height)) }
                        .padding(start = tile + 16.dp, top = 12.dp, bottom = 4.dp)
                        .semantics { heading() },
                    style = AppType.footnote.copy(fontWeight = FontWeight.Medium),
                    color = colors.secondaryLabel,
                )
                SpanRow(
                    number = pack.number(index),
                    title = "${verse.book} ${verse.reference}",
                    subtitle = verse.title,
                    preview = verse.verse,
                    tile = tile,
                    isEnd = index == span.first || index == span.last,
                    isInside = index in span.first..span.last,
                    spoken = when {
                        index == span.first && index == span.last -> "From and up to"
                        index == span.first -> "From"
                        index == span.last -> "Up to"
                        index in span.first..span.last -> "Included"
                        else -> ""
                    },
                    onClick = { onPick(index) },
                    modifier = Modifier.drawBehind {
                        val half = size.height / 2
                        if (joinsAbove) drawRect(band, size = Size(tile.toPx(), half))
                        if (joinsBelow) drawRect(band, topLeft = Offset(0f, half), size = Size(tile.toPx(), half))
                    },
                )
            }
        }
    }
    if (hasParts) {
        val shown by remember { derivedStateOf { state.firstVisibleItemIndex } }
        Divider()
        Row(
            Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(horizontal = AppLayout.screenMargin, vertical = 12.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            starts.forEachIndexed { i, start ->
                val isOn = shown >= start && shown < (starts.getOrNull(i + 1) ?: pack.verses.size)
                ChoicePill(pack.verses[start].part, isOn) {
                    HapticEngine.light()
                    scope.launch { state.animateScrollToItem(start) }
                }
            }
        }
    }
}

@Composable
private fun SpanRow(
    number: String,
    title: String,
    subtitle: String,
    preview: String,
    tile: Dp,
    isEnd: Boolean,
    isInside: Boolean,
    spoken: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = AppTheme.colors
    val fill by animateColorAsState(if (isEnd) colors.accent else colors.accent.copy(alpha = 0f), AppMotion.repeated(), label = "tile")
    Row(
        modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) {
                selected = isEnd
                if (spoken.isNotEmpty()) stateDescription = spoken
            }
            .dimOnPress {
                HapticEngine.light()
                onClick()
            }
            .padding(vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Box(Modifier.size(tile).background(fill, BoxShape), contentAlignment = Alignment.Center) {
            Text(
                number,
                style = AppType.subheadline.copy(fontWeight = FontWeight.SemiBold, fontFeatureSettings = "tnum"),
                color = if (isEnd) colors.onAccent else if (isInside) colors.label else colors.secondaryLabel,
                maxLines = 1,
            )
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, style = AppType.headline, color = colors.label)
            if (subtitle.isNotEmpty()) Text(subtitle, style = AppType.subheadline, color = colors.secondaryLabel)
            Text(preview, style = AppType.subheadline, color = colors.secondaryLabel, maxLines = 1)
        }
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
            .outlined()
            .padding(horizontal = AppLayout.panelPadding, vertical = AppLayout.panelRowPadding),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text("Same as last time", style = AppType.body.copy(fontWeight = FontWeight.SemiBold), color = colors.label)
            if (packs.size > 2) {
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) { packs.take(4).forEach { PackBadge(it) } }
                Text(
                    packs.joinToString(", ") { it.shortName },
                    style = AppType.subheadline,
                    color = colors.secondaryLabel,
                    maxLines = 2,
                )
            } else packs.forEach { pack ->
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    PackBadge(pack)
                    Text(
                        if (span(pack).isWhole) "All of ${pack.shortName}" else "${pack.shortName}, ${span(pack).label(pack::number)}",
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
private fun AddPackSlot(m: PouchMetrics, width: Float, showsLabel: Boolean, enabled: Boolean, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val colors = AppTheme.colors
    val shape = RoundedCornerShape(m.corner.dp)
    Column(
        modifier
            .size(width.dp, m.halfHeight.dp)
            .semantics(mergeDescendants = true) { contentDescription = "Add pack" }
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
        if (showsLabel) Text("Add pack", style = AppType.subheadline.copy(fontWeight = FontWeight.SemiBold), color = colors.accent)
    }
}
