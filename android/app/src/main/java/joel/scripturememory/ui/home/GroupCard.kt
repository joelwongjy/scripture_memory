package joel.scripturememory.ui.home

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import joel.scripturememory.model.ContestStore
import joel.scripturememory.model.Pack
import joel.scripturememory.model.Wording
import joel.scripturememory.ui.components.ListHeading
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.floatingCard
import joel.scripturememory.ui.components.pressable
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import joel.scripturememory.ui.theme.isAccessibilityTextSize

@Composable
internal fun GroupCard(packs: List<Pack>, onContest: () -> Unit, onDraw: () -> Unit) {
    val detail = ContestStore.shared.test
        ?.let { "${Wording.verses(it.keys.size)}, up to ${it.upTo.replace(' ', '\u00A0')}" }
        ?: "Write 15 from memory"
    val draw = @Composable { modifier: Modifier ->
        Tile("Verse Draw", "A random verse from any pack", onDraw, modifier) { PackFan(packs) }
    }
    val contest = @Composable { modifier: Modifier ->
        Tile("Scripture Memory Contest", detail, onContest, modifier) { TestPaperArt() }
    }
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        ListHeading("Test each other")
        if (isAccessibilityTextSize()) {
            draw(Modifier.fillMaxWidth())
            contest(Modifier.fillMaxWidth())
        } else {
            Row(Modifier.fillMaxWidth().height(IntrinsicSize.Max), horizontalArrangement = Arrangement.spacedBy(AppLayout.spacing)) {
                draw(Modifier.weight(1f).fillMaxHeight())
                contest(Modifier.weight(1f).fillMaxHeight())
            }
        }
    }
}

@Composable
private fun Tile(title: String, detail: String, onClick: () -> Unit, modifier: Modifier, art: @Composable () -> Unit) {
    val colors = AppTheme.colors
    Column(
        modifier
            .semantics(mergeDescendants = true) {}
            .pressable(onClick = onClick)
            .floatingCard()
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(2.dp),
    ) {
        Box(Modifier.fillMaxWidth().padding(bottom = 10.dp).heightIn(min = 92.dp), contentAlignment = Alignment.Center) { art() }
        Text(title, style = AppType.headline, color = colors.label)
        Text(detail, style = AppType.subheadline, color = colors.secondaryLabel)
    }
}
