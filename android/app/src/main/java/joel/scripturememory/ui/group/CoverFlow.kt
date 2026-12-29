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
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.zIndex
import joel.scripturememory.system.HapticEngine
import joel.scripturememory.ui.theme.AppMotion
import kotlinx.coroutines.launch
import kotlin.math.abs
import kotlin.math.roundToInt

private const val reach = 4
private const val perspective = 0.5f
private const val pointsPerInch = 72f

@Stable
internal class CoverFlowState(val count: Int, start: Int) {
    val position = Animatable(start.toFloat())
    var selected by mutableIntStateOf(start)
        private set

    val middle by derivedStateOf { position.value.roundToInt() }

    suspend fun go(index: Int, spec: FiniteAnimationSpec<Float>) {
        if (index != selected) HapticEngine.light()
        selected = index
        position.animateTo(index.toFloat(), if (AppMotion.reduceMotion) snap() else spec)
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
                            rotationY = if (flat) 0f else -56f * turn * open
                            cameraDistance = width / perspective / pointsPerInch
                        }
                        .then(if (i == middle) Modifier else Modifier.clearAndSetSemantics {}),
                ) { card(i) }
            }
        }
    }
}
