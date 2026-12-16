package joel.scripturememory.model

import kotlinx.serialization.Serializable
import kotlinx.serialization.Transient

@Serializable
data class Pack(
    val name: String,
    val color: String,
    val accentText: String,
    val verses: List<Verse>,
    val userPackID: String? = null,
) {
    val id: String get() = name

    val isUserMade: Boolean get() = userPackID != null
}

@Serializable
data class Verse(
    val id: Int,
    val title: String,
    val verse: String,
    val book: String,
    val reference: String,
    val subpack: String,
    val version: String? = null,
    val cardUid: String? = null,
    val part: String = "",
    @Transient val packName: String = "",
) {
    val isPrintedDEP: Boolean get() = packName.startsWith("DEP ")

    val pinnedVersion: String?
        get() {
            val v = version?.trimmingWhitespaces()
            if (v.isNullOrEmpty()) return null
            return v.uppercase(java.util.Locale.ROOT)
        }

    val spokenHeading: String
        get() = if (title.isEmpty()) "$book $reference" else "$title, $book $reference"

    val titleWords: List<String> by lazy(LazyThreadSafetyMode.PUBLICATION) { title.wordTokens }

    val verseWords: List<String> by lazy(LazyThreadSafetyMode.PUBLICATION) { verse.wordTokens }

    val srsKey: String get() = cardUid ?: legacyKey

    val legacyKey: String get() = SRSKey.make(packName, book, reference)
}
