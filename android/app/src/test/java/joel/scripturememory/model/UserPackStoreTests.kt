package joel.scripturememory.model

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

class UserPackStoreTests {

    private lateinit var store: InMemoryStore
    private val packs get() = UserPackStore.shared

    @Before
    fun setUp() {
        store = InMemoryStore()
        installModel(store = store)
    }

    @Test
    fun pinnedTextIsNeverOfferedAsNiv() {
        val ref = BibleReference.parse("Col 2:8")!!
        val card = VerseLookup.bundled(ref, "NASB95")!!
        assertTrue(card.pack.startsWith("DEP 6"))
        assertTrue(card.text.contains("empty deception"))
        assertNull(VerseLookup.bundled(ref, VerseTranslation.niv84))
        assertNull(VerseLookup.bundled(ref, "NASB"))
        assertEquals(card, VerseLookup.alternative(ref, VerseTranslation.niv))
        assertEquals("https://www.bible.com/bible/100/COL.2.8.NASB1995", VerseTranslation.bibleAppURL(ref, "NASB95"))
        assertEquals("KJV", VerseLookup.bundled(BibleReference.parse("2 Tim 2:22")!!, "KJV")?.translation)
    }

    @Test
    fun closingAnUnchangedPackDoesNotRewriteIt() {
        val pack = packs.createPack("My verses", UserPack.colors.first())
        val revision = UserPackStore.revision
        packs.updatePack(pack.id, pack.name, pack.color)
        assertEquals(revision, UserPackStore.revision)
    }

    @Test
    fun importCommitsOnceAndOnlyCarriesSchedulesWhenChosen() {
        val now = Date.fromTimeIntervalSince1970(1_800_000_000.0)
        val schedule = AnkiCardSchedule(AnkiCardSchedule.Kind.Review, false, 37.0, 2.35, now, 6, 1, now)
        val candidate = AnkiVerseCandidate(BibleReference.parse("Jude 3")!!, "Test a verse", "", "NASB95", schedule)
        val deck = AnkiImportPlan.Deck("OYO", listOf(candidate))
        val plan = AnkiImportPlan(listOf(deck, deck, deck), emptyList(), emptyList())
        packs.createPack("OYO", UserPack.colors.first())
        val names = packs.availableNames(listOf("OYO", "oyo", "OYO"))
        assertEquals(listOf("OYO 2", "oyo 3", "OYO 4"), names)
        val revision = UserPackStore.revision
        val summary = AnkiImporter.apply(plan, listOf(
            AnkiImporter.DeckChoice(true, names[0], keepSchedule = false),
            AnkiImporter.DeckChoice(true, names[1]),
            AnkiImporter.DeckChoice(false, names[2]),
        ), includeMatches = false, now = now)
        assertEquals(AnkiImportSummary(2, 2, 1, 0), summary)
        assertEquals(revision + 1, UserPackStore.revision)
        assertEquals(listOf("OYO", "OYO 2", "oyo 3"), packs.userPacks.map { it.name })
        val first = packs.userPacks[1].verses.single()
        val second = packs.userPacks[2].verses.single()
        assertNull(SRSStore.shared.states[first.id])
        assertEquals(37.0, SRSStore.shared.states.getValue(second.id).interval, 0.001)
        installModel(store = store)
        assertEquals(second, packs.userPacks[2].verses.single())
        assertTrue(second.id in SRSStore.shared.states)
    }

    @Test
    fun savesTheSameJsonShapeAsSwift() {
        val pack = packs.createPack("Romans", UserPack.colors[1])
        packs.addVerse(UserVerse("u1", "Grace", "For it is by grace", "Ephesians", "2:8", null), pack.id)
        val saved = Json.parseToJsonElement(store.getString("userPacks.v1")!!).jsonArray
        val first = saved.single().jsonObject
        assertEquals(setOf("id", "name", "color", "verses"), first.keys)
        assertEquals(setOf("id", "title", "text", "book", "reference"), first.getValue("verses").jsonArray.single().jsonObject.keys)

        installModel(store = store)
        assertEquals(listOf("Romans"), UserPackStore.packs.map { it.name })
        assertTrue(BibleVersion.niv84.packs.last().isUserMade)
        assertEquals("u1", UserPackStore.packs.single().verses.single().srsKey)
    }

    @Test
    fun namesStayClearOfBundledPacksAndEachOther() {
        assertEquals("OYO", packs.availableName("  "))
        assertEquals("tms 60 2", packs.availableName("tms 60"))
        assertEquals("Favourites 2", packs.availableName("Favourites"))
        val first = packs.createPack("OYO", UserPack.colors[0])
        assertEquals("oyo 2", packs.createPack("oyo", UserPack.colors[0]).name)
        assertEquals("OYO", packs.availableName("OYO", excluding = first.id))
    }

    @Test
    fun renamingCarriesOrderHiddenInactiveAndPosition() {
        val pack = packs.createPack("Mine", UserPack.colors[0])
        PackPreferencesStore.shared.move(PackPreferencesStore.shared.arranged(BibleVersion.niv84.packs), setOf(0), 2)
        PackPreferencesStore.shared.setHidden("Mine", true)
        SRSStore.shared.setActive("Mine", false)
        val verse = UserVerse("u2", "", "Text", "John", "1:1")
        packs.addVerse(verse, pack.id)
        PackPositions.save(UserPackStore.packs.single().verses.single(), "Mine")

        packs.updatePack(pack.id, "Yours", UserPack.colors[2])

        assertTrue("Yours" in PackPreferencesStore.shared.order && "Mine" !in PackPreferencesStore.shared.order)
        assertTrue(PackPreferencesStore.shared.isHidden("Yours"))
        assertFalse(PackPreferencesStore.shared.isHidden("Mine"))
        assertFalse(SRSStore.shared.isActive("Yours"))
        assertTrue(SRSStore.shared.isActive("Mine"))
        assertEquals(0, PackPositions.startIndex(UserPackStore.packs.single(), null))
        assertEquals(UserPack.colors[2], packs.pack(pack.id)?.color)
    }

    @Test
    fun deletingCardsForgetsOnlyTheirOwnHistoryEvenWithIdenticalReferences() {
        val original = packsNIV84.first().verses.first()
        val a = UserVerse(UserVerse.newID(), "", "Text", original.book, original.reference)
        val b = a.copy(id = UserVerse.newID())
        val pack = packs.createPack("Test", UserPack.colors.first(), listOf(a, b))
        val srs = SRSStore.shared
        val cards = pack.pack.verses + original
        for (card in cards) srs.grade(card, SRSGrade.good, alreadyKnew = true)
        srs.recordPractice(cards.associate { it.srsKey to Date.now() })

        packs.deleteVerses(setOf(a.id, original.srsKey), pack.id)
        assertNull(srs.states[a.id])
        assertNull(srs.lastPractised[a.id])
        assertTrue(b.id in srs.states && b.id in srs.lastPractised)
        assertTrue(original.srsKey in srs.states && original.srsKey in srs.lastPractised)
        assertTrue(srs.reviewedByDate.values.none { a.id in it })

        packs.deletePack(pack.id)
        val reloaded = SRSStore(ProgressStorage.shared)
        assertEquals(setOf(original.srsKey), reloaded.states.keys)
        assertEquals(setOf(original.srsKey), reloaded.lastPractised.keys)
        assertTrue(reloaded.reviewedByDate.values.none { b.id in it })
    }

    @Test
    fun movesVersesLikeSwiftUIOnMove() {
        val pack = packs.createPack("Order", UserPack.colors[0], listOf("a", "b", "c", "d").map {
            UserVerse(it, "", it, "John", "1:1")
        })
        packs.moveVerses(pack.id, setOf(0), 3)
        assertEquals(listOf("b", "c", "a", "d"), packs.pack(pack.id)?.verses?.map { it.id })
        packs.moveVerses(pack.id, setOf(3), 0)
        assertEquals(listOf("d", "b", "c", "a"), packs.pack(pack.id)?.verses?.map { it.id })
        packs.deleteVerses(setOf("b"), pack.id)
        assertEquals(listOf("d", "c", "a"), packs.pack(pack.id)?.verses?.map { it.id })
        packs.deletePack(pack.id)
        assertNull(packs.pack(pack.id))
    }

    @Test
    fun userPacksChangeTheCatalogueFingerprint() {
        val before = Catalogue.fingerprint(BibleVersion.niv84.packs)
        val pack = packs.createPack("Mine", UserPack.colors[0])
        packs.addVerse(UserVerse("u3", "", "Text", "John", "1:1"), pack.id)
        assertTrue(before != Catalogue.fingerprint(BibleVersion.niv84.packs))
    }

    @Test
    fun nivVersionIsLeftUnpinned() {
        val pack = UserPack("p", "P", "#000000", listOf(
            UserVerse("a", "", "x", "John", "1:1", "NIV"),
            UserVerse("b", "", "x", "John", "1:2", "ESV"),
        )).pack
        assertEquals(listOf(null, "ESV"), pack.verses.map { it.version })
        assertTrue(pack.verses.all { it.id >= 1_000_000 })
    }

    @Test
    fun ankiImportKeepsTheNewerScheduleAndMarksLearnt() {
        val now = Date.now()
        val key = packsNIV84.first().verses.first().srsKey
        val newer = SRSCardState(key, SRSPhase.review, 9.0, 2.5, 3, 0, 0, now, now)
        SRSStore.shared.importStates(listOf(newer))
        val older = newer.copy(interval = 40.0, lastReviewed = now.addingTimeInterval(-86_400.0))
        SRSStore.shared.importStates(listOf(older))
        assertEquals(9.0, SRSStore.shared.states.getValue(key).interval, 0.0)

        LearningStore.shared.markLearnt(setOf(key, ""))
        assertEquals(setOf(key), LearningStore.shared.learntKeys)
    }

    @Test
    fun sharedVersesGoToTheChosenPackOrOneNamedOYO() {
        fun draft(packID: String?, reference: String) =
            SharedVerseDraft(packID, if (packID == null) "OYO" else null, "", "Text", "John", reference, "NIV")

        packs.addShared(draft(null, "1:1"))
        val oyo = packs.userPacks.single()
        assertEquals("OYO", oyo.name)
        assertEquals(UserPack.colors[0], oyo.color)

        packs.addShared(draft(null, "1:2"))
        val romans = packs.createPack("Romans", UserPack.colors[1])
        packs.addShared(draft(romans.id, "8:28"))
        packs.addShared(draft("gone", "1:3"))

        assertEquals(listOf("1:1", "1:2", "1:3"), packs.pack(oyo.id)!!.verses.map { it.reference })
        assertEquals(listOf("8:28"), packs.pack(romans.id)!!.verses.map { it.reference })
        assertEquals(2, packs.userPacks.size)
    }
}
