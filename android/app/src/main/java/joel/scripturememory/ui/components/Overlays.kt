package joel.scripturememory.ui.components

import android.view.WindowManager
import androidx.compose.animation.core.Animatable
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.draggable
import androidx.compose.foundation.gestures.rememberDraggableState
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.ui.window.DialogWindowProvider
import androidx.compose.ui.window.Popup
import androidx.compose.ui.window.PopupPositionProvider
import androidx.compose.ui.window.PopupProperties
import androidx.core.view.WindowCompat
import joel.scripturememory.system.HapticEngine
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import kotlinx.coroutines.launch

@Composable
internal fun FullWindowDialog(onBack: () -> Unit, content: @Composable () -> Unit) {
    Dialog(
        onDismissRequest = onBack,
        properties = DialogProperties(
            usePlatformDefaultWidth = false,
            decorFitsSystemWindows = false,
            dismissOnBackPress = true,
            dismissOnClickOutside = false,
        ),
    ) {
        val view = LocalView.current
        val window = (view.parent as? DialogWindowProvider)?.window
        val isDark = AppTheme.isDark
        LaunchedEffect(window, isDark) {
            window?.clearFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
            window?.setWindowAnimations(0)
            window?.let { WindowCompat.getInsetsController(it, view).isAppearanceLightNavigationBars = !isDark }
        }
        content()
    }
}

class SheetController internal constructor(val dismiss: () -> Unit)

@Composable
fun AppSheet(
    onDismiss: () -> Unit,
    fullHeight: Boolean = false,
    dismissDisabled: Boolean = false,
    onDismissAttempt: (() -> Unit)? = null,
    content: @Composable ColumnScope.(SheetController) -> Unit,
) {
    val colors = AppTheme.colors
    val scope = rememberCoroutineScope()
    val offset = remember { Animatable(1f) }
    var closing by remember { mutableStateOf(false) }
    val edge = rememberScrollEdge()

    fun close() {
        if (closing) return
        closing = true
        HapticEngine.closed()
        scope.launch {
            offset.animateTo(1f, AppMotion.snappy(240))
            onDismiss()
        }
    }

    fun requestClose() {
        if (dismissDisabled) return
        val attempt = onDismissAttempt
        if (attempt == null) {
            close()
        } else {
            scope.launch { offset.animateTo(0f, AppMotion.control()) }
            attempt()
        }
    }

    LaunchedEffect(Unit) { offset.animateTo(0f, AppMotion.snappy(340)) }

    FullWindowDialog(onBack = ::requestClose) {
        BoxWithConstraints(Modifier.fillMaxSize()) {
            val height = with(LocalDensity.current) { maxHeight.toPx() }
            Box(
                Modifier
                    .fillMaxSize()
                    .graphicsLayer { alpha = 1f - offset.value }
                    .background(colors.scrim)
                    .clickable(
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null,
                        onClick = ::requestClose,
                    ),
            )
            Column(
                Modifier
                    .align(Alignment.BottomCenter)
                    .widthIn(max = 640.dp)
                    .fillMaxWidth()
                    .statusBarsPadding()
                    .padding(top = 12.dp)
                    .then(if (fullHeight) Modifier.fillMaxHeight() else Modifier)
                    .graphicsLayer { translationY = height * offset.value }
                    .clip(RoundedCornerShape(topStart = 28.dp, topEnd = 28.dp))
                    .background(colors.background)
                    .imePadding()
                    .nestedScroll(edge),
            ) {
                Box(
                    Modifier
                        .fillMaxWidth()
                        .height(24.dp)
                        .draggable(
                            enabled = !dismissDisabled,
                            orientation = Orientation.Vertical,
                            state = rememberDraggableState { delta ->
                                scope.launch {
                                    offset.snapTo((offset.value + delta / height).coerceIn(0f, 1f))
                                }
                            },
                            onDragStopped = { velocity ->
                                if (offset.value > 0.18f || velocity > 1400f) requestClose()
                                else scope.launch { offset.animateTo(0f, AppMotion.control()) }
                            },
                        ),
                    contentAlignment = Alignment.Center,
                ) {
                    Box(
                        Modifier
                            .size(width = 36.dp, height = 4.dp)
                            .clip(RoundedCornerShape(2.dp))
                            .background(colors.tertiaryLabel),
                    )
                }
                Column(
                    Modifier
                        .then(if (fullHeight) Modifier.weight(1f) else Modifier)
                        .windowInsetsPadding(WindowInsets.navigationBars.only(WindowInsetsSides.Bottom)),
                ) {
                    CompositionLocalProvider(LocalSheetEdge provides edge) { content(SheetController(::close)) }
                }
            }
        }
    }
}

private val LocalSheetEdge = compositionLocalOf<ScrollEdge?> { null }

@Composable
fun SheetHeader(
    title: String,
    modifier: Modifier = Modifier,
    leading: (@Composable () -> Unit)? = null,
    trailing: (@Composable () -> Unit)? = null,
) {
    Box(modifier) {
        CenteredBar(
            minHeight = 48.dp,
            leading = { leading?.invoke() },
            title = { Text(title, style = AppType.headline, maxLines = 1) },
            trailing = { trailing?.invoke() },
        )
        if (LocalSheetEdge.current?.isScrolled == true) Divider(Modifier.align(Alignment.BottomCenter))
    }
}

@Composable
fun SheetAction(title: String, enabled: Boolean = true, onClick: () -> Unit) {
    BottomActionBar { PrimaryButton(title, enabled = enabled, onClick = onClick) }
}

data class AlertAction(
    val title: String,
    val isDestructive: Boolean = false,
    val isCancel: Boolean = false,
    val onClick: () -> Unit = {},
)

@Composable
fun AppAlert(
    title: String,
    message: String? = null,
    actions: List<AlertAction>,
    onDismiss: () -> Unit,
) {
    val colors = AppTheme.colors
    val scope = rememberCoroutineScope()
    val progress = remember { Animatable(0f) }

    fun close(then: () -> Unit) {
        scope.launch {
            progress.animateTo(0f, AppMotion.snappy(140))
            onDismiss()
            then()
        }
    }

    LaunchedEffect(Unit) { progress.animateTo(1f, AppMotion.snappy(220)) }

    FullWindowDialog(onBack = { close {} }) {
        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            Box(
                Modifier
                    .matchParentSize()
                    .graphicsLayer { alpha = progress.value }
                    .background(colors.scrim),
            )
            Column(
                Modifier
                    .safeDrawingPadding()
                    .padding(horizontal = 24.dp, vertical = 24.dp)
                    .widthIn(max = 360.dp)
                    .fillMaxWidth()
                    .graphicsLayer {
                        alpha = progress.value
                        val s = 0.94f + 0.06f * progress.value
                        scaleX = s
                        scaleY = s
                    }
                    .clip(CardShape)
                    .background(colors.panelRaised)
                    .padding(24.dp),
            ) {
                Column(Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState())) {
                    Text(title, Modifier.semantics { heading() }, style = AppType.title2, color = colors.label)
                    if (message != null) {
                        Text(message, Modifier.padding(top = 8.dp), style = AppType.callout, color = colors.secondaryLabel)
                    }
                }
                Column(
                    Modifier.fillMaxWidth().padding(top = 24.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    actions.sortedBy { it.isCancel }.forEach { action ->
                        AlertButton(action, isQuiet = action.isCancel && actions.size > 1) { close(action.onClick) }
                    }
                }
            }
        }
    }
}

@Composable
private fun AlertButton(action: AlertAction, isQuiet: Boolean, onClick: () -> Unit) {
    val colors = AppTheme.colors
    val fill = when {
        isQuiet -> colors.fill
        action.isDestructive -> colors.red
        else -> colors.accent
    }
    Box(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp)
            .pressable(onClick = onClick)
            .clip(BoxShape)
            .background(fill)
            .padding(horizontal = 16.dp, vertical = 8.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(action.title, style = AppType.headline, color = if (isQuiet) colors.label else colors.onAccent)
    }
}

data class MenuAction(
    val title: String,
    val icon: Int? = null,
    val isDestructive: Boolean = false,
    val onClick: () -> Unit,
)

internal class BelowAnchor(private val margin: Int) : PopupPositionProvider {
    override fun calculatePosition(
        anchorBounds: IntRect,
        windowSize: IntSize,
        layoutDirection: LayoutDirection,
        popupContentSize: IntSize,
    ): IntOffset {
        val right = (windowSize.width - popupContentSize.width - margin).coerceAtLeast(margin)
        val x = (anchorBounds.right - popupContentSize.width).coerceIn(margin, right)
        val below = anchorBounds.bottom + margin
        val y = if (below + popupContentSize.height <= windowSize.height - margin) below
        else (anchorBounds.top - popupContentSize.height - margin).coerceAtLeast(margin)
        return IntOffset(x, y)
    }
}

@Composable
fun AppMenu(actions: List<MenuAction>, onDismiss: () -> Unit) {
    val colors = AppTheme.colors
    val progress = remember { Animatable(0f) }
    val margin = with(LocalDensity.current) { 8.dp.roundToPx() }
    LaunchedEffect(Unit) { progress.animateTo(1f, AppMotion.snappy(180)) }
    Popup(
        popupPositionProvider = remember(margin) { BelowAnchor(margin) },
        onDismissRequest = onDismiss,
        properties = PopupProperties(focusable = true),
    ) {
        Column(
            Modifier
                .width(236.dp)
                .graphicsLayer {
                    alpha = progress.value
                    val s = 0.92f + 0.08f * progress.value
                    scaleX = s
                    scaleY = s
                }
                .softShadow(BoxShape, 16.dp)
                .clip(BoxShape)
                .background(colors.panelRaised)
                .padding(vertical = 6.dp),
        ) {
            actions.forEach { action ->
                Row(
                    Modifier
                        .fillMaxWidth()
                        .dimOnPress {
                            onDismiss()
                            action.onClick()
                        }
                        .heightIn(min = 46.dp)
                        .padding(horizontal = 16.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    val tint = if (action.isDestructive) colors.red else colors.label
                    Text(action.title, Modifier.weight(1f), style = AppType.body, color = tint)
                    if (action.icon != null) Icon(action.icon, size = 20.dp, tint = tint)
                }
            }
        }
    }
}
