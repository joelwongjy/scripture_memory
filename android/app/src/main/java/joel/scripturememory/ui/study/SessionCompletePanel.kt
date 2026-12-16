package joel.scripturememory.ui.study

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import joel.scripturememory.R
import joel.scripturememory.model.SessionKind
import joel.scripturememory.model.StudyMode
import joel.scripturememory.model.TestSessionViewModel
import joel.scripturememory.ui.components.Icon
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType

@Composable
fun SessionCompletePanel(
    vm: TestSessionViewModel,
    studyMode: StudyMode,
    compact: Boolean,
    onRetry: () -> Unit,
    onDone: () -> Unit,
) {
    val colors = AppTheme.colors
    val practice = vm.kind == SessionKind.pack
    val count = vm.verses.size
    val again = if (practice) "Practice Again" else "Try Again"

    @Composable
    fun Done(modifier: Modifier) {
        StudyActionButton("Done", modifier, foreground = colors.onAccent, background = colors.accent, onClick = onDone)
    }

    Column(
        Modifier.fillMaxWidth(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Column(
            (if (compact) Modifier else Modifier.weight(1f).padding(bottom = 12.dp)).semantics(mergeDescendants = true) {},
            verticalArrangement = Arrangement.spacedBy(6.dp, Alignment.Bottom),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Icon(R.drawable.ic_check_circle_fill, size = 22.dp, tint = colors.green)
                Text(
                    if (practice) "Practice complete" else "Quiz complete",
                    style = if (compact) AppType.headline else AppType.title3,
                    color = colors.label,
                )
            }
            if (studyMode == StudyMode.submit) {
                val mistakes = -vm.sessionScore
                val score = when (mistakes) {
                    0 -> "No mistakes"
                    1 -> "1 mistake"
                    else -> "$mistakes mistakes"
                }
                Text(
                    if (count == 1) score else "$score · ${vm.perfectCount} of $count perfect",
                    style = AppType.body,
                    color = colors.secondaryLabel,
                )
            } else if (count > 1) {
                Text("$count verses reviewed", style = AppType.body, color = colors.secondaryLabel)
            }
        }
        if (compact) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                StudyActionButton(again, Modifier.weight(1f), foreground = colors.accent, background = Color.Transparent, onClick = onRetry)
                Done(Modifier.weight(1f))
            }
        } else {
            Done(Modifier.fillMaxWidth())
            StudyActionButton(again, Modifier.fillMaxWidth(), foreground = colors.accent, background = Color.Transparent, onClick = onRetry)
        }
    }
}
