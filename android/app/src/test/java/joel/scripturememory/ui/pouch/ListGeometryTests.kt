package joel.scripturememory.ui.pouch

import joel.scripturememory.model.PackListLayout
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ListGeometryTests {

    private fun geometry(count: Int, viewport: Int = 1000, caption: Int = 0) = ListGeometry(
        sceneWidth = 400,
        cardWidth = 400,
        cardHeight = 240,
        captionHeight = caption,
        spacing = 16,
        below = 0,
        viewport = viewport,
        count = count,
        layout = PackListLayout(400f, 16f),
        density = 1f,
    )

    @Test
    fun activityCaptionsChangeRowPitchButNotPaperSizeOrCentre() {
        val g = geometry(count = 60, caption = 22)
        assertEquals(240, g.cardHeight)
        assertEquals(278, g.pitch)
        assertEquals(136f, g.midY(0), 0f)
        assertEquals(60 * 278 + 16 - 1000, g.scrollAt(1.0))
        assertEquals(59, g.cardShown(g.scrollAt(1.0).toFloat(), fallback = 0))
        assertEquals(500f, g.midY(30), 0f)
    }

    @Test
    fun hideScrollControlsWhenThePackOrCurrentCardIsAlreadyInView() {
        assertEquals(false, geometry(count = 2).canScroll)
        val g = geometry(count = 60, caption = 22)
        assertEquals(true, g.canScroll)
        assertEquals(true, g.isFullyVisible(2, 0.0))
        assertEquals(false, g.isFullyVisible(3, 0.0))
        assertEquals(false, g.isFullyVisible(0, g.fraction(17)!!))
        assertEquals(true, g.isFullyVisible(59, 1.0))
    }

    @Test
    fun testScrubbingSpansTheWholeScroll() {
        val g = geometry(count = 60)
        val most = 60 * 256 + 16 - 1000
        assertEquals(0, g.scrollAt(0.0))
        assertEquals(most, g.scrollAt(1.0))
        assertEquals(most / 2, g.scrollAt(0.5))
    }

    @Test
    fun testScrubbingPastEitherEndStopsThere() {
        val g = geometry(count = 60)
        assertEquals(0, g.scrollAt(-0.5))
        assertEquals(g.scrollAt(1.0), g.scrollAt(2.0))
    }

    @Test
    fun testFractionReadsBackWhatScrubbingSet() {
        val g = geometry(count = 60)
        assertEquals(0.25, g.fraction(g.scrollAt(0.25))!!, 0.001)
    }

    @Test
    fun testAPackThatFitsHasNoFraction() {
        assertNull(geometry(count = 2).fraction(0))
    }

    @Test
    fun testTheTopOfTheListShowsTheFirstCard() {
        assertEquals(0, geometry(count = 60).cardShown(0f, fallback = 7))
    }

    @Test
    fun testAPackThatFitsKeepsTheCardItWasGiven() {
        assertEquals(1, geometry(count = 2).cardShown(0f, fallback = 1))
    }
}
