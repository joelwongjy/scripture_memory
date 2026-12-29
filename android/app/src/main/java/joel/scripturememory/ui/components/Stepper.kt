package joel.scripturememory.ui.components

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.disabled
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import joel.scripturememory.R
import joel.scripturememory.system.HapticEngine
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

@Composable
fun Stepper(
    value: Int,
    range: IntRange,
    label: String,
    onValueChange: (Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    val current by rememberUpdatedState(value)
    val change by rememberUpdatedState(onValueChange)
    fun step(delta: Int) {
        val next = (current + delta).coerceIn(range.first, range.last)
        if (next != current) change(next)
    }
    Row(modifier, verticalAlignment = Alignment.CenterVertically) {
        RoundStepButton(R.drawable.ic_minus, "Decrease $label", value > range.first) { step(-1) }
        Text(
            "$value",
            Modifier.widthIn(min = 32.dp),
            style = AppType.body.copy(fontFeatureSettings = "tnum", textAlign = TextAlign.Center),
            color = AppTheme.colors.label,
            maxLines = 1,
        )
        RoundStepButton(R.drawable.ic_plus, "Increase $label", value < range.last) { step(1) }
    }
}

@Composable
fun RoundStepButton(icon: Int, label: String, enabled: Boolean, onStep: () -> Unit) {
    val colors = AppTheme.colors
    val step by rememberUpdatedState(onStep)
    var pressed by remember { mutableStateOf(false) }
    val alpha by animateFloatAsState(if (pressed) 0.45f else 1f, AppMotion.control(), label = "stepperPress")
    Box(
        Modifier
            .size(AppLayout.minTapTarget)
            .semantics {
                role = Role.Button
                contentDescription = label
                if (!enabled) disabled()
                onClick(label) {
                    step()
                    true
                }
            }
            .pointerInput(enabled) {
                if (!enabled) return@pointerInput
                coroutineScope {
                    awaitEachGesture {
                        awaitFirstDown()
                        pressed = true
                        var held = false
                        val repeating = launch {
                            delay(420)
                            held = true
                            HapticEngine.light()
                            var ticks = 0
                            while (true) {
                                step()
                                ticks += 1
                                delay(
                                    when {
                                        ticks < 8 -> 110L
                                        ticks < 30 -> 55L
                                        else -> 25L
                                    },
                                )
                            }
                        }
                        val released = try {
                            waitForUpOrCancellation() != null
                        } finally {
                            repeating.cancel()
                            pressed = false
                        }
                        if (released && !held) {
                            HapticEngine.light()
                            step()
                        }
                    }
                }
            },
        contentAlignment = Alignment.Center,
    ) {
        Box(
            Modifier
                .size(34.dp)
                .alpha(if (enabled) alpha else 0.5f)
                .clip(CircleShape)
                .background(colors.fill),
            contentAlignment = Alignment.Center,
        ) {
            Icon(icon, Modifier.alpha(if (enabled) 1f else 0.5f), size = 16.dp, tint = colors.label)
        }
    }
}
