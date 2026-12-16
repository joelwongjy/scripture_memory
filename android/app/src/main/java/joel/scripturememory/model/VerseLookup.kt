package joel.scripturememory.model

data class VerseLookupResult(val text: String, val title: String, val pack: String, val translation: String)

object VerseLookup {
    private val index by lazy {
        val results = mutableMapOf<String, MutableMap<String, VerseLookupResult>>()
        for ((packs, edition) in listOf(packsNIV84 to VerseTranslation.niv84, packsNIV11 to VerseTranslation.niv)) {
            for (pack in packs) {
                for (verse in pack.verses) {
                    val book = BibleBooks.book(verse.book) ?: continue
                    val key = book.usfm + "|" + SRSKey.normalizedReference(verse.reference)
                    val code = verse.pinnedVersion ?: edition
                    results.getOrPut(key) { mutableMapOf() }.getOrPut(code) {
                        VerseLookupResult(verse.verse, verse.title, pack.name, code)
                    }
                }
            }
        }
        results
    }

    private fun entries(reference: BibleReference) =
        index[reference.book.usfm + "|" + SRSKey.normalizedReference(reference.reference)]

    fun bundled(reference: BibleReference, translation: String): VerseLookupResult? =
        entries(reference)?.get(translation.uppercase())

    fun alternative(reference: BibleReference, translation: String): VerseLookupResult? {
        val options = entries(reference) ?: return null
        if (translation in options) return null
        return VerseTranslation.choices.firstNotNullOfOrNull { options[it] }
    }
}
