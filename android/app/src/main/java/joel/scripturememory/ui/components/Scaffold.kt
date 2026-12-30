package joel.scripturememory.ui.components

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import joel.scripturememory.R
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import kotlinx.coroutines.launch

val BarHeight = 52.dp

private val BarTitleGap = 8.dp

private const val maxTitleTabScale = 1.2f

internal val BarIconInset = 11.dp

val LocalBottomBarPadding = compositionLocalOf { 0.dp }

@Composable
fun CloseButton(onClose: () -> Unit) {
    BarIconButton(R.drawable.ic_x, "Close", Modifier.offset(x = -BarIconInset), onClick = onClose)
}

@Composable
fun BackChevronButton(onBack: () -> Unit) {
    BarIconButton(R.drawable.ic_arrow_left, "Back", Modifier.offset(x = -BarIconInset), onClick = onBack)
}

@Composable
fun TopBar(
    title: String?,
    modifier: Modifier = Modifier,
    subtitle: String? = null,
    showsBackground: Boolean = true,
    titleAlpha: Float = 1f,
    titleContent: (@Composable () -> Unit)? = null,
    onBack: (() -> Unit)? = null,
    leading: (@Composable RowScope.() -> Unit)? = null,
    actions: (@Composable RowScope.() -> Unit)? = null,
) {
    val colors = AppTheme.colors
    val backgroundAlpha by animateFloatAsState(if (showsBackground) 1f else 0f, AppMotion.content(), label = "barBackground")
    Box(
        modifier
            .fillMaxWidth()
            .background(colors.chrome.copy(alpha = colors.chrome.alpha * backgroundAlpha))
            .statusBarsPadding(),
    ) {
        CenteredBar(
            leading = {
                if (onBack != null) BackChevronButton(onBack)
                if (leading != null) leading()
            },
            title = {
                if (titleContent != null) {
                    titleContent()
                } else if (title != null) {
                    Column(
                        Modifier.graphicsLayer { alpha = titleAlpha },
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        Text(title, style = AppType.headline, color = colors.label, maxLines = 1)
                        if (subtitle != null) {
                            Text(subtitle, style = AppType.caption, color = colors.secondaryLabel, maxLines = 1)
                        }
                    }
                }
            },
            trailing = { if (actions != null) actions() },
        )
        if (showsBackground && titleAlpha > 0.5f) Divider(Modifier.align(Alignment.BottomCenter))
    }
}

@Composable
internal fun CenteredBar(
    modifier: Modifier = Modifier,
    minHeight: Dp = BarHeight,
    leading: @Composable RowScope.() -> Unit,
    title: @Composable () -> Unit,
    trailing: @Composable RowScope.() -> Unit,
) {
    Layout(
        contents = listOf(
            { BarItems(leading) },
            { Box { title() } },
            { BarItems(trailing) },
        ),
        modifier = modifier.fillMaxWidth().heightIn(min = minHeight).padding(horizontal = AppLayout.screenMargin),
    ) { (leadingItems, titleItems, trailingItems), constraints ->
        val loose = constraints.copy(minWidth = 0, minHeight = 0)
        val start = leadingItems.first().measure(loose)
        val end = trailingItems.first().measure(loose)
        val side = maxOf(start.width, end.width)
        val gap = if (side > 0) BarTitleGap.roundToPx() else 0
        val titleWidth = (constraints.maxWidth - 2 * (side + gap)).coerceAtLeast(0)
        val middle = titleItems.first().measure(loose.copy(maxWidth = titleWidth))
        val height = maxOf(constraints.minHeight, start.height, middle.height, end.height)
        layout(constraints.maxWidth, height) {
            start.placeRelative(0, (height - start.height) / 2)
            middle.placeRelative((constraints.maxWidth - middle.width) / 2, (height - middle.height) / 2)
            end.placeRelative(constraints.maxWidth - end.width, (height - end.height) / 2)
        }
    }
}

@Composable
private fun BarItems(content: @Composable RowScope.() -> Unit) {
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        content = content,
    )
}

@Composable
fun LargeTitle(title: String, modifier: Modifier = Modifier) {
    Text(
        title,
        modifier
            .padding(horizontal = AppLayout.screenMargin)
            .padding(top = 4.dp, bottom = 12.dp)
            .semantics { heading() },
        style = AppType.largeTitle,
        color = AppTheme.colors.label,
    )
}

@Composable
fun barContentTop(): Dp = WindowInsets.statusBars.asPaddingValues().calculateTopPadding() + BarHeight

@Composable
fun largeTitleTop(sharesBar: Boolean): Dp =
    if (sharesBar) barContentTop() - BarHeight + 2.dp else barContentTop()

@Composable
fun LargeTitleList(
    title: String,
    modifier: Modifier = Modifier,
    state: LazyListState = rememberLazyListState(),
    onBack: (() -> Unit)? = null,
    actions: (@Composable RowScope.() -> Unit)? = null,
    contentPadding: PaddingValues = PaddingValues(horizontal = AppLayout.screenMargin),
    verticalSpacing: Dp = AppLayout.spacing,
    content: LazyListScope.() -> Unit,
) {
    val collapsed by remember {
        derivedStateOf { state.firstVisibleItemIndex > 0 || state.firstVisibleItemScrollOffset > 44 }
    }
    val titleAlpha by animateFloatAsState(if (collapsed) 1f else 0f, AppMotion.control(), label = "titleAlpha")
    Box(modifier.fillMaxSize().background(AppTheme.colors.background)) {
        LazyColumn(
            state = state,
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(
                top = largeTitleTop(sharesBar = onBack == null),
                bottom = LocalBottomBarPadding.current + 24.dp,
            ),
            verticalArrangement = Arrangement.spacedBy(verticalSpacing),
        ) {
            item(key = "largeTitle") {
                LargeTitle(title)
            }
            item(key = "contentPaddingGuard") { Box(Modifier.height(0.dp)) }
            content()
        }
        TopBar(
            title,
            showsBackground = collapsed,
            titleAlpha = titleAlpha,
            onBack = onBack,
            actions = actions,
        )
    }
}

@Composable
fun PagedTitleLists(
    title: String,
    tabs: List<String>,
    pager: PagerState,
    states: List<LazyListState>,
    actions: @Composable RowScope.() -> Unit,
    pages: LazyListScope.(Int) -> Unit,
) {
    val scope = rememberCoroutineScope()
    val collapsed by remember(pager, states) {
        derivedStateOf {
            val state = states[pager.currentPage]
            state.firstVisibleItemIndex > 0 || state.firstVisibleItemScrollOffset > 44
        }
    }
    Box(Modifier.fillMaxSize().background(AppTheme.colors.background)) {
        HorizontalPager(pager, Modifier.fillMaxSize(), beyondViewportPageCount = 1) { page ->
            LazyColumn(
                state = states[page],
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(
                    top = barContentTop() + 2.dp,
                    bottom = LocalBottomBarPadding.current + 24.dp,
                ),
            ) { pages(page) }
        }
        TopBar(
            title = null,
            modifier = Modifier.semantics { paneTitle = title },
            showsBackground = collapsed,
            leading = { TitleTabs(tabs, pager.targetPage) { scope.launch { pager.animateScrollToPage(it) } } },
            actions = actions,
        )
    }
}

@Composable
fun RowScope.TitleTabs(titles: List<String>, selected: Int, onSelect: (Int) -> Unit) {
    val colors = AppTheme.colors
    val density = LocalDensity.current
    val capped = Density(density.density, density.fontScale.coerceAtMost(maxTitleTabScale))
    CompositionLocalProvider(LocalDensity provides capped) {
        Row(Modifier.selectableGroup(), horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            titles.forEachIndexed { i, title ->
                val isSelected = i == selected
                val tint by animateColorAsState(
                    if (isSelected) colors.label else colors.fieldLine,
                    AppMotion.repeated(),
                    label = "titleTab",
                )
                Text(
                    title,
                    Modifier
                        .semantics {
                            this.selected = isSelected
                            role = Role.Tab
                        }
                        .dimOnPress { onSelect(i) }
                        .heightIn(min = 48.dp)
                        .wrapContentHeight(),
                    style = AppType.title1,
                    color = tint,
                    maxLines = 1,
                )
            }
        }
    }
}

@Composable
fun LargeTitleColumn(
    title: String,
    modifier: Modifier = Modifier,
    scrollState: ScrollState = rememberScrollState(),
    onBack: (() -> Unit)? = null,
    actions: (@Composable RowScope.() -> Unit)? = null,
    maxContentWidth: Dp = AppLayout.readableWidth,
    verticalSpacing: Dp = AppLayout.spacing,
    content: @Composable ColumnScope.() -> Unit,
) {
    val collapsed by remember { derivedStateOf { scrollState.value > 120 } }
    val titleAlpha by animateFloatAsState(if (collapsed) 1f else 0f, AppMotion.control(), label = "titleAlpha")
    Box(modifier.fillMaxSize().background(AppTheme.colors.background)) {
        Column(
            Modifier
                .fillMaxSize()
                .verticalScroll(scrollState)
                .padding(top = largeTitleTop(sharesBar = onBack == null), bottom = LocalBottomBarPadding.current + 24.dp),
        ) {
            Column(Modifier.readableColumn(maxContentWidth)) {
                LargeTitle(title)
                Column(
                    Modifier.padding(horizontal = AppLayout.screenMargin),
                    verticalArrangement = Arrangement.spacedBy(verticalSpacing),
                    content = content,
                )
            }
        }
        TopBar(title, showsBackground = collapsed, titleAlpha = titleAlpha, onBack = onBack, actions = actions)
    }
}

@Composable
fun InlineScreen(
    title: String?,
    modifier: Modifier = Modifier,
    subtitle: String? = null,
    onBack: (() -> Unit)? = null,
    leading: (@Composable RowScope.() -> Unit)? = null,
    actions: (@Composable RowScope.() -> Unit)? = null,
    bottomBar: (@Composable () -> Unit)? = null,
    content: @Composable BoxScope.() -> Unit,
) {
    Column(modifier.fillMaxSize().background(AppTheme.colors.background)) {
        TopBar(title, subtitle = subtitle, onBack = onBack, leading = leading, actions = actions)
        Box(Modifier.weight(1f).fillMaxWidth(), content = content)
        if (bottomBar != null) Box(Modifier.imePadding()) { bottomBar() }
    }
}
