import XCTest
@testable import SRSCore

final class PackListLayoutTests: XCTestCase {

    func testPhonesKeepOneFullWidthColumn() {
        let layout = PackListLayout(width: 408, spacing: 16)
        XCTAssertEqual(layout.columns, 1)
        XCTAssertEqual(layout.cardWidth, 408)
        XCTAssertEqual(layout.centerOffset(ofCard: 5), 0)
    }

    func testWiderWindowsSplitIntoColumnsThatFillTheWidth() {
        let duoOpen = PackListLayout(width: 637, spacing: 16)
        XCTAssertEqual(duoOpen.columns, 2)
        XCTAssertEqual(duoOpen.cardWidth, 310.5)

        let tablet = PackListLayout(width: 1000, spacing: 16)
        XCTAssertEqual(tablet.columns, 3)
        XCTAssertEqual(CGFloat(tablet.columns) * tablet.cardWidth + 2 * tablet.spacing, 1000)
    }

    func testColumnBoundaries() {
        XCTAssertEqual(PackListLayout.columns(forWidth: 539), 1)
        XCTAssertEqual(PackListLayout.columns(forWidth: 540), 2)
        XCTAssertEqual(PackListLayout.columns(forWidth: 959), 2)
        XCTAssertEqual(PackListLayout.columns(forWidth: 960), 3)
    }

    func testRowsAndColumnsOfCards() {
        let layout = PackListLayout(width: 637, spacing: 16)
        XCTAssertEqual(layout.row(of: 5), 2)
        XCTAssertEqual(layout.column(of: 5), 1)
        XCTAssertEqual(layout.firstCard(inRow: 2), 4)
        XCTAssertEqual(layout.rows(forCount: 5), 3)
        XCTAssertEqual(layout.rows(forCount: 6), 3)
    }

    func testOffsetsReachCardsBeforeTheFirst() {
        let layout = PackListLayout(width: 637, spacing: 16)
        XCTAssertEqual(layout.row(of: -1), -1)
        XCTAssertEqual(layout.column(of: -1), 1)
        XCTAssertEqual(layout.row(of: -2), -1)
        XCTAssertEqual(layout.column(of: -2), 0)
        XCTAssertEqual(layout.row(of: -3), -2)
    }

    func testOffsetBetweenCardsFollowsTheGrid() {
        let layout = PackListLayout(width: 637, spacing: 16)
        let next = layout.offset(from: 2, by: 1)
        XCTAssertEqual(next.columns, 1)
        XCTAssertEqual(next.rows, 0)
        let wrapped = layout.offset(from: 3, by: 1)
        XCTAssertEqual(wrapped.columns, -1)
        XCTAssertEqual(wrapped.rows, 1)
        let previous = layout.offset(from: 2, by: -1)
        XCTAssertEqual(previous.columns, 1)
        XCTAssertEqual(previous.rows, -1)
    }

    func testOneColumnOffsetsMatchTheOldStraightList() {
        let layout = PackListLayout(width: 408, spacing: 16)
        for distance in -3...3 {
            let offset = layout.offset(from: 4, by: distance)
            XCTAssertEqual(offset.columns, 0)
            XCTAssertEqual(offset.rows, distance)
        }
    }

    func testThePouchHoldsCardsTheSizeOfTheColumns() {
        let duoOpen = PackListLayout(width: 637, spacing: 16)
        XCTAssertEqual(duoOpen.pouchWidthLimit! * PackListLayout.pouchCardShare, duoOpen.cardWidth, accuracy: 0.001)
        XCTAssertNil(PackListLayout(width: 408, spacing: 16).pouchWidthLimit)
    }

    func testALiftedCardGrowsOutOfAColumnWithoutFillingTheScreen() {
        let open = PackListLayout.liftedWidth(listWidth: 310, focalWidth: 425, area: CGSize(width: 669, height: 860),
                                              aspect: 1.62, margin: 16)
        XCTAssertEqual(open, 425)
    }

    func testALiftedCardKeepsThePhoneWidth() {
        let phone = PackListLayout.liftedWidth(listWidth: 450, focalWidth: 425, area: CGSize(width: 482, height: 800),
                                               aspect: 1.62, margin: 16)
        XCTAssertEqual(phone, 450)
    }

    func testALiftedCardFitsAShortWindow() {
        let short = PackListLayout.liftedWidth(listWidth: 269, focalWidth: 425, area: CGSize(width: 576, height: 200),
                                               aspect: 1.62, margin: 16)
        XCTAssertEqual(short, 168 * 1.62, accuracy: 0.001)
    }

    func testAFocalCardFollowsTheSystemTextSize() {
        XCTAssertEqual(PackListLayout.focalCardWidth(bodyTextSize: 17), 425, accuracy: 0.001)
        XCTAssertEqual(PackListLayout.focalCardWidth(bodyTextSize: 23), 575, accuracy: 0.001)
    }

    func testVerseTextCeilingNeverExceedsThePrintedReference() {
        XCTAssertEqual(PackListLayout.verseTextCeiling(cardWidth: 256, share: 0.04, readableSize: 24), 10.88, accuracy: 0.001)
        XCTAssertEqual(PackListLayout.verseTextCeiling(cardWidth: 360, share: 0.0425, readableSize: 24), 15.3, accuracy: 0.001)
        XCTAssertEqual(PackListLayout.verseTextCeiling(cardWidth: 300, share: 0.038, readableSize: 12), 12)
        XCTAssertEqual(PackListLayout.verseTextCeiling(cardWidth: 402, share: 0.038, readableSize: 12), 15.276, accuracy: 0.001)
    }

    func testHomeSitsSideBySideOnlyWhenWiderThanTall() {
        XCTAssertTrue(PackListLayout.homeIsSideBySide(contentWidth: 590, height: 466))
        XCTAssertFalse(PackListLayout.homeIsSideBySide(contentWidth: 637, height: 951))
        XCTAssertFalse(PackListLayout.homeIsSideBySide(contentWidth: 350, height: 300))
    }

    func testALiftedCardShrinksAsItIsDraggedAndStopsAtThreeQuarters() {
        XCTAssertEqual(PackListLayout.liftedScale(dragged: 0, cardWidth: 340), 1)
        XCTAssertEqual(PackListLayout.liftedScale(dragged: 170, cardWidth: 340), 0.875, accuracy: 0.001)
        XCTAssertEqual(PackListLayout.liftedScale(dragged: 5_000, cardWidth: 340), 0.75)
    }

    func testAFlickProjectsAboutHalfASecondAhead() {
        XCTAssertEqual(PackListLayout.flickProjectionSeconds, 0.499, accuracy: 0.001)
    }

    func testACardGoesBackPastAQuarterOfTheShorterSide() {
        let phone = CGSize(width: 390, height: 760)
        XCTAssertFalse(PackListLayout.putsCardBack(projected: 90, area: phone))
        XCTAssertTrue(PackListLayout.putsCardBack(projected: 110, area: phone))
    }

    func testSpringVelocityCountsOnlyMotionTowardTheTarget() {
        let start = CGPoint(x: 0, y: 0), end = CGPoint(x: 0, y: 200)
        XCTAssertEqual(PackListLayout.springVelocity(CGSize(width: 0, height: 400), from: start, to: end), 2, accuracy: 0.001)
        XCTAssertEqual(PackListLayout.springVelocity(CGSize(width: 0, height: -400), from: start, to: end), 0)
        XCTAssertEqual(PackListLayout.springVelocity(CGSize(width: 400, height: 0), from: start, to: end), 0, accuracy: 0.001)
        XCTAssertEqual(PackListLayout.springVelocity(CGSize(width: 0, height: 400), from: start, to: start), 0)
    }

    func testOneColumnCountsOneCard() {
        XCTAssertEqual(PackListLayout.positionLabel(card: 6, count: 26, columns: 1), "Card 7 of 26")
    }

    func testColumnsCountTheWholeRow() {
        XCTAssertEqual(PackListLayout.positionLabel(card: 6, count: 26, columns: 2), "Cards 7–8 of 26")
        XCTAssertEqual(PackListLayout.positionLabel(card: 7, count: 26, columns: 2), "Cards 7–8 of 26")
    }

    func testALastRowWithOneCardCountsOneCard() {
        XCTAssertEqual(PackListLayout.positionLabel(card: 24, count: 25, columns: 2), "Card 25 of 25")
    }

    func testATitleThatFitsStaysCentred() {
        let span = PackListLayout.titleSpan(barWidth: 360, leading: 44, trailing: 100, title: 100, gap: 8)
        XCTAssertEqual(span.x, 130)
        XCTAssertEqual(span.width, 100)
    }

    func testAWideTitleMovesAwayFromTheWiderButton() {
        let span = PackListLayout.titleSpan(barWidth: 360, leading: 44, trailing: 100, title: 150, gap: 8)
        XCTAssertEqual(span.x, 102)
        XCTAssertEqual(span.width, 150)
    }

    func testATitleTooWideForTheBarFillsTheRoomBetweenButtons() {
        let span = PackListLayout.titleSpan(barWidth: 360, leading: 44, trailing: 100, title: 300, gap: 8)
        XCTAssertEqual(span.x, 52)
        XCTAssertEqual(span.width, 200)
    }

    func testScrubbingToTheTopAnchorsTheFirstRow() {
        let target = PackListLayout.scrubTarget(fraction: 0, most: 1000, viewport: 600, cardHeight: 300,
                                                spacing: 16, rows: 20)
        XCTAssertEqual(target.row, 0)
        XCTAssertEqual(target.anchor ?? -1, 16.0 / 300, accuracy: 0.0001)
    }

    func testScrubbingPartWayAnchorsTheRowNearestTheMiddle() {
        let target = PackListLayout.scrubTarget(fraction: 1, most: 1000, viewport: 600, cardHeight: 300,
                                                spacing: 16, rows: 20)
        XCTAssertEqual(target.row, 4)
        XCTAssertEqual(target.anchor ?? -1, 280.0 / 300, accuracy: 0.0001)
    }

    func testACardTallerThanTheScreenScrubsByRow() {
        let target = PackListLayout.scrubTarget(fraction: 0.5, most: 1000, viewport: 200, cardHeight: 300,
                                                spacing: 16, rows: 20)
        XCTAssertNil(target.anchor)
    }

    func testCardCentresSitEitherSideOfTheMiddle() {
        let layout = PackListLayout(width: 637, spacing: 16)
        XCTAssertEqual(layout.centerOffset(ofCard: 0), -163.25)
        XCTAssertEqual(layout.centerOffset(ofCard: 1), 163.25)
    }
}
