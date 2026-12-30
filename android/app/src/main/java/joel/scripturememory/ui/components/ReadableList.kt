package joel.scripturememory.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppTheme

@Composable
fun ReadableList(
    title: String,
    modifier: Modifier = Modifier,
    state: LazyListState = rememberLazyListState(),
    isTab: Boolean = false,
    onBack: (() -> Unit)? = null,
    leading: (@Composable RowScope.() -> Unit)? = null,
    titleContent: (@Composable () -> Unit)? = null,
    tabs: (@Composable () -> Unit)? = null,
    actions: (@Composable RowScope.() -> Unit)? = null,
    maxContentWidth: Dp = AppLayout.readableWidth,
    verticalSpacing: Dp = AppLayout.spacing,
    content: LazyListScope.() -> Unit,
) {
    val scrolled by remember { derivedStateOf { state.canScrollBackward } }
    BoxWithConstraints(modifier.fillMaxSize().background(AppTheme.colors.background)) {
        val margin = ((maxWidth - maxContentWidth) / 2).coerceAtLeast(AppLayout.screenMargin)
        LazyColumn(
            state = state,
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(
                start = margin,
                end = margin,
                top = barContentTop() + 8.dp + if (tabs == null) 0.dp else TitleTabsHeight,
                bottom = LocalBottomBarPadding.current + 24.dp,
            ),
            verticalArrangement = Arrangement.spacedBy(verticalSpacing),
        ) {
            if (isTab) item(key = "top") { Spacer(Modifier.height(1.dp)) }
            content()
        }
        TopBar(
            title.takeUnless { isTab },
            showsBackground = scrolled,
            onBack = onBack,
            leading = if (isTab) ({ PageTitle(title) }) else leading,
            titleContent = titleContent,
            tabs = tabs?.let { { Box(Modifier.padding(horizontal = margin)) { it() } } },
            actions = actions,
        )
    }
}
