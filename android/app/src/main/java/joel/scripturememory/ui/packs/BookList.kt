package joel.scripturememory.ui.packs

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import joel.scripturememory.R
import joel.scripturememory.model.AppDefaults
import joel.scripturememory.model.BookGroup
import joel.scripturememory.model.Pack
import joel.scripturememory.model.Testament
import joel.scripturememory.model.Verse
import joel.scripturememory.model.Wording
import joel.scripturememory.ui.components.DisclosureChevron
import joel.scripturememory.ui.components.EqualButtons
import joel.scripturememory.ui.components.Icon
import joel.scripturememory.ui.components.ListHeading
import joel.scripturememory.ui.components.PrimaryButton
import joel.scripturememory.ui.components.QuietButton
import joel.scripturememory.ui.components.RowDivider
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.outlined
import joel.scripturememory.ui.components.pressable
import joel.scripturememory.ui.components.readableColumn
import joel.scripturememory.ui.components.verseRowSubtitle
import joel.scripturememory.ui.theme.AppLayout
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

internal class BookEntry(val verse: Verse, val pack: Pack)

internal class BookShelf(val testament: Testament, val books: List<Pair<String, List<BookEntry>>>)

internal fun bookShelves(packs: List<Pack>): List<BookShelf> {
    val entries = packs.flatMap { pack -> pack.verses.map { BookEntry(it, pack) } }
    val groups = BookGroup.groups(entries.map { it.verse.book to it.verse.reference })
    return Testament.entries.mapNotNull { testament ->
        val books = groups.filter { it.testament == testament }.map { group -> group.name to group.indices.map(entries::get) }
        if (books.isEmpty()) null else BookShelf(testament, books)
    }
}

internal fun bookKey(name: String) = "book_$name"

internal fun List<BookShelf>.headerIndex(name: String): Int {
    var index = 0
    for (shelf in this) {
        index++
        for (book in shelf.books) {
            if (book.first == name) return index
            index++
        }
    }
    return 0
}

internal val BookTileMinimum = 148.dp
internal val BookTileGap = 8.dp

private sealed interface BookRow {
    val key: String

    class Header(val name: String, val count: Int, val isFirst: Boolean) : BookRow {
        override val key = bookKey(name)
    }

    class Study(val name: String, val verses: List<Verse>, val learnt: List<Verse>) : BookRow {
        override val key = "study_$name"
    }

    class Tiles(val book: Pack, val first: Int, val entries: List<BookEntry>, val isLast: Boolean) : BookRow {
        override val key = "tiles_${entries.first().verse.srsKey}"
    }
}

internal fun LazyListScope.bookSections(
    shelves: List<BookShelf>,
    expanded: String?,
    columns: Int,
    onToggle: (String) -> Unit,
    isLearnt: (Verse) -> Boolean,
    onStudy: (book: String, verses: List<Verse>, isLearntReview: Boolean) -> Unit,
    onOpen: (book: Pack, index: Int, source: Pack) -> Unit,
) {
    shelves.forEach { shelf ->
        item(key = "testament_${shelf.testament}") {
            ListHeading(
                shelf.testament.title,
                Modifier
                    .animateItem()
                    .readableColumn()
                    .fillMaxWidth()
                    .padding(horizontal = AppLayout.screenMargin)
                    .padding(top = 24.dp, bottom = 4.dp),
            )
        }
        val rows = shelf.books.flatMapIndexed { i, (name, entries) ->
            val tiles = if (name == expanded) entries.chunked(columns) else emptyList()
            val verses = entries.map { it.verse }
            val learnt = if (tiles.isEmpty()) emptyList() else verses.filter(isLearnt)
            val book = Pack(name = name, color = entries.first().pack.color, accentText = "", verses = verses)
            buildList {
                add(BookRow.Header(name, entries.size, isFirst = i == 0))
                if (tiles.isNotEmpty()) {
                    add(BookRow.Study(name, verses, learnt))
                }
                tiles.forEachIndexed { t, row ->
                    add(BookRow.Tiles(book, t * columns, row, isLast = t == tiles.lastIndex))
                }
            }
        }
        items(rows.size, key = { rows[it].key }) { i ->
            Column(
                Modifier
                    .animateItem()
                    .readableColumn()
                    .padding(horizontal = AppLayout.screenMargin),
            ) {
                when (val row = rows[i]) {
                    is BookRow.Header -> {
                        if (!row.isFirst) RowDivider()
                        BookHeader(row.name, row.count, row.name == expanded) { onToggle(row.name) }
                    }
                    is BookRow.Study -> StudyButtons(row, onStudy)
                    is BookRow.Tiles -> Row(
                        Modifier
                            .fillMaxWidth()
                            .padding(bottom = if (row.isLast) 20.dp else BookTileGap)
                            .height(IntrinsicSize.Min),
                        horizontalArrangement = Arrangement.spacedBy(BookTileGap),
                    ) {
                        row.entries.forEachIndexed { t, entry ->
                            VerseTile(entry, isLearnt(entry.verse), Modifier.weight(1f).fillMaxHeight()) {
                                onOpen(row.book, row.first + t, entry.pack)
                            }
                        }
                        repeat(columns - row.entries.size) { Spacer(Modifier.weight(1f)) }
                    }
                }
            }
        }
    }
}

@Composable
private fun StudyButtons(row: BookRow.Study, onStudy: (String, List<Verse>, Boolean) -> Unit) {
    val count = row.verses.size
    EqualButtons(Modifier.fillMaxWidth().padding(bottom = 16.dp)) {
        if (row.learnt.isNotEmpty()) {
            PrimaryButton("Review ${row.learnt.size} learnt") { onStudy(row.name, row.learnt, true) }
        }
        if (row.learnt.size < count) {
            QuietButton(if (count == 1) "Practise 1 verse" else "Practise all $count", Modifier.fillMaxWidth(), fills = true) {
                onStudy(row.name, row.verses, false)
            }
        }
    }
}

@Composable
private fun VerseTile(entry: BookEntry, isLearnt: Boolean, modifier: Modifier, onClick: () -> Unit) {
    val colors = AppTheme.colors
    val verse = entry.verse
    Column(
        modifier
            .semantics(mergeDescendants = true) {}
            .pressable(label = "Open ${entry.verse.book}", onClick = onClick)
            .outlined()
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Row(
            Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Row(
                Modifier.weight(1f),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Text(
                    verse.reference,
                    Modifier.weight(1f, fill = false).semantics { contentDescription = "${verse.book} ${verse.reference}" },
                    style = AppType.headline,
                    color = colors.label,
                )
                if (isLearnt) Icon(R.drawable.ic_check, size = 14.dp, tint = colors.green, contentDescription = "Learnt")
            }
            PackBadge(entry.pack, width = 32.dp)
        }
        Text(verseRowSubtitle(verse), style = AppType.footnote, color = colors.secondaryLabel)
    }
}

@Composable
private fun BookHeader(name: String, count: Int, isExpanded: Boolean, onClick: () -> Unit) {
    val colors = AppTheme.colors
    Row(
        Modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) {
                contentDescription = "$name, ${Wording.verses(count)}"
                stateDescription = if (isExpanded) "Expanded" else "Collapsed"
            }
            .pressable(pressedScale = 1f, pressedAlpha = 0.55f, onClick = onClick)
            .padding(vertical = 18.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text(
            name,
            Modifier.weight(1f),
            style = AppType.body.copy(fontWeight = FontWeight.Medium),
            color = colors.label,
        )
        Text("$count", style = AppType.body, color = colors.secondaryLabel)
        DisclosureChevron(isExpanded)
    }
}
