package joel.scripturememory.ui.components

import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import joel.scripturememory.ui.packs.ShadowRadiusScale
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import joel.scripturememory.ui.theme.sizeInDp

private val Capsule = RoundedCornerShape(percent = 50)

val BarButtonSize = 40.dp

@Composable
fun EqualButtons(modifier: Modifier = Modifier, spacing: Dp = 8.dp, content: @Composable () -> Unit) {
    Layout(content, modifier) { measurables, constraints ->
        if (measurables.isEmpty()) return@Layout layout(constraints.minWidth, 0) {}
        val gap = spacing.roundToPx()
        val share = (constraints.maxWidth - gap * (measurables.size - 1)) / measurables.size
        val isRow = measurables.all { it.maxIntrinsicWidth(Constraints.Infinity) <= share }
        val width = if (isRow) share else constraints.maxWidth
        val rowHeight = if (isRow) measurables.maxOf { it.minIntrinsicHeight(width) } else 0
        val placeables = measurables.map { it.measure(Constraints(width, width, minHeight = rowHeight)) }
        val height = if (isRow) placeables.maxOf { it.height } else placeables.sumOf { it.height } + gap * (placeables.size - 1)
        layout(constraints.maxWidth, height) {
            var x = 0
            var y = 0
            placeables.forEach {
                it.placeRelative(x, y)
                if (isRow) x += width + gap else y += it.height + gap
            }
        }
    }
}

@Composable
fun PrimaryButton(
    title: String,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    height: Dp = 52.dp,
    leadingIcon: Int? = null,
    onClick: () -> Unit,
) {
    val colors = AppTheme.colors
    Row(
        modifier
            .fillMaxWidth()
            .heightIn(min = height)
            .alpha(if (enabled) 1f else 0.3f)
            .pressable(enabled = enabled, onClick = onClick)
            .clip(BoxShape)
            .background(colors.accent)
            .padding(horizontal = 20.dp, vertical = 8.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (leadingIcon != null) Icon(leadingIcon, size = 20.dp, tint = colors.onAccent)
        Text(title, style = AppType.headline, color = colors.onAccent, textAlign = TextAlign.Center)
    }
}

@Composable
fun QuietButton(
    title: String,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    tint: Color = AppTheme.colors.accent,
    leadingIcon: Int? = null,
    fills: Boolean = false,
    onClick: () -> Unit,
) {
    Row(
        modifier
            .heightIn(min = if (fills) 52.dp else 44.dp)
            .alpha(if (enabled) 1f else 0.4f)
            .pressable(enabled = enabled, pressedScale = 0.97f, onClick = onClick)
            .clip(BoxShape)
            .background(AppTheme.colors.fill)
            .padding(horizontal = 12.dp, vertical = 6.dp),
        horizontalArrangement = Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (leadingIcon != null) Icon(leadingIcon, size = AppType.body.sizeInDp().dp, tint = tint)
        Text(title, style = if (fills) AppType.headline else AppType.subheadline.copy(fontWeight = FontWeight.SemiBold), color = tint, maxLines = 1)
    }
}

@Composable
fun CompactPrimaryButton(title: String, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val colors = AppTheme.colors
    Box(
        modifier
            .heightIn(min = 44.dp)
            .pressable(onClick = onClick)
            .clip(RoundedCornerShape(8.dp))
            .background(colors.accent)
            .padding(horizontal = 16.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(title, style = AppType.subheadline.copy(fontWeight = FontWeight.SemiBold), color = colors.onAccent, maxLines = 1)
    }
}

@Composable
fun ChoicePill(title: String, isOn: Boolean, modifier: Modifier = Modifier, spoken: String = title, onClick: () -> Unit) {
    val colors = AppTheme.colors
    val fill by animateColorAsState(if (isOn) colors.label else colors.fill, AppMotion.repeated(), label = "pill")
    Box(
        modifier
            .clearAndSetSemantics {
                contentDescription = spoken
                role = Role.Button
                selected = isOn
                onClick { onClick(); true }
            }
            .heightIn(min = 44.dp)
            .pressable(pressedScale = 0.95f, onClick = onClick)
            .clip(Capsule)
            .background(fill)
            .padding(horizontal = 16.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            title,
            style = AppType.subheadline.copy(fontWeight = FontWeight.SemiBold),
            color = if (isOn) colors.background else colors.label,
            maxLines = 1,
        )
    }
}

@Composable
fun ChromeIconButton(
    icon: Int,
    label: String,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    tint: Color = AppTheme.colors.label,
    size: Dp = 44.dp,
    iconSize: Dp = 18.dp,
    onClick: () -> Unit,
) {
    val colors = AppTheme.colors
    Box(
        modifier
            .size(size)
            .alpha(if (enabled) 1f else 0.4f)
            .semantics { contentDescription = label }
            .pressable(enabled = enabled, pressedScale = 0.92f, onClick = onClick)
            .clip(CircleShape)
            .background(colors.fill),
        contentAlignment = Alignment.Center,
    ) {
        Icon(icon, size = iconSize, tint = tint)
    }
}

@Composable
fun BarIconButton(
    icon: Int,
    label: String,
    modifier: Modifier = Modifier,
    onClick: () -> Unit,
) {
    Box(
        modifier
            .size(AppLayout.minTapTarget)
            .semantics { contentDescription = label }
            .dimOnPress(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Icon(icon, size = 22.dp, tint = AppTheme.colors.label)
    }
}

@Composable
fun BarCircleButton(
    icon: Int,
    label: String,
    modifier: Modifier = Modifier,
    onClick: () -> Unit,
) = ChromeIconButton(icon, label, modifier, size = BarButtonSize, onClick = onClick)

@Composable
fun BarPillButton(
    title: String,
    modifier: Modifier = Modifier,
    onClick: () -> Unit,
) {
    Box(
        modifier
            .heightIn(min = BarButtonSize)
            .pressable(pressedScale = 0.95f, onClick = onClick)
            .clip(Capsule)
            .background(AppTheme.colors.fill)
            .padding(horizontal = 16.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(title, style = AppType.subheadline.copy(fontWeight = FontWeight.SemiBold), color = AppTheme.colors.label, maxLines = 1)
    }
}

@Composable
fun TextButton(
    title: String,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    style: TextStyle = AppType.callout,
    onClick: () -> Unit,
) {
    Box(
        modifier
            .heightIn(min = 48.dp)
            .alpha(if (enabled) 1f else 0.4f)
            .dimOnPress(enabled = enabled, onClick = onClick)
            .padding(horizontal = 4.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(title, style = textActionStyle(style), color = AppTheme.colors.label)
    }
}

fun textActionStyle(base: TextStyle = AppType.subheadline): TextStyle =
    base.copy(fontWeight = FontWeight.SemiBold, textDecoration = TextDecoration.Underline)

@Composable
fun BottomActionBar(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    val isDark = AppTheme.isDark
    Box(
        modifier
            .fillMaxWidth()
            .dropShadow(RectangleShape) {
                radius = 8.dp.toPx() * ShadowRadiusScale
                color = Color.Black
                alpha = if (isDark) 0.3f else 0.08f
                offset = Offset(0f, -2.dp.toPx())
            }
            .background(AppTheme.colors.chrome)
            .padding(horizontal = 16.dp)
            .padding(top = 12.dp, bottom = 8.dp),
    ) { content() }
}
