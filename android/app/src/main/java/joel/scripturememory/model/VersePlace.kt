package joel.scripturememory.model

import kotlinx.serialization.Serializable
import kotlin.random.Random

data class VersePlace(val book: Int, val chapter: Int, val verse: Int) : Comparable<VersePlace> {

    override fun compareTo(other: VersePlace): Int =
        compareValuesBy(this, other, { it.book }, { it.chapter }, { it.verse })

    companion object {
        const val firstNewTestamentBook = 39

        private val digits = Regex("""\d+""")

        fun of(book: String, reference: String): VersePlace? {
            val found = BibleBooks.book(book) ?: return null
            val numbers = digits.findAll(reference).mapNotNull { it.value.toIntOrNull() }.toList()
            return VersePlace(BibleBooks.all.indexOf(found), numbers.getOrElse(0) { 0 }, numbers.getOrElse(1) { 0 })
        }

        fun shortBook(book: String): String =
            BibleBooks.book(book)?.aliases?.firstOrNull()?.takeIf { book.length - it.length > 3 } ?: book

        fun identity(book: String, reference: String): String {
            val name = BibleBooks.book(book)?.usfm ?: book.lowercase()
            return "$name ${reference.filterNot(Char::isWhitespace).lowercase()}"
        }
    }
}

val Verse.shortReference: String get() = "${VersePlace.shortBook(book)} $reference"

val Verse.identity: String get() = VersePlace.identity(book, reference)

val Verse.passage: VersePassage get() = VersePassage.of(book, reference)

data class VersePassage(val book: String, val reference: String, val verses: List<IntRange>) {

    fun overlaps(other: VersePassage): Boolean = book == other.book &&
        (reference == other.reference ||
            verses.any { a -> other.verses.any { b -> a.first <= b.last && b.first <= a.last } })

    companion object {
        fun of(book: String, reference: String): VersePassage {
            val compact = reference.filterNot(Char::isWhitespace).lowercase()
            var chapter = 0
            fun position(text: String): Int? {
                val parts = text.split(":").filter { it.isNotEmpty() }.map { it.filter(Char::isDigit).toIntOrNull() }
                val verse = parts.lastOrNull() ?: return null
                if (parts.size > 1) parts[0]?.let { chapter = it }
                return chapter * 1000 + verse
            }
            val verses = compact.split(",", ";").mapNotNull { part ->
                val ends = part.split("-", "–").mapNotNull(::position)
                if (ends.isEmpty() || ends.first() > ends.last()) null else ends.first()..ends.last()
            }
            return VersePassage(BibleBooks.book(book)?.usfm ?: book.lowercase(), compact, verses)
        }

        fun separateCount(passages: List<VersePassage>): Int = passages.groupBy { it.book }.values.sumOf { inBook ->
            inBook.fold(emptyList<List<VersePassage>>()) { clusters, passage ->
                val (touching, apart) = clusters.partition { it.any(passage::overlaps) }
                apart + listOf(touching.flatten() + passage)
            }.size
        }
    }
}

enum class Testament(val title: String) {
    Old("Old Testament"),
    New("New Testament"),
    Other("Other"),
}

data class BookGroup(val name: String, val testament: Testament, val indices: List<Int>) {

    companion object {
        fun groups(references: List<Pair<String, String>>): List<BookGroup> {
            val placed = sortedMapOf<Int, MutableList<Pair<VersePlace, Int>>>()
            val other = sortedMapOf<String, MutableList<Int>>()
            references.forEachIndexed { i, (book, reference) ->
                val place = VersePlace.of(book, reference)
                if (place != null) {
                    placed.getOrPut(place.book) { mutableListOf() }.add(place to i)
                } else {
                    other.getOrPut(book) { mutableListOf() }.add(i)
                }
            }
            return placed.map { (book, verses) ->
                BookGroup(
                    BibleBooks.all[book].name,
                    if (book < VersePlace.firstNewTestamentBook) Testament.Old else Testament.New,
                    verses.sortedWith(compareBy({ it.first }, { it.second })).map { it.second },
                )
            } + other.map { (name, indices) -> BookGroup(name.ifEmpty { "No reference" }, Testament.Other, indices) }
        }
    }
}

object VerseDraw {
    fun pick(
        count: Int,
        identities: List<String>,
        avoiding: Set<String> = emptySet(),
        random: Random = Random.Default,
    ): List<Int> {
        val seen = HashSet<String>()
        val order = identities.indices.shuffled(random).filter { seen.add(identities[it]) }
        val (repeats, fresh) = order.partition { identities[it] in avoiding }
        return (fresh + repeats).take(count.coerceAtLeast(0))
    }

    fun pickSeparate(count: Int, passages: List<VersePassage>): List<Int> {
        val picked = mutableListOf<Int>()
        for (i in passages.indices.shuffled()) {
            if (picked.size >= count) break
            if (picked.none { passages[it].overlaps(passages[i]) }) picked += i
        }
        return picked
    }
}

data class VerseSpan(val count: Int, val first: Int = 0, val last: Int = count - 1) {

    val isWhole: Boolean get() = first == 0 && last == count - 1
    val size: Int get() = last - first + 1

    fun startingAt(index: Int) = copy(first = index, last = if (last < index) count - 1 else last)

    fun endingAt(index: Int) = copy(first = if (first > index) 0 else first, last = index)

    fun label(name: (Int) -> String): String = when {
        isWhole -> "All verses"
        first == last -> "Only ${name(first)}"
        last == count - 1 -> "From ${name(first)}"
        first == 0 -> "Up to ${name(last)}"
        else -> "${name(first)} to ${name(last)}"
    }
}

@Serializable
data class ContestTest(
    val upTo: String,
    val lastKey: String,
    val keys: List<String>,
    val showsAnswers: Boolean = false,
) {
    companion object {
        fun startKey(shipped: List<String>, own: List<String>, current: String?, learnt: Set<String>): String? {
            if (current in shipped) return current
            val hasFinishedShipped = shipped.all { it in learnt }
            if (hasFinishedShipped && current in own) return current
            if (hasFinishedShipped) own.lastOrNull { it in learnt }?.let { return it }
            return shipped.lastOrNull { it in learnt } ?: shipped.firstOrNull() ?: own.firstOrNull()
        }
    }
}
