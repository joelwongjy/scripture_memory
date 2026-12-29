import XCTest
@testable import SRSCore

/// Two devices that last agreed on `base`, each then saving on its own.
final class OwnPackDocumentTests: XCTestCase {

    private let start = Date(timeIntervalSince1970: 1_700_000_000)

    private func verse(_ id: String, text: String = "text") -> UserVerse {
        UserVerse(id: id, title: "", text: text, book: "John", reference: "3:16", version: nil)
    }

    private func pack(_ id: String, _ verses: [String], name: String? = nil) -> UserPack {
        UserPack(id: id, name: name ?? id, color: "#000000", verses: verses.map { verse($0) })
    }

    private func state(_ key: String, reviewed: TimeInterval) -> SRSCardState {
        var s = SRSCardState.newCard(key: key, now: start)
        s.lastReviewed = start.addingTimeInterval(reviewed)
        return s
    }

    private func document(_ saved: TimeInterval, _ packs: [UserPack], states: [SRSCardState] = [],
                          removed: Set<String> = []) -> OwnPackDocument {
        OwnPackDocument(savedAt: start.addingTimeInterval(saved), packs: packs,
                        states: Dictionary(uniqueKeysWithValues: states.map { ($0.key, $0) }),
                        removedPackIDs: removed)
    }

    /// Merges both ways round, which must agree.
    private func merge(_ a: OwnPackDocument, _ b: OwnPackDocument, base: OwnPackDocument?,
                       file: StaticString = #filePath, line: UInt = #line) -> OwnPackDocument {
        let merged = OwnPackDocument.merge(a, b, base: base)
        XCTAssertTrue(merged.sameContent(as: .merge(b, a, base: base)), file: file, line: line)
        return merged
    }

    func testASharedVerseOnAStalePhoneKeepsTheOtherDevicesWork() {
        let base  = document(0, [pack("oyo", ["a"])], states: [state("a", reviewed: 0)])
        let pad   = document(10, [pack("oyo", ["a", "pad"]), pack("new", ["n"])],
                             states: [state("a", reviewed: 10), state("n", reviewed: 10)])
        let phone = document(20, [pack("oyo", ["a", "shared"])], states: [state("a", reviewed: 0)])
        let merged = merge(pad, phone, base: base)
        XCTAssertEqual(Set(merged.packs[0].verses.map(\.id)), ["a", "pad", "shared"])
        XCTAssertEqual(merged.packs.map(\.id), ["oyo", "new"])
        XCTAssertEqual(merged.states, pad.states)
    }

    func testOnlyOneSideChangedTakesThatSideWhateverTheClocksSay() {
        let base = document(5, [pack("p", ["a", "b"])], states: [state("a", reviewed: 3)])
        let edit = document(1, [pack("p", ["b"], name: "renamed")])
        XCTAssertEqual(merge(base, edit, base: base), edit)
    }

    func testDeletedVersesAndSchedulesStayDeleted() {
        let base  = document(0, [pack("p", ["a", "b"])], states: [state("a", reviewed: 0), state("b", reviewed: 0)])
        let left  = document(1, [pack("p", ["b"])], states: [state("b", reviewed: 0)])
        let right = document(2, [pack("p", ["a", "b", "c"])], states: base.states.values + [state("c", reviewed: 2)])
        let merged = merge(left, right, base: base)
        XCTAssertEqual(merged.packs[0].verses.map(\.id), ["b", "c"])
        XCTAssertEqual(Set(merged.states.keys), ["b", "c"])
    }

    func testRemovedPacksStayRemoved() {
        let base  = document(0, [pack("p", ["a"]), pack("q", ["b"])])
        let left  = document(1, [pack("q", ["b"])], removed: ["p"])
        let right = document(2, [pack("p", ["a", "x"]), pack("q", ["b"])])
        XCTAssertEqual(merge(left, right, base: base).packs.map(\.id), ["q"])
    }

    func testBothEditedTheSameThing() {
        let base  = document(0, [pack("p", ["a"])], states: [state("a", reviewed: 0)])
        var left  = document(1, [pack("p", ["a"], name: "left")], states: [state("a", reviewed: 9)])
        let right = document(2, [pack("p", ["a"], name: "right")], states: [state("a", reviewed: 5)])
        left.packs[0].verses[0].text = "left"
        let merged = merge(left, right, base: base)
        XCTAssertEqual(merged.packs[0].name, "right")               // later save
        XCTAssertEqual(merged.packs[0].verses[0].text, "left")      // only the left changed it
        XCTAssertEqual(merged.states["a"], state("a", reviewed: 9)) // later review
    }

    func testAnUndoneReviewStaysUndone() {
        let base  = document(0, [pack("p", ["a", "b"])], states: [state("a", reviewed: 5), state("b", reviewed: 0)])
        let undo  = document(1, base.packs, states: [state("a", reviewed: 1), state("b", reviewed: 0)])
        let other = document(2, base.packs, states: [state("a", reviewed: 5), state("b", reviewed: 7)])
        XCTAssertEqual(merge(undo, other, base: base).states,
                       ["a": state("a", reviewed: 1), "b": state("b", reviewed: 7)])
    }

    func testWithoutABaseNothingIsDropped() {
        let left  = document(1, [pack("p", ["a", "l"])], states: [state("l", reviewed: 1)])
        let right = document(2, [pack("p", ["a", "r"]), pack("q", ["b"])], states: [state("r", reviewed: 2)])
        let merged = merge(left, right, base: nil)
        XCTAssertEqual(Set(merged.packs[0].verses.map(\.id)), ["a", "l", "r"])
        XCTAssertEqual(merged.packs.map(\.id), ["p", "q"])
        XCTAssertEqual(Set(merged.states.keys), ["l", "r"])
    }

    /// iCloud reports a conflict after both devices wrote their own copy, so each has
    /// already recorded its own as agreed.
    func testAConflictKeepsBothDevicesWork() {
        let pad   = document(10, [pack("p", ["a", "pad"]), pack("new", ["n"])], states: [state("n", reviewed: 10)])
        let phone = document(20, [pack("p", ["a", "shared"])], states: [state("a", reviewed: 20)])
        let conflict = merge(pad, phone, base: nil)
        for device in [pad, phone] {
            let settled = merge(device, conflict, base: device)
            XCTAssertEqual(Set(settled.packs[0].verses.map(\.id)), ["a", "pad", "shared"])
            XCTAssertEqual(settled.packs.map(\.id), ["p", "new"])
            XCTAssertEqual(Set(settled.states.keys), ["a", "n"])
        }
    }
}
