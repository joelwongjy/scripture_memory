package joel.scripturememory.ui.home

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import joel.scripturememory.R
import joel.scripturememory.model.LearningStore
import joel.scripturememory.model.Pack
import joel.scripturememory.model.PackListLayout
import joel.scripturememory.model.Verse
import joel.scripturememory.system.HapticEngine
import joel.scripturememory.ui.components.Icon
import joel.scripturememory.ui.components.ListHeading
import joel.scripturememory.ui.components.PaperShape
import joel.scripturememory.ui.components.RowChevron
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.floatingCard
import joel.scripturememory.ui.components.pressable
import joel.scripturememory.ui.components.softShadow
import joel.scripturememory.ui.quiz.shortName
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import joel.scripturememory.ui.theme.sizeInDp

data class LearningSpot(
    val verse: Verse,
    val pack: Pack,
    val indexInPack: Int,
    val isPinned: Boolean,
)

@Composable
fun ContinueLearningCard(
    spot: LearningSpot,
    modifier: Modifier = Modifier,
    fillsWidth: Boolean = false,
    onOpen: () -> Unit,
    onChangePin: () -> Unit,
) {
    val colors = AppTheme.colors
    val verse = spot.verse
    val learning = LearningStore.shared
    val label = "Read ${verse.book} ${verse.reference}"

    Column(
        modifier.widthIn(max = if (fillsWidth) Dp.Infinity else PackListLayout.focalCardWidth(AppType.body.sizeInDp()).dp).fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Row(
            Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                ListHeading(if (spot.isPinned) "Pinned" else "Continue learning")
                Text(
                    "${spot.indexInPack + 1} of ${spot.pack.verses.size} in ${spot.pack.shortName}",
                    style = AppType.subheadline,
                    color = colors.secondaryLabel,
                )
            }
            RoundSymbolButton(
                if (spot.isPinned) R.drawable.ic_push_pin_fill else R.drawable.ic_push_pin,
                if (spot.isPinned) "Change pinned verse" else "Pin a verse",
                Modifier.offset(x = 7.dp),
                onClick = onChangePin,
            )
        }

        BoxWithConstraints(
            Modifier
                .fillMaxWidth()
                .aspectRatio(AppLayout.cardAspect)
                .semantics { contentDescription = label }
                .pressable(onClick = onOpen)
                .softShadow(PaperShape, 8.dp),
        ) {
            HomeVerseCard(verse, learning.isLearnt(verse), maxWidth)
        }
    }
}

@Composable
fun GoToCurrentVerseCard(verse: Verse, modifier: Modifier = Modifier, onOpen: () -> Unit) {
    val colors = AppTheme.colors
    val reference = "${verse.book} ${verse.reference}"
    Row(
        modifier
            .fillMaxWidth()
            .widthIn(max = 600.dp)
            .semantics(mergeDescendants = true) { contentDescription = "Go to current verse, $reference" }
            .pressable {
                onOpen()
                HapticEngine.light()
            }
            .floatingCard(RoundedCornerShape(20.dp))
            .padding(horizontal = AppLayout.panelPadding, vertical = AppLayout.panelRowPadding),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Icon(R.drawable.ic_arrow_elbow_down_right, size = 18.dp, tint = colors.accent)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                "Go to current verse",
                style = AppType.callout.copy(fontWeight = FontWeight.SemiBold),
                color = colors.label,
            )
            Text(reference, style = AppType.footnote, color = colors.secondaryLabel)
        }
        RowChevron()
    }
}

@Composable
fun AllLearntCard(modifier: Modifier = Modifier) {
    val colors = AppTheme.colors
    Row(
        modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) {}
            .floatingCard()
            .padding(AppLayout.cardPadding),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Icon(R.drawable.ic_seal_check_fill, size = 28.dp, tint = colors.green)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text("Every verse learnt", style = AppType.headline, color = colors.label)
            Text("Keep them sharp in Daily Review below.", style = AppType.footnote, color = colors.secondaryLabel)
        }
    }
}
