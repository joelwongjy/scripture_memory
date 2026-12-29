package joel.scripturememory.ui.components

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import joel.scripturememory.R
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import joel.scripturememory.ui.theme.isAccessibilityTextSize
import joel.scripturememory.ui.theme.sizeInDp

private val CapsuleShape = RoundedCornerShape(percent = 50)

@Composable
fun LabelledField(
    label: String,
    value: TextFieldValue,
    onValueChange: (TextFieldValue) -> Unit,
    example: String,
    modifier: Modifier = Modifier,
    keepsExample: Boolean = false,
    isWrong: Boolean = false,
    singleLine: Boolean = true,
    minLines: Int = 1,
    keyboardOptions: KeyboardOptions = KeyboardOptions.Default,
    keyboardActions: KeyboardActions = KeyboardActions.Default,
) {
    val colors = AppTheme.colors
    var focused by remember { mutableStateOf(false) }
    val floats = focused || keepsExample || value.text.isNotEmpty()
    val rest = with(LocalDensity.current) { (AppType.caption.lineHeight.value + AppType.body.lineHeight.value).sp.toDp() } + 22.dp
    BasicTextField(
        value = value,
        onValueChange = onValueChange,
        modifier = modifier
            .fillMaxWidth()
            .onFocusChanged { focused = it.isFocused }
            .semantics { contentDescription = label },
        textStyle = AppType.body.copy(color = colors.label),
        singleLine = singleLine,
        minLines = minLines,
        keyboardOptions = keyboardOptions,
        keyboardActions = keyboardActions,
        cursorBrush = SolidColor(colors.label),
        decorationBox = { inner ->
            Column(
                Modifier
                    .fillMaxWidth()
                    .fieldBox(focused, isWrong)
                    .heightIn(min = rest)
                    .padding(horizontal = 16.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.Center,
            ) {
                AnimatedVisibility(
                    floats,
                    enter = fadeIn(AppMotion.repeated()) + expandVertically(AppMotion.repeated()),
                    exit = fadeOut(AppMotion.repeated()) + shrinkVertically(AppMotion.repeated()),
                ) {
                    Text(
                        label,
                        Modifier.padding(bottom = 2.dp),
                        style = AppType.caption,
                        color = if (isWrong) colors.red else colors.secondaryLabel,
                    )
                }
                Box {
                    if (value.text.isEmpty()) {
                        Text(if (floats) example else label, style = AppType.body, color = colors.secondaryLabel, maxLines = 1)
                    }
                    inner()
                }
            }
        },
    )
}

@Composable
fun LabelledChoice(label: String, value: String, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val colors = AppTheme.colors
    Row(
        modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) { role = Role.DropdownList }
            .pressable(pressedScale = 1f, pressedAlpha = 0.55f, onClick = onClick)
            .fieldBox(isFocused = false)
            .padding(horizontal = 16.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(label, style = AppType.caption, color = colors.secondaryLabel)
            Text(value, style = AppType.body, color = colors.label)
        }
        Icon(R.drawable.ic_caret_right, Modifier.rotate(90f), size = 15.dp, tint = colors.label)
    }
}

@Composable
fun PillButton(title: String, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val colors = AppTheme.colors
    Box(
        modifier
            .pressable(pressedScale = 0.95f, onClick = onClick)
            .outlined(CapsuleShape)
            .heightIn(min = 44.dp)
            .padding(horizontal = 14.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(title, style = AppType.subheadline.copy(fontWeight = FontWeight.Medium), color = colors.label, maxLines = 1)
    }
}

@Composable
fun PillRow(titles: List<String>, onClick: (Int) -> Unit, modifier: Modifier = Modifier) {
    Row(
        modifier
            .fillMaxWidth()
            .horizontalScroll(rememberScrollState())
            .padding(vertical = 8.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        titles.forEachIndexed { i, title -> PillButton(title, onClick = { onClick(i) }) }
    }
}

@Composable
fun StepNumber(number: Int, size: Dp = 24.dp) {
    val colors = AppTheme.colors
    Box(
        Modifier.size(size).clip(CircleShape).background(colors.fill),
        contentAlignment = Alignment.Center,
    ) {
        Text("$number", style = AppType.footnote.copy(fontWeight = FontWeight.SemiBold), color = colors.label)
    }
}

@Composable
fun StatusLine(text: String, icon: Int? = null, tint: Color = AppTheme.colors.secondaryLabel, modifier: Modifier = Modifier) {
    Row(
        modifier.padding(top = 8.dp),
        horizontalArrangement = Arrangement.spacedBy(6.dp),
        verticalAlignment = Alignment.Top,
    ) {
        if (icon != null) Icon(icon, Modifier.padding(top = 1.dp), size = AppType.footnote.sizeInDp().dp * 1.2f, tint = tint)
        Text(text, style = AppType.footnote, color = tint)
    }
}

@Composable
fun DisclosureRow(title: String, expanded: Boolean, onToggle: () -> Unit) {
    val colors = AppTheme.colors
    Row(
        Modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 52.dp)
            .semantics { stateDescription = if (expanded) "Expanded" else "Collapsed" }
            .pressable(pressedScale = 1f, pressedAlpha = 0.55f, onClick = onToggle)
            .padding(vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text(title, Modifier.weight(1f), style = AppType.body, color = colors.label)
        DisclosureChevron(expanded)
    }
}

@Composable
fun ColorSwatches(
    colors: List<Color>,
    names: List<String>,
    selected: Int,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    val outline = AppTheme.colors.label.copy(alpha = 0.12f)
    val size = 30.dp * LocalDensity.current.fontScale.coerceAtLeast(1f)
    val perRow = if (isAccessibilityTextSize()) (colors.size + 1) / 2 else colors.size
    Column(modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        colors.indices.chunked(perRow).forEach { row ->
            Row(Modifier.fillMaxWidth()) {
                row.forEach { i ->
                    Box(
                        Modifier
                            .weight(1f)
                            .heightIn(min = AppLayout.minTapTarget)
                            .semantics {
                                contentDescription = names[i]
                                role = Role.RadioButton
                                this.selected = i == selected
                            }
                            .pressable(pressedScale = 0.9f) { onSelect(i) },
                        contentAlignment = Alignment.Center,
                    ) {
                        Box(
                            Modifier
                                .size(size)
                                .clip(CircleShape)
                                .background(colors[i])
                                .border(1.dp, outline, CircleShape),
                            contentAlignment = Alignment.Center,
                        ) {
                            if (i == selected) Icon(R.drawable.ic_check, size = size * 0.47f, tint = Color.White)
                        }
                    }
                }
                repeat(perRow - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

@Composable
fun ActivityIndicator(modifier: Modifier = Modifier, size: Dp = 28.dp) {
    val tint = AppTheme.colors.secondaryLabel
    val spin = rememberInfiniteTransition(label = "spinner")
    val angle by spin.animateFloat(
        0f,
        360f,
        infiniteRepeatable(tween(900, easing = LinearEasing), RepeatMode.Restart),
        label = "spinnerAngle",
    )
    Canvas(modifier.size(size).rotate(angle)) {
        val stroke = 3.dp.toPx()
        drawArc(
            tint,
            startAngle = 0f,
            sweepAngle = 270f,
            useCenter = false,
            topLeft = Offset(stroke / 2, stroke / 2),
            size = Size(this.size.width - stroke, this.size.height - stroke),
            style = Stroke(stroke, cap = StrokeCap.Round),
        )
    }
}

@Composable
fun ProgressPanel(title: String, modifier: Modifier = Modifier) {
    Column(
        modifier,
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        ActivityIndicator()
        Text(title, style = AppType.callout, color = AppTheme.colors.secondaryLabel)
    }
}
