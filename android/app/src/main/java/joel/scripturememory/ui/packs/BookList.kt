package joel.scripturememory.ui.packs

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import joel.scripturememory.model.AppDefaults
import joel.scripturememory.model.BookGroup
import joel.scripturememory.model.Pack
import joel.scripturememory.model.Testament
import joel.scripturememory.model.Verse
import joel.scripturememory.model.Wording
import joel.scripturememory.ui.components.RowChevron
import joel.scripturememory.ui.components.RowDivider
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.VerseRowLabel
import joel.scripturememory.ui.components.groupedRow
import joel.scripturememory.ui.components.pressable
import joel.scripturememory.ui.components.readableColumn
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType

internal enum class PackArrangement(val title: String) {
    packs("Packs"),
    books("Books"),
    ;

    companion object {
        private const val storageKey = "packs.arrangement.v1"

        fun saved(): PackArrangement =
            AppDefaults.standard.getString(storageKey)?.let { saved -> entries.firstOrNull { it.title == saved } } ?: packs

        fun save(arrangement: PackArrangement) = AppDefaults.standard.putString(storageKey, arrangement.title)
    }
}

internal class BookEntry(val verse: Verse, val pack: Pack, val index: Int)

internal class BookShelf(val testament: Testament, val books: List<Pair<String, List<BookEntry>>>)

internal fun bookShelves(packs: List<Pack>): List<BookShelf> {
    val entries = packs.flatMap { pack -> pack.verses.mapIndexed { i, verse -> BookEntry(verse, pack, i) } }
    val groups = BookGroup.groups(entries.map { it.verse.book to it.verse.reference })
    return Testament.entries.mapNotNull { testament ->
        val books = groups.filter { it.testament == testament }.map { group -> group.name to group.indices.map(entries::get) }
        if (books.isEmpty()) null else BookShelf(testament, books)
    }
}

private class BookRow(val name: String, val count: Int, val entry: BookEntry?)

internal fun LazyListScope.bookSections(
    shelves: List<BookShelf>,
    expanded: Set<String>,
    onToggle: (String) -> Unit,
    onOpen: (Pack, Int) -> Unit,
) {
    shelves.forEach { shelf ->
        item(key = "testament_${shelf.testament}") {
            Text(
                shelf.testament.title,
                Modifier
                    .animateItem()
                    .readableColumn()
                    .fillMaxWidth()
                    .padding(horizontal = AppLayout.screenMargin + AppLayout.panelPadding)
                    .padding(top = 20.dp, bottom = 8.dp)
                    .semantics { heading() },
                style = AppType.title3,
                color = AppTheme.colors.label,
            )
        }
        val rows = shelf.books.flatMap { (name, entries) ->
            listOf(BookRow(name, entries.size, null)) +
                if (name in expanded) entries.map { BookRow(name, entries.size, it) } else emptyList()
        }
        items(rows.size, key = { i -> rows[i].entry?.let { "verse_${it.verse.srsKey}" } ?: "book_${rows[i].name}" }) { i ->
            val row = rows[i]
            Column(
                Modifier
                    .animateItem()
                    .readableColumn()
                    .padding(horizontal = AppLayout.screenMargin)
                    .groupedRow(i, rows.size),
            ) {
                if (i > 0) RowDivider()
                val entry = row.entry
                if (entry == null) {
                    BookHeader(row.name, row.count, row.name in expanded) { onToggle(row.name) }
                } else {
                    VerseRowLabel(
                        entry.verse,
                        Modifier
                            .pressable(pressedScale = 1f, pressedAlpha = 0.55f, label = "Open ${entry.pack.name}") {
                                onOpen(entry.pack, entry.index)
                            }
                            .padding(horizontal = AppLayout.panelPadding, vertical = 10.dp),
                        leading = { PackBadge(entry.pack) },
                        trailing = { RowChevron() },
                    )
                }
            }
        }
    }
}

@Composable
private fun BookHeader(name: String, count: Int, isExpanded: Boolean, onClick: () -> Unit) {
    val colors = AppTheme.colors
    val turn by animateFloatAsState(if (isExpanded) 90f else 0f, AppMotion.repeated(), label = "chevron")
    Row(
        Modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) {
                contentDescription = "$name, ${Wording.verses(count)}"
                stateDescription = if (isExpanded) "Expanded" else "Collapsed"
            }
            .pressable(pressedScale = 1f, pressedAlpha = 0.55f, onClick = onClick)
            .padding(horizontal = AppLayout.panelPadding, vertical = AppLayout.panelRowPadding),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Text(
            name,
            Modifier.weight(1f),
            style = AppType.body.copy(fontWeight = if (isExpanded) FontWeight.SemiBold else FontWeight.Normal),
            color = colors.label,
        )
        Text("$count", style = AppType.body, color = colors.secondaryLabel)
        Box(Modifier.graphicsLayer { rotationZ = turn }) { RowChevron() }
    }
}
