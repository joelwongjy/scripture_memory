package joel.scripturememory.ui.home

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import joel.scripturememory.R
import joel.scripturememory.model.ContestStore
import joel.scripturememory.model.Wording
import joel.scripturememory.ui.components.Icon
import joel.scripturememory.ui.components.RowChevron
import joel.scripturememory.ui.components.RowDivider
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.groupedPanel
import joel.scripturememory.ui.components.pressable
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType

@Composable
internal fun GroupCard(onContest: () -> Unit, onDraw: () -> Unit) {
    val test = ContestStore.shared.test
    Column(Modifier.fillMaxWidth().padding(top = 8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(
            "Test Each Other",
            Modifier.padding(horizontal = 20.dp).semantics { heading() },
            style = AppType.title3.copy(fontWeight = FontWeight.Bold),
            color = AppTheme.colors.label,
        )
        Column(Modifier.fillMaxWidth().groupedPanel()) {
            GroupRow("Verse Draw", "Open a pack and pick any verse", R.drawable.ic_cards, onDraw)
            RowDivider()
            GroupRow(
                "Scripture Memory Contest",
                test?.let { "${Wording.verses(it.keys.size)}, up to ${it.upTo}" } ?: "Set a written test",
                R.drawable.ic_list_numbers,
                onContest,
            )
        }
    }
}

@Composable
private fun GroupRow(title: String, detail: String, icon: Int, onClick: () -> Unit) {
    val colors = AppTheme.colors
    Row(
        Modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) {}
            .pressable(pressedScale = 1f, pressedAlpha = 0.55f, onClick = onClick)
            .padding(horizontal = AppLayout.panelPadding, vertical = AppLayout.panelRowPadding),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Icon(icon, size = 26.dp, tint = colors.accent)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, style = AppType.body.copy(fontWeight = FontWeight.SemiBold), color = colors.label)
            Text(detail, style = AppType.subheadline, color = colors.secondaryLabel)
        }
        RowChevron()
    }
}
