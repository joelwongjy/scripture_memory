package joel.scripturememory.ui.home

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import joel.scripturememory.R
import joel.scripturememory.model.AppDefaults
import joel.scripturememory.model.StreakStore
import joel.scripturememory.ui.components.BarButtonSize
import joel.scripturememory.ui.components.Icon
import joel.scripturememory.ui.components.NumericText
import joel.scripturememory.ui.components.pressable
import joel.scripturememory.ui.components.symbolBounce
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import kotlinx.coroutines.delay

private const val shownKey = "streak.shown.v1"
private const val settleMillis = 700L
private val Capsule = RoundedCornerShape(percent = 50)

@Composable
internal fun StreakBadge(onClick: () -> Unit) {
    val colors = AppTheme.colors
    val streak = StreakStore.shared
    val count = streak.current
    val lit = streak.isTodayDone
    val defaults = AppDefaults.standard
    val shown = defaults.getInt(shownKey)?.takeIf { it <= count } ?: count
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    LaunchedEffect(count, lifecycle) {
        lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            val before = defaults.getInt(shownKey)
            if (before == count) return@repeatOnLifecycle
            if (before != null && before < count) delay(settleMillis)
            defaults.putInt(shownKey, count)
        }
    }
    Row(
        Modifier
            .heightIn(min = BarButtonSize)
            .semantics(mergeDescendants = true) {
                contentDescription =
                    if (lit || count == 0) "$count day streak" else "$count day streak, open the app today to keep it"
            }
            .pressable(label = "Show your streak", pressedScale = 0.95f, onClick = onClick)
            .clip(Capsule)
            .background(colors.fill)
            .padding(horizontal = 16.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Icon(
            R.drawable.ic_fire_fill,
            Modifier.symbolBounce(shown),
            size = 22.dp,
            tint = if (lit) colors.orange else colors.tertiaryLabel,
        )
        NumericText(shown, style = AppType.subheadline.copy(fontWeight = FontWeight.SemiBold), color = colors.label)
    }
}
