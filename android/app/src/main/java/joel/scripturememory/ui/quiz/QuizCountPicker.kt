package joel.scripturememory.ui.quiz

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import joel.scripturememory.R
import joel.scripturememory.system.HapticEngine
import joel.scripturememory.ui.components.PrimaryButton
import joel.scripturememory.ui.components.RoundStepButton
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.TextButton
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import joel.scripturememory.ui.theme.isAccessibilityTextSize

private const val repeatStartMillis = 400L
private const val repeatMillis = 70L

@Stable
class QuizCountEntry {
    var draft by mutableStateOf("")
    var typing by mutableStateOf(false)
    val focus = FocusRequester()
}

private val countStyle = AppType.title3.copy(
    textAlign = TextAlign.Center,
    fontFeatureSettings = "tnum",
)

@Composable
fun QuizCountPicker(
    count: Int,
    maximum: Int,
    onCountChange: (Int) -> Unit,
    entry: QuizCountEntry,
) {
    val colors = AppTheme.colors
    val focusManager = LocalFocusManager.current
    val upperBound = maxOf(1, maximum)
    val clampedCount = count.coerceIn(1, upperBound)

    fun set(n: Int) {
        val new = n.coerceIn(1, upperBound)
        if (new == clampedCount) return
        onCountChange(new)
        HapticEngine.light()
    }
    val commit by rememberUpdatedState<(Int) -> Unit>({ set(it) })

    LaunchedEffect(clampedCount, entry.typing) {
        if (!entry.typing) entry.draft = "$clampedCount"
    }

    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        RoundStepButton(R.drawable.ic_minus, "Fewer verses", clampedCount > 1) { set(clampedCount - 1) }
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(0.dp)) {
            BasicTextField(
                value = entry.draft,
                onValueChange = { new ->
                    entry.draft = new.filter(Char::isDigit).take(4)
                    entry.draft.toIntOrNull()?.let { onCountChange(it.coerceIn(1, upperBound)) }
                },
                modifier = Modifier
                    .width(with(LocalDensity.current) { countStyle.fontSize.toDp() * 2.8f })
                    .focusRequester(entry.focus)
                    .onFocusChanged { state ->
                        if (state.isFocused == entry.typing) return@onFocusChanged
                        entry.typing = state.isFocused
                        if (state.isFocused) {
                            entry.draft = ""
                        } else {
                            entry.draft.toIntOrNull()?.let(commit)
                        }
                    }
                    .semantics {
                        contentDescription = "Verses to quiz"
                        stateDescription = "$clampedCount of $maximum"
                    },
                textStyle = countStyle.copy(color = colors.label),
                singleLine = true,
                cursorBrush = SolidColor(colors.accent),
                keyboardOptions = KeyboardOptions(
                    keyboardType = KeyboardType.NumberPassword,
                    imeAction = ImeAction.Done,
                    autoCorrectEnabled = false,
                ),
                keyboardActions = KeyboardActions(onDone = { focusManager.clearFocus() }),
                decorationBox = { inner ->
                    Box(contentAlignment = Alignment.Center) {
                        if (entry.draft.isEmpty()) {
                            Text("$clampedCount", style = countStyle, color = colors.secondaryLabel, maxLines = 1)
                        }
                        inner()
                    }
                },
            )
            Text(
                if (clampedCount == upperBound) "all" else "of $maximum",
                Modifier.clearAndSetSemantics {},
                style = AppType.caption,
                color = colors.secondaryLabel,
            )
        }
        RoundStepButton(R.drawable.ic_plus, "More verses", clampedCount < upperBound) { set(clampedCount + 1) }
    }
}

@Composable
fun CountActions(
    count: Int,
    maximum: Int,
    onCountChange: (Int) -> Unit,
    entry: QuizCountEntry,
    title: String,
    onStart: () -> Unit,
) {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        val picker = @Composable { if (maximum > 1) QuizCountPicker(count, maximum, onCountChange, entry) }
        if (isAccessibilityTextSize()) {
            Column(
                Modifier.fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                picker()
                PrimaryButton(title, enabled = maximum > 0, onClick = onStart)
            }
        } else {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                picker()
                PrimaryButton(title, Modifier.weight(1f), enabled = maximum > 0, onClick = onStart)
            }
        }
        if (maximum > 1) QuizCountKeyboardBar(maximum, entry)
    }
}

@Composable
fun QuizCountKeyboardBar(maximum: Int, entry: QuizCountEntry) {
    val focusManager = LocalFocusManager.current
    if (!entry.typing) return
    Row(
        Modifier.fillMaxWidth().padding(top = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        TextButton("All $maximum") {
            entry.draft = "${maxOf(1, maximum)}"
            focusManager.clearFocus()
        }
        Spacer(Modifier.weight(1f))
        TextButton("Done") {
            focusManager.clearFocus()
        }
    }
}
