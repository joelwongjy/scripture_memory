package joel.scripturememory.model

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

class TestSessionViewModelTests {

    private val v1 = verse(1, title = "One", text = "alpha beta")
    private val v2 = verse(2, title = "Two", text = "gamma")
    private val verses = listOf(v1, v2)
    private lateinit var clock: TestClock
    private lateinit var store: InMemoryStore

    @Before
    fun setUp() {
        clock = TestClock(Date.fromTimeIntervalSince1970(1_800_000_000.0))
        store = InMemoryStore()
        installModel(clock, store)
    }

    private fun setMode(mode: StudyMode) {
        AppDefaults.standard.putString(StudyMode.storageKey, mode.rawValue)
    }

    private fun session(kind: SessionKind = SessionKind.custom, deck: List<Verse> = verses) =
        TestSessionViewModel(deck, kind)

    private fun submit(m: TestSessionViewModel, title: String, verse: String): SubmitResult? {
        m.titleInput = title
        m.verseInput = verse
        return m.handleSubmit()
    }

    @Test
    fun onlyEntireVerseModeCountsMistakes() {
        val m = session()
        submit(m, "One", "alpha wrong")
        assertEquals(0, m.mistakes(1))
        m.retrySubmit()
        setMode(StudyMode.submit)
        submit(m, "One", "alpha wrong")
        assertEquals(1, m.mistakes(1))
    }

    @Test
    fun wrongLettersAndWordsCountAsMissesWithoutScoring() {
        val m = session()
        m.processFirstLetterInput("x")
        m.processFirstLetterInput("o")
        assertEquals(1, m.misses)
        m.processFullWordInput("delta ")
        assertEquals(2, m.misses)
        assertEquals(0, m.mistakes(1))
    }

    @Test
    fun mistakesStopAtFivePerVerse() {
        setMode(StudyMode.submit)
        val m = session()
        submit(m, "One", "alpha beta one two three four five six seven eight nine")
        assertEquals(5, m.mistakes(1))
        assertEquals(-5, m.sessionScore)
    }

    @Test
    fun submitCountsEveryWrongWordAndRemembersPerfectCards() {
        setMode(StudyMode.submit)
        val m = session()
        submit(m, "One", "alpha wrong extra")
        assertEquals(2, m.mistakes(1))
        assertTrue(1 !in m.completedVerseIds)

        m.retrySubmit()
        assertEquals(0, m.mistakes(1))

        submit(m, "One", "alpha beta")
        assertEquals(0, m.mistakes(1))
        assertTrue(1 in m.completedVerseIds)
        assertEquals(1, m.perfectCount)
    }

    @Test
    fun sessionIsCompleteOnlyWhenEveryCardIs() {
        setMode(StudyMode.submit)
        val m = session()
        assertFalse(m.isSessionComplete)
        submit(m, "One", "alpha beta")
        assertFalse(m.isSessionComplete)
        m.goForward()
        submit(m, "Two", "gamma")
        assertTrue(m.isSessionComplete)
        assertEquals(2, m.completedCount)
    }

    @Test
    fun anImperfectSubmissionCountsAsDoneButNotComplete() {
        setMode(StudyMode.submit)
        val m = session()
        submit(m, "One", "wrong")
        assertEquals(1, m.completedCount)
        assertEquals(0, m.perfectCount)
        assertFalse(m.isSessionComplete)
    }

    @Test
    fun anEmptySessionIsNeverComplete() {
        assertFalse(session(deck = emptyList()).isSessionComplete)
    }

    @Test
    fun titlelessCardStartsInTheVerseAndResetsThere() {
        val deck = listOf(verse(1, title = "", text = "alpha beta"))
        val m = session(deck = deck)
        assertEquals(CardSection.verse, m.activeSection)
        m.processFirstLetterInput("a")
        assertEquals(1, session(deck = deck).revealedCount(1, CardSection.verse))
        m.processFirstLetterInput("b")
        assertTrue(m.isCardComplete)
        m.resetAllProgress()
        assertEquals(CardSection.verse, m.activeSection)
        assertFalse(m.isCardComplete)
        setMode(StudyMode.submit)
        assertTrue(submit(m, "", "alpha beta")!!.isAllCorrect)
        m.retrySubmit()
        assertFalse(m.isCardComplete)
        assertEquals(CardSection.verse, m.activeSection)
    }

    @Test
    fun checkpointsFlushPartialWordsOnceAndNeverResurrectAFinishedSession() {
        val deck = listOf(verse(1, title = "", text = List(25) { "alpha" }.joinToString(" ")))
        val m = session(deck = deck)
        repeat(20) { m.processFirstLetterInput("a") }
        val key = "currentSessionProgress"
        assertEquals(3, store.stringWrites[key])
        m.flushProgress()
        m.flushProgress()
        assertEquals(4, store.stringWrites[key])
        assertEquals(20, session(deck = deck).revealedCount(1, CardSection.verse))
        m.processFirstLetterInput("a")
        m.finishProgress()
        m.flushProgress()
        assertNull(store.getString(key))
    }

    @Test
    fun entireVerseSubmissionAndRetryEachPersistOnce() {
        setMode(StudyMode.submit)
        val m = session()
        submit(m, "incorrect", "extra extra extra extra extra")
        assertEquals(5, m.mistakes(1))
        assertEquals(1, store.stringWrites["currentSessionProgress"])
        m.retrySubmit()
        assertEquals(2, store.stringWrites["currentSessionProgress"])
        assertEquals(0, session().mistakes(1))
    }

    @Test
    fun progressSurvivesLeavingAndComingBack() {
        val m = session()
        m.processFirstLetterInput("o")
        m.processFirstLetterInput("a")

        val back = session()
        assertEquals(1, back.revealedCount(1, CardSection.title))
        assertEquals(1, back.revealedCount(1, CardSection.verse))
        assertEquals(0, back.currentIndex)
        assertEquals(CardSection.verse, back.activeSection)
    }

    @Test
    fun restoreJumpsToTheFirstIncompleteCard() {
        val m = session()
        listOf("o", "a", "b").forEach { m.processFirstLetterInput(it) }
        assertEquals(1, session().currentIndex)
    }

    @Test
    fun restoreKeepsTheSavedIndexWhenEverythingIsDone() {
        val m = session()
        listOf("o", "a", "b").forEach { m.processFirstLetterInput(it) }
        m.goForward()
        listOf("t", "g").forEach { m.processFirstLetterInput(it) }
        assertEquals(1, session().currentIndex)
    }

    @Test
    fun aSavedIndexPastTheEndIsClamped() {
        store.putString(
            "currentSessionProgress",
            """{"currentIndex":9,"mistakeCounts":{},"titleRevealedCounts":{"1":1,"2":1},
            "verseRevealedCounts":{"1":2,"2":1},"completedVerseIds":[]}""",
        )
        assertEquals(1, session().currentIndex)
    }

    @Test
    fun slotsAreSeparateAndPracticeIsNeverSaved() {
        session(SessionKind.custom).processFirstLetterInput("o")
        assertNotNull(store.getString("currentSessionProgress"))
        assertNull(store.getString("srsSessionProgress"))
        assertEquals(0, session(SessionKind.srs).revealedCount(1, CardSection.title))

        val before = store.values.toMap()
        session(SessionKind.pack).processFirstLetterInput("o")
        assertEquals(before, store.values.filterKeys { it in before })
        assertEquals(0, session(SessionKind.pack).revealedCount(1, CardSection.title))
    }

    @Test
    fun hidingAndRevealingAgainDoesNotGradeOrCountTwice() {
        setMode(StudyMode.flashcards)
        val m = session(SessionKind.srs)
        m.toggleAnswer()
        assertTrue(m.answerIsVisible(v1.id))
        m.toggleAnswer()
        assertFalse(m.answerIsVisible(v1.id))
        assertTrue(m.isCardAnswered)
        assertNull(SRSStore.shared.state(v1))
        m.toggleAnswer()
        assertTrue(m.answerIsVisible(v1.id))
        assertEquals(setOf(v1.id), m.shownAnswers)
        assertNull(SRSStore.shared.state(v1))
    }

    @Test
    fun flashcardsResumeSeparatelyFromTypedAnswersAndResetOnRetry() {
        setMode(StudyMode.flashcards)
        val m = session()
        assertFalse(m.isCardAnswered)
        m.toggleAnswer()
        m.toggleAnswer()
        assertFalse(m.answerIsVisible(v1.id))
        assertTrue(m.isCardAnswered)
        assertEquals(1, m.completedCount)
        assertFalse(m.isSessionComplete)
        assertNull(m.submitResults[v1.id])
        assertTrue(m.titleRevealedCounts.isEmpty())
        assertTrue(m.verseRevealedCounts.isEmpty())
        val saved = Json.parseToJsonElement(store.getString("currentSessionProgress")!!).jsonObject
        assertEquals("[1]", saved["shownAnswers"].toString())

        setMode(StudyMode.firstLetter)
        assertFalse(session().isCardComplete)
        assertEquals(0, session().completedCount)
        setMode(StudyMode.flashcards)
        val resumed = session()
        assertEquals(1, resumed.currentIndex)
        assertFalse(resumed.isCardComplete)
        resumed.toggleAnswer()
        assertTrue(resumed.isSessionComplete)
        resumed.resetAllProgress()
        assertFalse(resumed.isSessionComplete)
        assertTrue(session().shownAnswers.isEmpty())
    }

    @Test
    fun startingOnCardSevenOnlyDatesTheCardsActuallyRevealed() {
        setMode(StudyMode.flashcards)
        val deck = (1..9).map { verse(it) }
        val srs = SRSStore.shared
        val previous = deck.first().srsKey to Date.now()
        srs.recordPractice(mapOf(previous))
        clock.advance(120.0)

        val practice = TestSession.practice(deck, 6, PracticeEntry.titleButton)!!
        val m = TestSessionViewModel(practice.verses, practice.kind, practice.startIndex)
        assertEquals(deck[6], m.currentVerse)
        m.flushProgress()
        assertEquals(mapOf(previous), srs.lastPractised)

        val seventh = deck[6].srsKey to Date.now()
        m.toggleAnswer()
        m.toggleAnswer()
        m.goBackward()
        m.goBackward()
        m.finishProgress()
        assertEquals(1, m.completedCount)
        assertEquals(mapOf(previous, seventh), srs.lastPractised)
        assertEquals("Last practised 2 minutes ago", srs.activity(deck.first())?.label)
        assertEquals("Last practised just now", srs.activity(deck[6])?.label)
        assertEquals(srs.lastPractised, SRSStore(ProgressStorage.shared).lastPractised)
        assertTrue(srs.states.isEmpty())
    }

    @Test
    fun practisingOnlyRecordsTheFirstCheckAndDoesNotReschedule() {
        setMode(StudyMode.flashcards)
        val srs = SRSStore.shared
        val m = session(SessionKind.pack)
        m.goForward()
        m.goBackward()
        m.flushProgress()
        assertNull(srs.activity(v1))
        m.toggleAnswer()
        clock.advance(120.0)
        m.toggleAnswer()
        m.toggleAnswer()
        assertNull(srs.activity(v1))
        m.finishProgress()
        assertEquals("Last practised 2 minutes ago", srs.activity(v1)?.label)
        assertNull(srs.state(v1))
        assertEquals(0, srs.newIntroducedToday())
        assertEquals(0, srs.reviewedToday())
        assertNull(srs.activity(v2))
        assertEquals(srs.lastPractised, SRSStore(ProgressStorage.shared).lastPractised)

        val review = session(SessionKind.srs)
        review.toggleAnswer()
        review.flushProgress()
        assertEquals("Last practised 2 minutes ago", srs.activity(v1)?.label)
        review.grade(SRSGrade.good)
        assertEquals("Last reviewed just now", srs.activity(v1)?.label)
        review.undoLastGrade()
        assertEquals("Last practised 2 minutes ago", srs.activity(v1)?.label)
        srs.resetAll()
        assertNull(SRSStore(ProgressStorage.shared).activity(v1))
    }

    @Test
    fun typedPracticeAndScoredQuizRecordAttemptsWithoutChangingTheDueDate() {
        val srs = SRSStore.shared
        val scheduled = srs.grade(v1, SRSGrade.easy)
        clock.advance(60.0)
        setMode(StudyMode.firstLetter)
        val m = session(SessionKind.pack)
        m.processFirstLetterInput("o")
        m.flushProgress()
        assertEquals("Last reviewed 1 minute ago", srs.activity(v1)?.label)
        m.processFirstLetterInput("a")
        m.processFirstLetterInput("b")
        m.flushProgress()
        assertEquals("Last practised just now", srs.activity(v1)?.label)
        assertEquals(scheduled, srs.state(v1))

        clock.advance(90.0)
        setMode(StudyMode.submit)
        val quiz = session()
        submit(quiz, "", "")
        quiz.flushProgress()
        assertEquals("Last practised 1 minute ago", srs.activity(v1)?.label)
        submit(quiz, "One", "alpha")
        quiz.resetAllProgress()
        assertEquals("Last practised just now", srs.activity(v1)?.label)
        assertEquals(scheduled, srs.state(v1))
    }

    @Test
    fun flashcardReviewCanGradeFromTheReferenceAndUndoWithoutRevealing() {
        setMode(StudyMode.flashcards)
        for (grade in SRSGrade.entries) {
            val m = session(SessionKind.srs, listOf(v1))
            m.grade(grade)
            assertFalse(m.answerIsVisible(v1.id))
            assertEquals(1, m.completedCount)
            assertTrue(m.isSessionComplete)
            assertEquals(mapOf(v1.id to grade), m.sessionGrades)
            assertNotNull(SRSStore.shared.state(v1))

            assertEquals(0, m.undoLastGrade())
            assertNull(SRSStore.shared.state(v1))
            assertFalse(m.answerIsVisible(v1.id))
            assertFalse(m.isSessionComplete)
            assertEquals(0, m.completedCount)
        }
    }

    @Test
    fun flashcardReviewWaitsForAGradeAndUndoRestoresTheSchedule() {
        setMode(StudyMode.flashcards)
        val m = session(SessionKind.srs)
        m.toggleAnswer()
        assertTrue(m.isCardComplete)
        assertNull(SRSStore.shared.state(v1))
        assertNull(m.suggestedGradeFor(v1))
        assertTrue(m.sessionGrades.isEmpty())
        assertFalse(session(SessionKind.srs).isCardComplete)
        m.grade(SRSGrade.good)
        assertNotNull(SRSStore.shared.state(v1))
        m.goForward()
        assertFalse(m.isCardAnswered)
        assertEquals(0, m.undoLastGrade())
        assertNull(SRSStore.shared.state(v1))
        m.goBackward()
        assertTrue(m.isCardAnswered)
        assertTrue(m.sessionGrades.isEmpty())
    }

    @Test
    fun savedJsonUsesTheIosFieldNames() {
        setMode(StudyMode.submit)
        val m = session()
        submit(m, "One", "alpha wrong")
        val saved = Json.parseToJsonElement(store.getString("currentSessionProgress")!!).jsonObject
        assertEquals(
            setOf(
                "currentIndex",
                "mistakeCounts",
                "titleRevealedCounts",
                "verseRevealedCounts",
                "completedVerseIds",
                "submitResultsSnapshot",
            ),
            saved.keys,
        )
    }

    @Test
    fun anEmptySnapshotIsLeftOutLikeIos() {
        session().saveProgress()
        val saved = Json.parseToJsonElement(store.getString("currentSessionProgress")!!).jsonObject
        assertFalse("submitResultsSnapshot" in saved)
    }

    @Test
    fun readsASessionSavedByIos() {
        setMode(StudyMode.submit)
        store.putString(
            "srsSessionProgress",
            """{"completedVerseIds":["1"],"currentIndex":0,"mistakeCounts":{"2":3},
            "submitResultsSnapshot":{"2":{"titleDiffs":[{"kind":"c","text":"Two"}],
            "verseDiffs":[{"correction":"gamma","kind":"w","text":"gama"}]}},
            "titleRevealedCounts":{},"verseRevealedCounts":{}}""",
        )
        val m = session(SessionKind.srs)
        assertEquals(3, m.mistakes(2))
        assertEquals("gamma", m.submitResults.getValue(2).verseDiffs[0].correction)
        assertTrue(m.submitResults.getValue(1).isAllCorrect)
    }

    @Test
    fun olderSavesRebuildAllGreenDiffsForPerfectCards() {
        setMode(StudyMode.submit)
        store.putString(
            "currentSessionProgress",
            """{"currentIndex":0,"mistakeCounts":{},"titleRevealedCounts":{},
            "verseRevealedCounts":{},"completedVerseIds":["1","99","x"]}""",
        )
        val m = session()
        assertEquals(setOf(1), m.submitResults.keys)
        assertEquals(listOf("alpha", "beta"), m.submitResults.getValue(1).verseDiffs.map { it.text })
        assertEquals(1, m.currentIndex)
    }

    @Test
    fun aCorruptSaveStartsFresh() {
        store.putString("currentSessionProgress", "{broken")
        assertEquals(0, session().currentIndex)
    }

    @Test
    fun clearingOnlyWipesThatKind() {
        session(SessionKind.custom).processFirstLetterInput("o")
        session(SessionKind.srs).processFirstLetterInput("o")
        TestSessionViewModel.clearPersistedProgress(SessionKind.custom)
        assertNull(store.getString("currentSessionProgress"))
        assertNotNull(store.getString("srsSessionProgress"))
        TestSessionViewModel.clearPersistedProgress(SessionKind.pack)
    }

    @Test
    fun savedCompletedCountReadsTheSlot() {
        assertEquals(0, TestSessionViewModel.savedCompletedCount(SessionKind.custom, verses))
        val m = session()
        listOf("o", "a", "b").forEach { m.processFirstLetterInput(it) }
        assertEquals(1, TestSessionViewModel.savedCompletedCount(SessionKind.custom, verses))
        assertEquals(0, TestSessionViewModel.savedCompletedCount(SessionKind.pack, verses))
    }

    @Test
    fun resetClearsEverythingAndSaves() {
        setMode(StudyMode.submit)
        val m = session()
        submit(m, "One", "wrong")
        m.goForward()
        m.titleInput = "left over"
        m.resetAllProgress()
        assertEquals(0, m.currentIndex)
        assertEquals(CardSection.title, m.activeSection)
        assertTrue(m.mistakeCounts.isEmpty())
        assertTrue(m.submitResults.isEmpty())
        assertEquals("", m.titleInput)
        assertEquals(0, session().mistakes(1))
    }

    @Test
    fun cardLabelUsesTheFooter() {
        assertEquals("Pack", session().cardLabel(v1))
    }

    @Test
    fun firstRatingSchedulesAndRecordsTheDay() {
        val m = session(SessionKind.srs)
        m.grade(SRSGrade.good)
        assertEquals(SRSGrade.good, m.sessionGrades[1])
        assertEquals(listOf(1), m.gradedOrder)
        assertEquals(1, SRSStore.shared.state(v1)!!.learningStep)
        assertEquals(1, SRSStore.shared.newIntroducedToday())
        assertTrue(StreakStore.shared.isTodayDone)
        assertEquals(false, m.unscheduledAtStart[1])
    }

    @Test
    fun reratingRecomputesFromThePreGradeStateAndUsesNoSecondSlot() {
        val m = session(SessionKind.srs)
        m.grade(SRSGrade.good)
        m.grade(SRSGrade.easy)
        val state = SRSStore.shared.state(v1)!!
        assertEquals(SRSPhase.review, state.phase)
        assertEquals(4.0, state.interval, 1e-9)
        assertEquals(1, SRSStore.shared.newIntroducedToday())
        assertEquals(listOf(1), m.gradedOrder)
    }

    @Test
    fun aLearntVerseWithNoScheduleIsGradedAsKnown() {
        LearningStore.shared.setProgress(v2, verses)
        val m = session(SessionKind.srs)
        m.grade(SRSGrade.good)
        assertEquals(7.5, SRSStore.shared.state(v1)!!.interval, 1e-9)
        assertEquals(0, SRSStore.shared.newIntroducedToday())
        assertEquals(true, m.unscheduledAtStart[1])
    }

    @Test
    fun undoOfANewCardRemovesItAndHandsTheSlotBack() {
        val m = session(SessionKind.srs)
        m.grade(SRSGrade.good)
        assertEquals(0, m.undoLastGrade())
        assertNull(SRSStore.shared.state(v1))
        assertEquals(0, SRSStore.shared.newIntroducedToday())
        assertTrue(m.sessionGrades.isEmpty())
        assertTrue(m.gradedOrder.isEmpty())
        assertTrue(m.preGradeStates.isEmpty())
        assertTrue(m.unscheduledAtStart.isEmpty())
    }

    @Test
    fun undoOfAKnownCardTakesNoSlotBack() {
        SRSStore.shared.grade(v2, SRSGrade.good)
        LearningStore.shared.setProgress(v2, verses)
        val m = session(SessionKind.srs)
        m.grade(SRSGrade.good)
        assertEquals(1, SRSStore.shared.reviewedToday())
        m.undoLastGrade()
        assertNull(SRSStore.shared.state(v1))
        assertEquals(1, SRSStore.shared.newIntroducedToday())
        assertEquals(0, SRSStore.shared.reviewedToday())
    }

    @Test
    fun undoOfAScheduledCardRestoresItsScheduleAndReviewSlot() {
        SRSStore.shared.grade(v1, SRSGrade.easy)
        val prior = SRSStore.shared.state(v1)
        val m = session(SessionKind.srs)
        m.grade(SRSGrade.good)
        assertEquals(1, SRSStore.shared.reviewedToday())
        m.undoLastGrade()
        assertEquals(prior, SRSStore.shared.state(v1))
        assertEquals(0, SRSStore.shared.reviewedToday())
    }

    @Test
    fun undoWalksBackThroughRatingsInOrder() {
        val m = session(SessionKind.srs)
        m.grade(SRSGrade.good)
        m.goForward()
        m.grade(SRSGrade.good)
        assertEquals(1, m.undoLastGrade())
        assertEquals(0, m.undoLastGrade())
        assertNull(m.undoLastGrade())
    }

    @Test
    fun goodOnTheCurrentVerseMovesTheCursorAndUndoPutsItBack() {
        val first = packsNIV84[0].verses[0]
        val second = packsNIV84[0].verses[1]
        val learning = LearningStore.shared
        val m = TestSessionViewModel(listOf(first, second), SessionKind.srs)

        m.grade(SRSGrade.good)
        assertTrue(learning.isLearnt(first))
        assertEquals(second.srsKey, learning.currentKey)
        assertTrue(first.id in m.autoLearntIds)

        m.undoLastGrade()
        assertFalse(learning.isLearnt(first))
        assertEquals(first.srsKey, learning.currentKey)
        assertTrue(m.autoLearntIds.isEmpty())
    }

    @Test
    fun hardDoesNotMoveTheCursor() {
        val first = packsNIV84[0].verses[0]
        val m = TestSessionViewModel(listOf(first), SessionKind.srs)
        m.grade(SRSGrade.hard)
        assertFalse(LearningStore.shared.isLearnt(first))
    }

    @Test
    fun reratingAfterTheCursorMovedStaysOnTheCapturedState() {
        val first = packsNIV84[0].verses[0]
        val m = TestSessionViewModel(listOf(first), SessionKind.srs)
        m.grade(SRSGrade.good)
        m.grade(SRSGrade.hard)
        val prior = SRSCardState.newCard(first.srsKey, clock.now())
        assertEquals(updateSRS(prior, SRSGrade.hard, clock.now()), SRSStore.shared.state(first))
    }

    @Test
    fun displayStateIsThePreGradeStateOnceRated() {
        val m = session(SessionKind.srs)
        assertEquals(SRSCardState.newCard(v1.srsKey, clock.now()), m.displayState(v1))
        m.grade(SRSGrade.good)
        clock.advance(100.0)
        assertEquals(m.preGradeStates[1], m.displayState(v1))
    }

    @Test
    fun displayStateForALearntVerseIsKnown() {
        LearningStore.shared.setProgress(v2, verses)
        val m = session(SessionKind.srs)
        assertEquals(SRSPhase.review, m.displayState(v1).phase)
    }

    @Test
    fun displayStateUsesTheStoredSchedule() {
        SRSStore.shared.grade(v1, SRSGrade.easy)
        assertEquals(SRSStore.shared.state(v1), session(SessionKind.srs).displayState(v1))
    }

    @Test
    fun suggestionsExistOnlyInEntireVerseMode() {
        val m = session(SessionKind.srs)
        assertNull(m.suggestedGradeFor(v1))

        setMode(StudyMode.submit)
        assertEquals(SRSGrade.again, m.suggestedGradeFor(v1))
        submit(m, "One", "alpha beta")
        assertEquals(SRSGrade.good, m.suggestedGradeFor(v1))
        m.notePeek(v1)
        assertEquals(SRSGrade.again, m.suggestedGradeFor(v1))
    }

    @Test
    fun aRatingWithNoCurrentCardDoesNothing() {
        val m = session(SessionKind.srs, emptyList())
        m.grade(SRSGrade.good)
        assertTrue(m.sessionGrades.isEmpty())
        assertNull(m.undoLastGrade())
    }

    @Test
    fun allCardsGradedNeedsEveryCard() {
        val m = session(SessionKind.srs)
        assertFalse(m.allCardsGraded)
        m.grade(SRSGrade.good)
        assertFalse(m.allCardsGraded)
        m.goForward()
        m.grade(SRSGrade.good)
        assertTrue(m.allCardsGraded)
    }

    @Test
    fun testPracticeHoldsTheWholePackAndOpensOnTheChosenCard() {
        val session = TestSession.practice(verses, 1, PracticeEntry.titleButton)!!
        assertEquals(verses, session.verses)
        assertEquals(1, session.startIndex)
        assertEquals(v2, TestSessionViewModel(session.verses, session.kind, session.startIndex).currentVerse)
    }

    @Test
    fun testPracticeSavesNoProgress() {
        val session = TestSession.practice(verses, 1, PracticeEntry.titleButton)!!
        TestSessionViewModel(session.verses, session.kind, session.startIndex).saveProgress()
        assertEquals(0, TestSessionViewModel(session.verses, session.kind).currentIndex)
    }
}
