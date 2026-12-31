import XCTest
@testable import SRSCore

final class StudyWindowTests: XCTestCase {

    func testLandscapeKeyboardDropsTheTitle() {
        XCTAssertTrue(StudyWindow.dropsTitle(height: 154, topInset: 82))
    }

    func testPortraitKeyboardKeepsTheTitle() {
        XCTAssertFalse(StudyWindow.dropsTitle(height: 308, topInset: 82))
    }

    func testDroppingTheTitleCannotChangeTheAnswer() {
        let barHeight: CGFloat = 58
        for height in stride(from: CGFloat(100), through: 500, by: 7) {
            let withTitle = StudyWindow.dropsTitle(height: height, topInset: 82)
            let withoutTitle = StudyWindow.dropsTitle(height: height + barHeight, topInset: 82 - barHeight)
            XCTAssertEqual(withTitle, withoutTitle)
        }
    }

    func testCardsGrowOnlyForLargerTextAndOnlyIntoTheRoomLeft() {
        XCTAssertEqual(StudyWindow.grownHeight(normal: 200, growth: 1, room: 500), 200)
        XCTAssertEqual(StudyWindow.grownHeight(normal: 200, growth: 0.85, room: 500), 200)
        XCTAssertEqual(StudyWindow.grownHeight(normal: 200, growth: 1.5, room: 500), 450)
        XCTAssertEqual(StudyWindow.grownHeight(normal: 200, growth: 2, room: 500), 500)
        XCTAssertEqual(StudyWindow.grownHeight(normal: 200, growth: 2, room: 150), 150)
    }

    func testPrintedTextGrowsWithTheAreaOfTheCard() {
        XCTAssertEqual(StudyWindow.printScale(height: 400, normal: 200, growth: 1), 1)
        XCTAssertEqual(StudyWindow.printScale(height: 200, normal: 200, growth: 2), 1)
        XCTAssertEqual(StudyWindow.printScale(height: 450, normal: 200, growth: 2), 1.5)
        XCTAssertEqual(StudyWindow.printScale(height: 800, normal: 200, growth: 1.2), 1.2)
    }

    func testTheLineBeingTypedStaysInView() {
        for room in [CGFloat(40), 72, 100, 180] {
            for line in 0...14 {
                let top = 20 + 20 * CGFloat(line)
                let offset = StudyWindow.pan(lineTop: top, lineBottom: top + 20, cardHeight: 340, room: room)
                XCTAssertTrue((0...(340 - room)).contains(offset))
                XCTAssertTrue(top >= offset && top + 20 <= offset + room, "line \(line), room \(room)")
            }
        }
    }

    func testOnlyVeryLargeTextOrAShortWindowMovesTheCard() {
        XCTAssertFalse(StudyWindow.pans(normal: 200, growth: 1, room: 150, isShort: false))
        XCTAssertTrue(StudyWindow.pans(normal: 200, growth: 1, room: 150, isShort: true))
        XCTAssertFalse(StudyWindow.pans(normal: 200, growth: 1.35, room: 210, isShort: false))
        XCTAssertTrue(StudyWindow.pans(normal: 200, growth: 2, room: 210, isShort: false))
        XCTAssertFalse(StudyWindow.pans(normal: 200, growth: 2, room: 400, isShort: false))
    }
}
