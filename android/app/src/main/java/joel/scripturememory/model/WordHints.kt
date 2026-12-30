package joel.scripturememory.model

enum class WordHints {
    fading,
    always,
    never;

    val displayName: String
        get() = when (this) {
            fading -> "Fade as you learn"
            always -> "Always show"
            never -> "Never show"
        }

    val explanation: String
        get() = when (this) {
            fading -> "Blanks disappear as you remember a verse for longer. They come back if you forget it."
            always -> "Show a blank for every word."
            never -> "Show only the reference."
        }

    fun faded(state: SRSCardState?): Int = when (this) {
        always -> 0
        never -> mostFaded
        fading -> when {
            state?.phase != SRSPhase.review -> 0
            state.interval < 2 -> 1
            state.interval < 7 -> 2
            state.interval < 21 -> 3
            else -> mostFaded
        }
    }

    companion object {
        const val storageKey = "wordHints.v1"
        const val hardModeKey = "hardMode"
        const val noticeKey = "wordHintsNoticeSeen.v1"
        const val mostFaded = 4

        fun saved(defaults: KeyValueStore = AppDefaults.standard): WordHints {
            val choice = defaults.getString(storageKey)
            entries.firstOrNull { it.name == choice }?.let { return it }
            return when (defaults.getBool(hardModeKey)) {
                null -> fading
                true -> never
                false -> always
            }
        }

        fun showsBlank(word: Int, faded: Int): Boolean = when (word % 4) {
            0 -> faded < 4
            1 -> faded < 2
            2 -> faded < 3
            else -> faded < 1
        }

        fun notice(faded: Int): String? = when (faded) {
            0 -> null
            mostFaded -> "You know this one well now, so there are no blanks."
            else -> "You know this one better now, so there are fewer blanks."
        }

        fun spoken(section: String, words: List<String>, revealed: Int): String {
            val left = maxOf(0, words.size - revealed)
            val progress = if (left == 0) "Complete" else "$left ${if (left == 1) "word" else "words"} left"
            return (listOf(section) + (if (revealed > 0) listOf(words.take(revealed).joinToString(" ")) else emptyList()) + progress)
                .joinToString(". ")
        }
    }
}
