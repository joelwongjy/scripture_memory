import XCTest
@testable import SRSCore

final class ScrubberMathTests: XCTestCase {

    func testFractionEndpoints() {
        XCTAssertEqual(ScrubberMath.fraction(index: 0, count: 10), 0.0, accuracy: 1e-9)
        XCTAssertEqual(ScrubberMath.fraction(index: 9, count: 10), 1.0, accuracy: 1e-9)
    }

    func testFractionDegenerateCounts() {
        XCTAssertEqual(ScrubberMath.fraction(index: 0, count: 1), 0.0)  // single item
        XCTAssertEqual(ScrubberMath.fraction(index: 4, count: 0), 0.0)  // empty
    }

    func testFractionClampsIndex() {
        XCTAssertEqual(ScrubberMath.fraction(index: -3, count: 10), 0.0)
        XCTAssertEqual(ScrubberMath.fraction(index: 99, count: 10), 1.0)
    }

    func testTrackTravel() {
        XCTAssertEqual(ScrubberMath.trackTravel(containerHeight: 100, thumbSize: 40, inset: 8), 44)
        XCTAssertEqual(ScrubberMath.trackTravel(containerHeight: 30, thumbSize: 40, inset: 8), 0) // never negative
    }

    // MARK: - Continuous fraction helpers (boundary-safe thumb)

    func testThumbYFromFraction() {
        XCTAssertEqual(ScrubberMath.thumbY(fraction: 0.0, travel: 200, inset: 8), 8, accuracy: 1e-9)
        XCTAssertEqual(ScrubberMath.thumbY(fraction: 1.0, travel: 200, inset: 8), 208, accuracy: 1e-9)
        XCTAssertEqual(ScrubberMath.thumbY(fraction: 0.5, travel: 200, inset: 8), 108, accuracy: 1e-9)
        XCTAssertEqual(ScrubberMath.thumbY(fraction: -1.0, travel: 200, inset: 8), 8)   // clamp
        XCTAssertEqual(ScrubberMath.thumbY(fraction: 2.0, travel: 200, inset: 8), 208)  // clamp
    }

    func testFractionForDrag() {
        XCTAssertEqual(ScrubberMath.fractionForDrag(startThumbY: 8, translationY: 100, inset: 8, travel: 200), 0.5, accuracy: 1e-9)
        XCTAssertEqual(ScrubberMath.fractionForDrag(startThumbY: 8, translationY: -50, inset: 8, travel: 200), 0.0)  // clamp top
        XCTAssertEqual(ScrubberMath.fractionForDrag(startThumbY: 8, translationY: 999, inset: 8, travel: 200), 1.0)  // clamp bottom
        XCTAssertEqual(ScrubberMath.fractionForDrag(startThumbY: 8, translationY: 50, inset: 8, travel: 0), 0.0)     // zero travel
    }

    /// The top (fraction 0) and bottom (fraction 1) must be exactly reachable —
    /// this is the boundary bug (thumb stuck one card from the top) as a guard.
    func testFractionReachesBothEnds() {
        let travel = 300.0, inset = 8.0
        XCTAssertEqual(ScrubberMath.thumbY(fraction: 0, travel: travel, inset: inset), inset)
        XCTAssertEqual(ScrubberMath.thumbY(fraction: 1, travel: travel, inset: inset), inset + travel)
    }

    func testFractionThumbYRoundTrip() {
        var rng = SplitMix64(seed: 0xF00D_CAFE)
        for _ in 0..<5_000 {
            let f = Double.random(in: 0...1, using: &rng)
            let travel = Double(Int.random(in: 50...400, using: &rng))
            let inset = 8.0
            let y = ScrubberMath.thumbY(fraction: f, travel: travel, inset: inset)
            let back = ScrubberMath.fractionForDrag(startThumbY: y, translationY: 0, inset: inset, travel: travel)
            XCTAssertEqual(back, f, accuracy: 1e-9)
        }
    }
}
