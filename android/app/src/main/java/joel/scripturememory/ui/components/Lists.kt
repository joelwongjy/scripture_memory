package joel.scripturememory.ui.components

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import joel.scripturememory.R
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import joel.scripturememory.ui.theme.isAccessibilityTextSize
import joel.scripturememory.ui.theme.sizeInDp

@Composable
fun ListHeading(title: String, modifier: Modifier = Modifier) {
    Text(title, modifier.semantics { heading() }, style = AppType.title2, color = AppTheme.colors.label)
}

@Composable
fun ListNote(text: String, modifier: Modifier = Modifier) {
    Text(text, modifier, style = AppType.footnote, color = AppTheme.colors.secondaryLabel)
}

@Composable
fun GroupedSection(
    modifier: Modifier = Modifier,
    title: String? = null,
    note: String? = null,
    footer: String? = null,
    content: @Composable () -> Unit,
) {
    Column(modifier.fillMaxWidth()) {
        if (title != null) ListHeading(title, Modifier.padding(top = 12.dp, bottom = 4.dp))
        if (note != null) ListNote(note, Modifier.padding(bottom = 4.dp))
        content()
        if (footer != null) ListNote(footer, Modifier.padding(top = 8.dp))
    }
}

@Composable
fun RowDivider(inset: Dp = 0.dp) {
    Divider(Modifier.padding(start = inset))
}

@Composable
fun ListRow(
    title: String,
    modifier: Modifier = Modifier,
    subtitle: String? = null,
    value: String? = null,
    leading: (@Composable () -> Unit)? = null,
    titleColor: Color = AppTheme.colors.label,
    showsChevron: Boolean = false,
    enabled: Boolean = true,
    onClick: (() -> Unit)? = null,
    trailing: (@Composable RowScope.() -> Unit)? = null,
) {
    val colors = AppTheme.colors
    val clickModifier = if (onClick != null) {
        Modifier.pressable(enabled = enabled, pressedScale = 1f, pressedAlpha = 0.55f, onClick = onClick)
    } else {
        Modifier
    }
    val stacksValue = isAccessibilityTextSize()
    Row(
        modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 52.dp)
            .then(clickModifier)
            .padding(vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        if (leading != null) leading()
        Column(Modifier.weight(1f)) {
            Text(title, style = AppType.body, color = if (enabled) titleColor else colors.tertiaryLabel)
            if (subtitle != null) {
                Text(subtitle, Modifier.padding(top = 2.dp), style = AppType.footnote, color = colors.secondaryLabel)
            }
            if (value != null && stacksValue) Text(value, style = AppType.body, color = colors.secondaryLabel)
        }
        if (value != null && !stacksValue) Text(value, style = AppType.body, color = colors.secondaryLabel, maxLines = 1)
        if (trailing != null) trailing()
        if (showsChevron) Icon(R.drawable.ic_caret_right, size = 13.dp, tint = colors.tertiaryLabel)
    }
}

@Composable
fun ToggleRow(
    title: String,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
    subtitle: String? = null,
    leading: (@Composable () -> Unit)? = null,
    enabled: Boolean = true,
) {
    val colors = AppTheme.colors
    Row(
        modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 52.dp)
            .toggleable(
                value = checked,
                enabled = enabled,
                role = Role.Switch,
                interactionSource = remember { androidx.compose.foundation.interaction.MutableInteractionSource() },
                indication = null,
                onValueChange = onCheckedChange,
            )
            .padding(vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        if (leading != null) leading()
        Column(Modifier.weight(1f)) {
            Text(title, style = AppType.body, color = if (enabled) colors.label else colors.tertiaryLabel)
            if (subtitle != null) {
                Text(subtitle, Modifier.padding(top = 2.dp), style = AppType.footnote, color = colors.secondaryLabel)
            }
        }
        ToggleTrack(checked)
    }
}

@Composable
fun ToggleTrack(checked: Boolean, tint: Color = AppTheme.colors.accent) {
    val colors = AppTheme.colors
    val track by animateColorAsState(if (checked) tint else colors.line, AppMotion.control(), label = "track")
    val knob by animateColorAsState(if (checked) colors.onAccent else Color.White, AppMotion.control(), label = "knob")
    val thumb by animateDpAsState(if (checked) 21.dp else 3.dp, AppMotion.control(), label = "thumb")
    Box(
        Modifier
            .size(width = 48.dp, height = 30.dp)
            .clip(RoundedCornerShape(percent = 50))
            .background(track),
    ) {
        Box(
            Modifier
                .offset { IntOffset(thumb.roundToPx(), 3.dp.roundToPx()) }
                .size(24.dp)
                .softShadow(CircleShape, 2.dp)
                .clip(CircleShape)
                .background(knob),
        )
    }
}

@Composable
fun SelectionMark(selected: Boolean) {
    val colors = AppTheme.colors
    val dot by animateDpAsState(if (selected) 14.dp else 0.dp, AppMotion.repeated(), label = "radio")
    Box(
        Modifier.size(24.dp).border(
            if (selected) 2.dp else AppLayout.outline,
            if (selected) colors.label else colors.secondaryLabel,
            CircleShape,
        ),
        contentAlignment = Alignment.Center,
    ) { Box(Modifier.size(dot).background(colors.label, CircleShape)) }
}

@Composable
fun Checkbox(checked: Boolean) {
    val colors = AppTheme.colors
    val shape = RoundedCornerShape(6.dp)
    val fill by animateColorAsState(if (checked) colors.label else colors.label.copy(alpha = 0f), AppMotion.repeated(), label = "checkbox")
    Box(
        Modifier
            .size(24.dp)
            .background(fill, shape)
            .then(if (checked) Modifier else Modifier.border(AppLayout.outline, colors.secondaryLabel, shape)),
        contentAlignment = Alignment.Center,
    ) { if (checked) Icon(R.drawable.ic_check, size = 16.dp, tint = colors.background) }
}

@Composable
fun AddItemRow(title: String, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val colors = AppTheme.colors
    val circle = AppType.title2.sizeInDp().dp * 1.15f
    Row(
        modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 52.dp)
            .semantics(mergeDescendants = true) { role = Role.Button }
            .pressable(pressedScale = 1f, pressedAlpha = 0.55f, onClick = onClick)
            .padding(vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Box(Modifier.size(circle).clip(CircleShape).background(colors.accent), contentAlignment = Alignment.Center) {
            Icon(R.drawable.ic_plus, size = circle * 0.55f, tint = colors.onAccent)
        }
        Text(title, Modifier.weight(1f), style = AppType.body.copy(fontWeight = FontWeight.Medium), color = colors.label)
    }
}
