package joel.scripturememory.model

data class AnkiVerseCandidate(
    val reference: BibleReference,
    val text: String,
    val title: String,
    val version: String?,
    val schedule: AnkiCardSchedule? = null,
) {
    val hasProgress: Boolean get() = schedule?.let { it.kind != AnkiCardSchedule.Kind.New } ?: false
}

data class AnkiImportPlan(
    val decks: List<Deck>,
    val matches: List<Match>,
    val skipped: List<String>,
) {
    data class Deck(val name: String, val verses: List<AnkiVerseCandidate>)

    data class Match(val cardUid: String, val candidate: AnkiVerseCandidate)
}

enum class AnkiFieldRole { reference, text, title, version }

object AnkiVerseImport {

    const val exportRoot = "Scripture Memory"

    fun isExportedOwnPack(deck: String, bundledPackNames: Set<String>): Boolean =
        deck.startsWith("$exportRoot::") && deckDisplayName(deck) !in bundledPackNames

    data class BundledCard(
        val uid: String,
        val pack: String,
        val book: String,
        val reference: String,
        val version: String,
        val text: String,
        val title: String,
    ) {
        fun matches(candidate: AnkiVerseCandidate): Boolean {
            val code = if (candidate.version == "NIV11") "NIV" else candidate.version
            if (code != null && code != version) return false
            if (candidate.title.isNotEmpty() && candidate.title != title) return false
            return candidate.text == text || candidate.text == PastedVerse.cleaned(text, candidate.reference)
        }
    }

    fun plan(
        source: AnkiImport,
        bundled: List<BundledCard> = emptyList(),
        fallbackName: String = "OYO",
    ): AnkiImportPlan {
        val byReference = bundled.groupBy { referenceKey(it.book, it.reference) }
        val bundledPackNames = bundled.map { it.pack }.toSet()
        val roles = source.notes.groupBy { it.noteType }.mapValues { guessRoles(it.value) }
        val decks = linkedMapOf<String, MutableList<AnkiVerseCandidate>>()
        val matches = mutableListOf<AnkiImportPlan.Match>()
        val matched = HashSet<String>()
        val skipped = mutableListOf<String>()
        val seen = HashSet<List<String>>()

        for (note in source.notes) {
            val found = candidate(note, roles[note.noteType].orEmpty())
            if (found == null) {
                skipped += note.fields.firstOrNull { it.isNotEmpty() }.orEmpty()
                continue
            }
            val candidate = found.copy(schedule = bestSchedule(note.cards))
            val key = referenceKey(candidate.reference.book.name, candidate.reference.reference)
            val name = deckDisplayName(note.deck, fallbackName)
            if (!isExportedOwnPack(note.deck, bundledPackNames)) {
                val exact = byReference[key].orEmpty().filter { it.matches(candidate) }
                val card = exact.firstOrNull { it.pack == name } ?: exact.firstOrNull()
                if (card != null) {
                    if (matched.add(card.uid)) matches += AnkiImportPlan.Match(card.uid, candidate)
                    continue
                }
            }
            if (!seen.add(listOf(note.deck, key, candidate.version.orEmpty(), candidate.text, candidate.title))) continue
            decks.getOrPut(name) { mutableListOf() }.add(candidate)
        }
        return AnkiImportPlan(decks.map { AnkiImportPlan.Deck(it.key, it.value) }, matches, skipped)
    }

    fun referenceKey(book: String, reference: String): String =
        (BibleBooks.book(book)?.usfm ?: book.lowercase()) + "|" + SRSKey.normalizedReference(reference)

    fun deckDisplayName(deck: String, fallback: String = "OYO"): String {
        val leaf = deck.split("::").last().trimmingWhitespaces()
        return if (leaf.isEmpty() || leaf == "Default") fallback else leaf
    }

    private val referenceNames = listOf("reference", "ref", "address", "verse reference", "passage")
    private val textNames = listOf("text", "verse", "verse text", "scripture", "back", "answer")
    private val titleNames = listOf("topic", "title", "theme", "heading", "subject", "category")
    private val versionNames = listOf("version", "translation", "bible version")
    private val knownVersions = PastedVerse.knownVersions.values.toSet() + setOf("NIV84", "NIV11")

    fun isReference(value: String): Boolean {
        if (BibleReference.parse(value) != null) return true
        val pasted = PastedVerse.parse(value)
        return pasted.reference != null && pasted.text.isEmpty()
    }

    fun guessRoles(notes: List<AnkiNote>): List<AnkiFieldRole?> {
        val count = notes.maxOfOrNull { it.fields.size } ?: 0
        if (count <= 0 || notes.isEmpty()) return emptyList()
        val names = notes.first().fieldNames.map { it.lowercase().trimmingWhitespaces() }
        fun values(i: Int): List<String> = notes.map { it.fields.getOrElse(i) { "" } }
        fun share(i: Int, test: (String) -> Boolean): Double {
            val filled = values(i).filter { it.isNotEmpty() }
            return if (filled.isEmpty()) 0.0 else filled.count(test).toDouble() / filled.size
        }
        fun averageLength(i: Int): Double {
            val filled = values(i).filter { it.isNotEmpty() }
            return if (filled.isEmpty()) 0.0 else filled.sumOf { it.length }.toDouble() / filled.size
        }

        val roles = MutableList<AnkiFieldRole?>(count) { null }
        val referenceScores = (0 until count).map { i -> share(i, ::isReference) }
        val best = referenceScores.indices.maxByOrNull { referenceScores[it] }
        val named = names.indexOfFirst { it in referenceNames }
        if (best != null && referenceScores[best] >= 0.6) {
            roles[best] = AnkiFieldRole.reference
        } else if (named in 0 until count) {
            roles[named] = AnkiFieldRole.reference
        }

        val versionIndex = (0 until count).firstOrNull { i ->
            roles[i] == null && averageLength(i) > 0 &&
                ((i < names.size && names[i] in versionNames) ||
                    share(i) { PastedVerse.versionCode(it) in knownVersions } >= 0.8)
        }
        if (versionIndex != null) roles[versionIndex] = AnkiFieldRole.version

        val open = (0 until count).filter { roles[it] == null }
        val textIndex = open.firstOrNull { i -> i < names.size && names[i] in textNames && averageLength(i) > 20 }
            ?: open.maxByOrNull { averageLength(it) }
        if (textIndex != null && averageLength(textIndex) > 0) roles[textIndex] = AnkiFieldRole.text

        val rest = (0 until count).filter { roles[it] == null && averageLength(it) > 0 }
        val titleIndex = rest.firstOrNull { i -> i < names.size && names[i] in titleNames }
            ?: rest.firstOrNull { i -> averageLength(i) <= 60 && share(i) { !isReference(it) } >= 0.8 }
        if (titleIndex != null) roles[titleIndex] = AnkiFieldRole.title
        return roles
    }

    fun candidate(note: AnkiNote, roles: List<AnkiFieldRole?>): AnkiVerseCandidate? {
        fun field(role: AnkiFieldRole): String? {
            val i = roles.indexOf(role)
            if (i < 0 || i >= note.fields.size) return null
            return note.fields[i].trimmingWhitespacesAndNewlines().ifEmpty { null }
        }
        val title = field(AnkiFieldRole.title)?.replace("\n", " ").orEmpty()
        val hint = field(AnkiFieldRole.version)?.let(PastedVerse::versionCode)
            ?: versionHint(note.deck + " " + note.noteType + " " + note.tags.joinToString(" "))

        val raw = field(AnkiFieldRole.reference)
        val text = field(AnkiFieldRole.text)
        if (raw != null && text != null) {
            val pastedRef = PastedVerse.parse(raw)
            val reference = BibleReference.parse(raw) ?: pastedRef.reference
            val body = PastedVerse.parse(text)
            if (reference != null && body.text.isNotEmpty()) {
                return AnkiVerseCandidate(
                    reference = reference,
                    text = PastedVerse.cleaned(body.text, reference),
                    title = title,
                    version = pastedRef.version ?: body.version ?: hint,
                )
            }
        }

        val ordered = roles.indices.filter { roles[it] != AnkiFieldRole.title } +
            roles.indices.filter { roles[it] == AnkiFieldRole.title }
        val combined = (if (ordered.isEmpty()) note.fields.indices.toList() else ordered)
            .filter { it < note.fields.size && note.fields[it].isNotEmpty() && roles.getOrNull(it) != AnkiFieldRole.title && roles.getOrNull(it) != AnkiFieldRole.version }
            .joinToString("\n") { note.fields[it] }
        val pasted = PastedVerse.parse(combined)
        val reference = pasted.reference ?: return null
        if (pasted.text.swiftSplit(' ').size < 3) return null
        return AnkiVerseCandidate(reference, pasted.text, title, pasted.version ?: hint)
    }

    private fun versionHint(text: String): String? {
        val words = text.uppercase().splitWhere { !it.isLetterOrDigit() }.filter { it.isNotEmpty() }.toSet()
        if ("NASB95" in words || "NASB1995" in words || ("NASB" in words && "1995" in words)) return "NASB95"
        return listOf("NIV84", "NIV", "ESV", "NKJV", "KJV", "NLT", "NASB", "CSB", "BSB", "NRSV").firstOrNull { it in words }
    }

    private fun String.splitWhere(isSeparator: (Char) -> Boolean): List<String> {
        val parts = mutableListOf<String>()
        val part = StringBuilder()
        for (c in this) {
            if (isSeparator(c)) {
                parts += part.toString()
                part.clear()
            } else {
                part.append(c)
            }
        }
        parts += part.toString()
        return parts
    }

    fun bestSchedule(cards: List<AnkiCardSchedule>): AnkiCardSchedule? {
        val pool = if (cards.any { !it.isSuspended }) cards.filter { !it.isSuspended } else cards
        return pool.maxWithOrNull(compareBy({ it.intervalDays }, { rank(it.kind) }))
    }

    private fun rank(kind: AnkiCardSchedule.Kind): Int = when (kind) {
        AnkiCardSchedule.Kind.New -> 0
        AnkiCardSchedule.Kind.Learning -> 1
        AnkiCardSchedule.Kind.Relearning -> 2
        AnkiCardSchedule.Kind.Review -> 3
    }

    fun state(
        schedule: AnkiCardSchedule,
        key: String,
        now: Date,
        config: SRSConfig = SRSConfig.default,
    ): SRSCardState? {
        val ease = if (schedule.ease > 0) maxOf(schedule.ease, config.easeFloor) else config.startingEase
        val due = schedule.due ?: now
        val lastReviewed = schedule.lastReviewed
        val undated = if (lastReviewed == null) true else null
        return when (schedule.kind) {
            AnkiCardSchedule.Kind.New -> null
            AnkiCardSchedule.Kind.Learning -> SRSCardState(
                key, SRSPhase.learning, 0.0, ease, schedule.reps, schedule.lapses, 0, due, lastReviewed, undated,
            )
            AnkiCardSchedule.Kind.Relearning -> SRSCardState(
                key, SRSPhase.learning, maxOf(schedule.intervalDays, 1.0), ease, schedule.reps, schedule.lapses, 0,
                due, lastReviewed, undated,
            )
            AnkiCardSchedule.Kind.Review -> SRSCardState(
                key, SRSPhase.review, maxOf(schedule.intervalDays, 1.0), ease, maxOf(schedule.reps, 1),
                schedule.lapses, 0, due, lastReviewed, undated,
            )
        }
    }
}
