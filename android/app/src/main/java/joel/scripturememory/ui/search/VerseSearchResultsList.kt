package joel.scripturememory.ui.search

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import joel.scripturememory.R
import joel.scripturememory.model.FavoritesStore
import joel.scripturememory.model.VerseSearchGroup
import joel.scripturememory.model.VerseSearchResult
import joel.scripturememory.ui.components.ContentUnavailable
import joel.scripturememory.ui.components.Icon
import joel.scripturememory.ui.components.ListHeading
import joel.scripturememory.ui.components.RowChevron
import joel.scripturememory.ui.components.RowDivider
import joel.scripturememory.ui.components.VerseRowLabel
import joel.scripturememory.ui.components.pressable
import joel.scripturememory.ui.packs.fullName
import joel.scripturememory.ui.theme.AppTheme

fun LazyListScope.verseSearchSections(
    query: String,
    results: List<VerseSearchResult>,
    onSelect: (VerseSearchResult) -> Unit,
) {
    VerseSearchGroup.grouping(results).forEach { group ->
        item(key = "pack-${group.id}") {
            ListHeading(
                group.pack.fullName,
                Modifier
                    .animateItem()
                    .padding(top = 24.dp, bottom = 4.dp),
            )
        }
        itemsIndexed(group.results, key = { _, result -> result.id }) { index, result ->
            Column(Modifier.animateItem()) {
                VerseSearchRow(result, query) { onSelect(result) }
                if (index < group.results.lastIndex) RowDivider()
            }
        }
    }
}

@Composable
fun VerseSearchNoResults(query: String, modifier: Modifier = Modifier) {
    ContentUnavailable(
        R.drawable.ic_magnifying_glass,
        "No results",
        "No verses match “$query”.",
        modifier,
    )
}

@Composable
private fun VerseSearchRow(result: VerseSearchResult, query: String, onClick: () -> Unit) {
    val colors = AppTheme.colors
    val isFavorite = FavoritesStore.shared.isFavorite(result.verse)
    VerseRowLabel(
        result.verse,
        Modifier
            .fillMaxWidth()
            .pressable(pressedScale = 1f, pressedAlpha = 0.55f, onClick = onClick)
            .padding(vertical = 11.dp),
        previewLines = 2,
        highlight = query,
        trailing = {
            if (isFavorite) {
                Icon(R.drawable.ic_star_fill, size = 15.dp, tint = colors.yellow, contentDescription = "In favourites")
            }
            RowChevron()
        },
    )
}
