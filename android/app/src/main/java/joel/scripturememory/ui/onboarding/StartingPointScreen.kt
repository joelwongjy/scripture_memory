package joel.scripturememory.ui.onboarding

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import joel.scripturememory.model.LearningStore
import joel.scripturememory.model.Pack
import joel.scripturememory.model.Verse
import joel.scripturememory.model.Wording
import joel.scripturememory.system.HapticEngine
import joel.scripturememory.ui.components.AlertAction
import joel.scripturememory.ui.components.AppAlert
import joel.scripturememory.ui.components.BottomActionBar
import joel.scripturememory.ui.components.GroupedSection
import joel.scripturememory.ui.components.InlineScreen
import joel.scripturememory.ui.components.ListRow
import joel.scripturememory.ui.components.PackVersePicker
import joel.scripturememory.ui.components.PrimaryButton
import joel.scripturememory.ui.components.SelectionMark
import joel.scripturememory.ui.components.TextButton
import joel.scripturememory.ui.components.readableColumn
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppTheme

@Composable
fun StartingPointScreen(
    packs: List<Pack>,
    ordered: List<Verse>,
    isOnboarding: Boolean,
    currentKey: String?,
    onPick: (Verse) -> Unit,
    onCancel: () -> Unit,
) {
    val colors = AppTheme.colors
    var pendingKey by rememberSaveable { mutableStateOf(currentKey) }
    val pending = ordered.firstOrNull { it.srsKey == pendingKey }
    val first = ordered.firstOrNull()
    var confirmsMoveBack by rememberSaveable { mutableStateOf(false) }
    val forgotten = pending?.let { verse ->
        ordered.drop(ordered.indexOfFirst { it.srsKey == verse.srsKey }).count(LearningStore.shared::isLearnt)
    } ?: 0

    InlineScreen(
        title = if (isOnboarding) "Your Starting Point" else "Current Verse",
        leading = if (isOnboarding) null else ({ TextButton("Cancel", onClick = onCancel) }),
        bottomBar = {
            Box(Modifier.background(colors.chrome).navigationBarsPadding()) {
                BottomActionBar {
                    PrimaryButton(
                        pending?.let { "Start at ${it.book} ${it.reference}" } ?: "Choose a Verse",
                        Modifier.readableColumn(),
                        enabled = pending != null,
                    ) {
                        if (pending != null) {
                            HapticEngine.light()
                            if (forgotten > 0) confirmsMoveBack = true else onPick(pending)
                        }
                    }
                }
            }
        },
    ) {
        LazyColumn(
            contentPadding = PaddingValues(all = AppLayout.screenMargin),
            verticalArrangement = Arrangement.spacedBy(24.dp),
        ) {
            item(key = "beginning") {
                Column(Modifier.readableColumn()) {
                    GroupedSection {
                        ListRow(
                            "Start from the beginning",
                            modifier = Modifier.semantics {
                                selected = first != null && pending?.srsKey == first.srsKey
                                role = Role.RadioButton
                            },
                            trailing = { SelectionMark(first != null && pending?.srsKey == first.srsKey) },
                            onClick = {
                                if (first != null) {
                                    pendingKey = first.srsKey
                                    HapticEngine.light()
                                }
                            },
                        )
                    }
                }
            }
            item(key = "packs") {
                Column(Modifier.readableColumn()) {
                    PackVersePicker(
                        packs = packs,
                        selectedKey = if (pending?.srsKey == first?.srsKey) null else pending?.srsKey,
                        header = "Or pick the verse you’re learning next",
                        note = "Verses before it are marked as learnt.",
                    ) { pendingKey = it.srsKey }
                }
            }
        }
    }

    if (confirmsMoveBack && pending != null) {
        AppAlert(
            title = "Move back to ${pending.book} ${pending.reference}?",
            message = "${Wording.verses(forgotten)} will be marked as not learnt.",
            actions = listOf(
                AlertAction("Cancel", isCancel = true),
                AlertAction("Move Back", isDestructive = true) { onPick(pending) },
            ),
            onDismiss = { confirmsMoveBack = false },
        )
    }
}
