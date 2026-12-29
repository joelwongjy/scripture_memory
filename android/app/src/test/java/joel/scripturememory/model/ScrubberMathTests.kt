package joel.scripturememory.model

import org.junit.Assert.assertEquals
import org.junit.Test

class ScrubberMathTests {

    @Test
    fun testFractionEndpoints() {
        assertEquals(0.0, ScrubberMath.fraction(0, 10), 1e-9)
        assertEquals(1.0, ScrubberMath.fraction(9, 10), 1e-9)
    }

    @Test
    fun testFractionDegenerateCounts() {
        assertEquals(0.0, ScrubberMath.fraction(0, 1), 0.0)
        assertEquals(0.0, ScrubberMath.fraction(4, 0), 0.0)
    }

    @Test
    fun testFractionClampsIndex() {
        assertEquals(0.0, ScrubberMath.fraction(-3, 10), 0.0)
        assertEquals(1.0, ScrubberMath.fraction(99, 10), 0.0)
    }

    @Test
    fun testTrackTravel() {
        assertEquals(44.0, ScrubberMath.trackTravel(100.0, 40.0, 8.0), 0.0)
        assertEquals(0.0, ScrubberMath.trackTravel(30.0, 40.0, 8.0), 0.0)
    }

    @Test
    fun testThumbYFromFraction() {
        assertEquals(8.0, ScrubberMath.thumbY(0.0, 200.0, 8.0), 1e-9)
        assertEquals(208.0, ScrubberMath.thumbY(1.0, 200.0, 8.0), 1e-9)
        assertEquals(108.0, ScrubberMath.thumbY(0.5, 200.0, 8.0), 1e-9)
        assertEquals(8.0, ScrubberMath.thumbY(-1.0, 200.0, 8.0), 0.0)
        assertEquals(208.0, ScrubberMath.thumbY(2.0, 200.0, 8.0), 0.0)
    }

    @Test
    fun testFractionForDrag() {
        assertEquals(0.5, ScrubberMath.fractionForDrag(8.0, 100.0, 8.0, 200.0), 1e-9)
        assertEquals(0.0, ScrubberMath.fractionForDrag(8.0, -50.0, 8.0, 200.0), 0.0)
        assertEquals(1.0, ScrubberMath.fractionForDrag(8.0, 999.0, 8.0, 200.0), 0.0)
        assertEquals(0.0, ScrubberMath.fractionForDrag(8.0, 50.0, 8.0, 0.0), 0.0)
    }

    @Test
    fun testFractionReachesBothEnds() {
        val travel = 300.0
        val inset = 8.0
        assertEquals(inset, ScrubberMath.thumbY(0.0, travel, inset), 0.0)
        assertEquals(inset + travel, ScrubberMath.thumbY(1.0, travel, inset), 0.0)
    }

    @Test
    fun testFractionThumbYRoundTrip() {
        val rng = SplitMix64(0xF00DCAFEuL)
        repeat(5_000) {
            val f = rng.nextDouble()
            val travel = rng.nextInt(50, 401).toDouble()
            val inset = 8.0
            val y = ScrubberMath.thumbY(f, travel, inset)
            assertEquals(f, ScrubberMath.fractionForDrag(y, 0.0, inset, travel), 1e-9)
        }
    }
}
