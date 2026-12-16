package joel.scripturememory.ui.pouch

import androidx.activity.compose.BackHandler
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.VectorConverter
import androidx.compose.animation.core.animate
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.util.VelocityTracker
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.unit.dp
import joel.scripturememory.R
import joel.scripturememory.model.AppDefaults
import joel.scripturememory.model.PackListLayout
import joel.scripturememory.model.SRSStore
import joel.scripturememory.model.Verse
import joel.scripturememory.ui.components.ChromeIconButton
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private const val didRevealKey = "pouch.didReveal.v1"

@Composable
internal fun PackRecallScreen(verse: Verse, source: Rect, onReveal: () -> Unit, onClose: () -> Unit) {
    val colors = AppTheme.colors
    val scope = rememberCoroutineScope()
    // The default 1% spring threshold can still leave the card several pixels from its row.
    val lift = remember { Animatable(0f, visibilityThreshold = 0.00025f) }
    val inTransit by remember { derivedStateOf { lift.value < 1f } }
    var closing by remember { mutableStateOf(false) }
    var drag by remember { mutableStateOf(Offset.Zero) }
    var settling by remember { mutableStateOf<Job?>(null) }
    var holding by remember { mutableStateOf(false) }
    var accessibleAnswer by remember { mutableStateOf(false) }
    val showing = holding || accessibleAnswer
    val activity = SRSStore.shared.activityLabel(verse)
    var didReveal by remember { mutableStateOf(AppDefaults.standard.getBool(didRevealKey) == true) }
    val reduced = AppMotion.reduceMotion

    fun reveal() {
        if (!didReveal) {
            didReveal = true
            AppDefaults.standard.putBool(didRevealKey, true)
        }
        onReveal()
    }

    fun close(speed: Float? = null) {
        if (closing) return
        closing = true
        settling?.cancel()
        scope.launch {
            val motion = if (speed == null) AppMotion.repeated<Float>() else AppMotion.release(speed > 0f)
            lift.animateTo(0f, motion, initialVelocity = -(speed ?: 0f))
            onClose()
        }
    }

    LaunchedEffect(Unit) { lift.animateTo(1f, AppMotion.repeated()) }
    BackHandler { close() }
    val insets = WindowInsets.safeDrawing.asPaddingValues()
    val left = insets.calculateLeftPadding(LocalLayoutDirection.current)
    Box(Modifier.fillMaxSize()) {
        Box(Modifier.matchParentSize().graphicsLayer { alpha = lift.value }.background(colors.background))
        BoxWithConstraints(Modifier.fillMaxSize().padding(insets), contentAlignment = Alignment.Center) {
            val fitting = PackListLayout.liftedWidth(
                listWidth = with(LocalDensity.current) { source.width.toDp().value },
                focalWidth = (AppLayout.studyColumnWidth - AppLayout.screenMargin * 2).value,
                areaWidth = maxWidth.value,
                areaHeight = maxHeight.value,
                aspect = AppLayout.cardAspect,
                margin = AppLayout.screenMargin.value,
            )
            val width = minOf(fitting.dp, (maxHeight - 76.dp) * AppLayout.cardAspect).coerceAtLeast(1.dp)
            val origin = with(LocalDensity.current) {
                source.center - Offset((left + maxWidth / 2).toPx(), (insets.calculateTopPadding() + maxHeight / 2).toPx())
            }
            val paperWidth = with(LocalDensity.current) { width.toPx() }
            val paperHeight = width / AppLayout.cardAspect

            Box(
                Modifier.matchParentSize().pointerInput(verse.id, origin, paperWidth) {
                    val centre = Offset(size.width / 2f, size.height / 2f)
                    val half = Offset(paperWidth / 2f, paperWidth / AppLayout.cardAspect / 2f)
                    val paper = Rect(centre - half, centre + half)
                    awaitEachGesture {
                        val down = awaitFirstDown()
                        if (closing) return@awaitEachGesture
                        settling?.cancel()
                        val onPaper = paper.contains(down.position)
                        val tracker = VelocityTracker()
                        tracker.addPosition(down.uptimeMillis, down.position)
                        var moving = false
                        val check = if (!onPaper) null else scope.launch {
                            delay(120)
                            holding = true
                            reveal()
                        }
                        try {
                            while (true) {
                                val change = awaitPointerEvent().changes.firstOrNull { it.id == down.id } ?: break
                                if (change.isConsumed) break
                                val distance = change.position - down.position
                                if (!change.pressed) {
                                    if (!moving && !onPaper) close()
                                    if (moving) {
                                        val v = tracker.calculateVelocity()
                                        val projected = drag + Offset(v.x, v.y) * PackListLayout.flickProjectionSeconds
                                        if (PackListLayout.putsCardBack(projected.getDistance(), size.width.toFloat(), size.height.toFloat())) {
                                            close(PackListLayout.springVelocity(v.x, v.y, origin.x - drag.x, origin.y - drag.y))
                                        } else {
                                            settling = scope.launch {
                                                animate(Offset.VectorConverter, drag, Offset.Zero, Offset(v.x, v.y), AppMotion.settle()) { value, _ ->
                                                    drag = value
                                                }
                                            }
                                        }
                                    }
                                    break
                                }
                                tracker.addPosition(change.uptimeMillis, change.position)
                                if (!moving && distance.getDistance() > viewConfiguration.touchSlop) {
                                    moving = true
                                    check?.cancel()
                                    holding = false
                                }
                                if (moving) {
                                    drag = distance
                                    change.consume()
                                }
                            }
                        } finally {
                            check?.cancel()
                            holding = false
                        }
                    }
                },
            )
            Box(
                Modifier
                    .graphicsLayer {
                        val progress = lift.value.coerceIn(0f, 1f)
                        val delta = origin * (1 - progress) + drag * progress
                        val scale = (1 + (source.width / paperWidth - 1) * (1 - progress)) *
                            PackListLayout.liftedScale(drag.getDistance() * progress, paperWidth)
                        scaleX = if (reduced) 1f else scale
                        scaleY = scaleX
                        translationX = if (reduced) 0f else delta.x
                        translationY = if (reduced) 0f else delta.y
                        alpha = if (reduced) progress else 1f
                    }
                    .clearAndSetSemantics {
                        contentDescription = (if (showing) "${verse.spokenHeading}. ${verse.verse}" else "${verse.book} ${verse.reference}") +
                            (activity?.let { ". $it" } ?: "")
                        role = Role.Button
                        onClick(if (showing) "Hide verse" else "Reveal verse") {
                            accessibleAnswer = !accessibleAnswer
                            if (accessibleAnswer) reveal()
                            true
                        }
                    },
            ) {
                PackRecallCard(verse, width, revealed = showing)
                if (!reduced && inTransit) {
                    // The footer controls affect line fitting. Scale the original list layout
                    // into place so the last frame has exactly the same text and controls.
                    val sourceWidth = with(LocalDensity.current) { source.width.toDp() }
                    Box(Modifier.matchParentSize(), contentAlignment = Alignment.Center) {
                        Box(
                            Modifier.requiredSize(sourceWidth, sourceWidth / AppLayout.cardAspect)
                                .graphicsLayer {
                                    alpha = (1f - lift.value).coerceIn(0f, 1f)
                                    scaleX = paperWidth / source.width
                                    scaleY = scaleX
                                },
                        ) {
                            ListCard(verse, sourceWidth)
                        }
                    }
                }
            }
            Column(
                Modifier
                    .align(Alignment.TopCenter)
                    .offset(y = (maxHeight + paperHeight) / 2 + 12.dp)
                    .graphicsLayer { alpha = if (drag == Offset.Zero) lift.value else 0f }
                    .clearAndSetSemantics {},
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                if (activity != null) Text(activity, style = AppType.footnote, color = colors.secondaryLabel)
                if (!didReveal) Text("Hold the card to reveal the verse", style = AppType.footnote, color = colors.secondaryLabel)
            }
            ChromeIconButton(
                R.drawable.ic_x, "Close reference",
                Modifier.align(Alignment.TopStart).padding(start = AppLayout.screenMargin, top = 8.dp)
                    .graphicsLayer { alpha = lift.value },
                onClick = { close() },
            )
        }
    }
}
