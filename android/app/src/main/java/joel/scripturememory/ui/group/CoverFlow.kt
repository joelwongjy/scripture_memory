package joel.scripturememory.ui.group

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FiniteAnimationSpec
import androidx.compose.animation.core.calculateTargetValue
import androidx.compose.animation.core.snap
import androidx.compose.animation.rememberSplineBasedDecay
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.draggable
import androidx.compose.foundation.gestures.rememberDraggableState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import joel.scripturememory.system.HapticEngine
import joel.scripturememory.ui.packs.ShadowRadiusScale
import joel.scripturememory.ui.pouch.PaperAppearance
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.PouchInk
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlinx.coroutines.launch

private const val reach = 4
private const val perspective = 0.5f
private const val fullTurn = 56f
private val paperCorner = RoundedCornerShape(2.dp)
private const val pointsPerInch = 72f

@Stable
internal class CoverFlowState(val count: Int, start: Int) {
    val position = Animatable(start.toFloat())
    var selected by mutableIntStateOf(start)
        private set

    private var landing = false

    val middle by derivedStateOf { position.value.roundToInt() }

    suspend fun go(index: Int, spec: FiniteAnimationSpec<Float>) {
        if (index != selected) landing = true
        selected = index
        position.animateTo(index.toFloat(), if (AppMotion.reduceMotion) snap() else spec) {
            if (abs(value - index) < 0.05f) land()
        }
        land()
    }

    private fun land() {
        if (!landing) return
        landing = false
        HapticEngine.soft()
    }

    suspend fun drag(steps: Float) {
        val resists = position.value < 0 || position.value > count - 1
        position.snapTo(position.value + if (resists) steps * 0.3f else steps)
    }
}

@Composable
internal fun CoverFlow(
    state: CoverFlowState,
    cardWidth: Dp,
    spread: () -> Float,
    modifier: Modifier = Modifier,
    card: @Composable (Int) -> Unit,
) {
    val scope = rememberCoroutineScope()
    val decay = rememberSplineBasedDecay<Float>()
    val width = with(LocalDensity.current) { cardWidth.toPx() }
    val step = width * 0.5f
    val flat = AppMotion.reduceMotion
    Box(
        modifier
            .fillMaxWidth()
            .draggable(
                orientation = Orientation.Horizontal,
                state = rememberDraggableState { delta -> scope.launch { state.drag(-delta / step) } },
                onDragStopped = { velocity ->
                    val landing = state.position.value - decay.calculateTargetValue(0f, velocity) / step
                    scope.launch { state.go(landing.roundToInt().coerceIn(0, state.count - 1), AppMotion.smooth(350)) }
                },
            ),
        contentAlignment = Alignment.Center,
    ) {
        PaperAppearance {
            val paperEdge = PouchInk.paperEdge(AppTheme.isDark)
            val middle = state.middle
            for (i in (middle - reach).coerceAtLeast(0)..(middle + reach).coerceAtMost(state.count - 1)) {
                key(i) {
                    Box(
                        Modifier
                            .zIndex(-abs(i - middle).toFloat())
                            .width(cardWidth)
                            .graphicsLayer {
                                val steps = i - state.position.value
                                val turn = steps.coerceIn(-1f, 1f)
                                val open = spread()
                                val place = if (flat) steps * 1.05f else turn * 0.6f + (steps - turn) * 0.16f
                                translationX = place * width * open
                                scaleX = 1f - 0.14f * abs(turn) * open
                                scaleY = scaleX
                                rotationY = if (flat) 0f else -fullTurn * turn * open
                                cameraDistance = width / perspective / pointsPerInch
                            }
                            .dropShadow(paperCorner) {
                                val away = if (flat) 0f else abs(i - state.position.value).coerceAtMost(1f) * spread()
                                radius = 10.dp.toPx() * ShadowRadiusScale
                                color = Color.Black
                                alpha = 0.14f - 0.08f * away
                                offset = Offset(0f, 4.dp.toPx())
                            }
                            .drawWithContent {
                                drawContent()
                                if (!flat) drawTurnShade((i - state.position.value).coerceIn(-1f, 1f) * spread(), paperEdge)
                            }
                            .then(if (i == middle) Modifier else Modifier.clearAndSetSemantics {}),
                    ) { card(i) }
                }
            }
        }
    }
}

private fun DrawScope.drawTurnShade(turn: Float, paperEdge: Color) {
    val away = abs(turn)
    if (away == 0f) return
    val far = Color.Black.copy(alpha = 0.14f * away)
    val near = Color.Black.copy(alpha = 0.04f * away)
    drawRoundRect(
        Brush.horizontalGradient(if (turn > 0) listOf(far, near) else listOf(near, far)),
        cornerRadius = CornerRadius(2.dp.toPx()),
    )
    val thickness = 1.5.dp.toPx() * sin(Math.toRadians((fullTurn * away).toDouble())).toFloat()
    drawRect(paperEdge, Offset(if (turn > 0) size.width - thickness else 0f, 0f), Size(thickness, size.height))
}
