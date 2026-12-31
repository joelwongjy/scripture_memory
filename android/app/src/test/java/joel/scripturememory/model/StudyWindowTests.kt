package joel.scripturememory.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class StudyWindowTests {

    @Test
    fun testLandscapeKeyboardDropsTheTitle() {
        assertTrue(StudyWindow.dropsTitle(154f, 82f))
    }

    @Test
    fun testPortraitKeyboardKeepsTheTitle() {
        assertFalse(StudyWindow.dropsTitle(308f, 82f))
    }

    @Test
    fun testDroppingTheTitleCannotChangeTheAnswer() {
        val barHeight = 58f
        var height = 100f
        while (height <= 500f) {
            assertEquals(
                StudyWindow.dropsTitle(height, 82f),
                StudyWindow.dropsTitle(height + barHeight, 82f - barHeight),
            )
            height += 7f
        }
    }

    @Test
    fun cardsGrowOnlyForLargerTextAndOnlyIntoTheRoomLeft() {
        assertEquals(200f, StudyWindow.grownHeight(200f, 1f, 500f), 0f)
        assertEquals(200f, StudyWindow.grownHeight(200f, 0.85f, 500f), 0f)
        assertEquals(450f, StudyWindow.grownHeight(200f, 1.5f, 500f), 0f)
        assertEquals(500f, StudyWindow.grownHeight(200f, 2f, 500f), 0f)
        assertEquals(150f, StudyWindow.grownHeight(200f, 2f, 150f), 0f)
    }

    @Test
    fun printedTextGrowsWithTheAreaOfTheCard() {
        assertEquals(1f, StudyWindow.printScale(400f, 200f, 1f), 0f)
        assertEquals(1f, StudyWindow.printScale(200f, 200f, 2f), 0f)
        assertEquals(1.5f, StudyWindow.printScale(450f, 200f, 2f), 0f)
        assertEquals(1.2f, StudyWindow.printScale(800f, 200f, 1.2f), 0f)
    }

    @Test
    fun theLineBeingTypedStaysInView() {
        for (room in listOf(40f, 72f, 100f, 180f)) {
            for (line in 0..14) {
                val top = 20f + 20f * line
                val offset = StudyWindow.pan(top, top + 20f, 340f, room)
                assertTrue(offset in 0f..(340f - room))
                assertTrue("line $line, room $room", top >= offset && top + 20f <= offset + room)
            }
        }
    }

    @Test
    fun onlyVeryLargeTextOrAShortWindowMovesTheCard() {
        assertFalse(StudyWindow.pans(200f, 1f, 150f, false))
        assertTrue(StudyWindow.pans(200f, 1f, 150f, true))
        assertFalse(StudyWindow.pans(200f, 1.35f, 210f, false))
        assertTrue(StudyWindow.pans(200f, 2f, 210f, false))
        assertFalse(StudyWindow.pans(200f, 2f, 400f, false))
    }
}
