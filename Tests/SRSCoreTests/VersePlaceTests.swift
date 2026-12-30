import XCTest
@testable import SRSCore

final class VersePlaceTests: XCTestCase {

    private static let file = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("shared/test-vectors/verse_place.json")

    private struct Reference: Codable { let book: String; let reference: String; let identity: String }
    private struct Group: Codable, Equatable { let name: String; let testament: String; let indices: [Int] }
    private struct Overlap: Codable { let book: String; let a: String; let b: String; let overlaps: Bool }
    private struct Vectors: Codable {
        let description: String; let references: [Reference]; let groups: [Group]; let overlaps: [Overlap]
    }

    private static let pairs = [
        ("1 Corinthians", "1:22-23", "1:23-24", true), ("Isaiah", "55:11", "55:10-11", true),
        ("John", "3:16", "3:16", true), ("John", "3:16", "3:17", false), ("John", "3:16", "4:16", false),
        ("Psalm", "119:9,11", "119:10", false), ("Psalm", "119:9, 11", "119:11", true),
        ("Nehemiah", "1:8a,9", "1:8", true), ("Hebrews", "11:36-38a", "11:38", true),
        ("Matthew", "5:48-6:2", "6:1", true), ("Matthew", "5:48-6:2", "6:3", false),
        ("Jude", "3", "3-4", true), ("Family Motto", "", "", true),
    ]

    private static let inputs = [
        ("Romans", "12:1"), ("John", "16:24"), ("John", "3:16"), ("Psalm", "119:105"), ("Psalms", "119:9,11"),
        ("Psalm", "119:9, 11"), ("1 John", "5:11-12"), ("Nehemiah", "1:8a,9"), ("Hebrews", "11:36-38a"),
        ("Malachi", "3:10"), ("Matthew", "4:19"), ("Family Motto", "1"), ("", ""), ("Jude", "3"), ("John", "3:16"),
    ]

    private var groups: [Group] {
        BookGroup.groups(Self.inputs.map { (book: $0.0, reference: $0.1) })
            .map { Group(name: $0.name, testament: $0.testament.rawValue, indices: $0.indices) }
    }

    func testVectors() throws {
        if ProcessInfo.processInfo.environment["REGENERATE_VECTORS"] == "1" {
            let vectors = Vectors(description: "BookGroup.groups over references, VersePlace.identity for each, and VersePassage.overlaps for pairs in one book.",
                                  references: Self.inputs.map {
                                      Reference(book: $0.0, reference: $0.1,
                                                identity: VersePlace.identity(book: $0.0, reference: $0.1))
                                  }, groups: groups,
                                  overlaps: Self.pairs.map { Overlap(book: $0.0, a: $0.1, b: $0.2, overlaps: $0.3) })
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try encoder.encode(vectors).write(to: Self.file)
        }
        let vectors = try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: Self.file))
        XCTAssertEqual(vectors.groups, groups)
        for r in vectors.references {
            XCTAssertEqual(r.identity, VersePlace.identity(book: r.book, reference: r.reference))
        }
    }

    func testOverlaps() throws {
        let vectors = try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: Self.file))
        XCTAssertFalse(vectors.overlaps.isEmpty)
        for pair in vectors.overlaps {
            let a = VersePassage(book: pair.book, reference: pair.a)
            let b = VersePassage(book: pair.book, reference: pair.b)
            XCTAssertEqual(a.overlaps(b), pair.overlaps, "\(pair)")
            XCTAssertEqual(b.overlaps(a), pair.overlaps, "\(pair)")
        }
        XCTAssertFalse(VersePassage(book: "John", reference: "3:16").overlaps(VersePassage(book: "1 John", reference: "3:16")))
    }

    func testContestNeverPicksOverlappingVerses() {
        let passages = [("1 Thessalonians", "5:17"), ("1 Thessalonians", "5:18"), ("1 Thessalonians", "5:17-18"),
                        ("Isaiah", "55:11"), ("Isaiah", "55:10-11"), ("John", "3:16"), ("John", "3:16")]
            .map { VersePassage(book: $0.0, reference: $0.1) }
        XCTAssertEqual(VersePassage.separateCount(passages), 3)
        for _ in 0..<200 {
            XCTAssertEqual(VerseDraw.pickSeparate(3, from: passages).count, 3)
            let picked = VerseDraw.pickSeparate(10, from: passages)
            for i in picked {
                for j in picked where i != j { XCTAssertFalse(passages[i].overlaps(passages[j])) }
            }
        }
        XCTAssertEqual(VersePassage.separateCount([]), 0)
        XCTAssertEqual(VerseDraw.pickSeparate(0, from: passages), [])
    }

    func testContestStartsAtTheVerseBeingLearnt() throws {
        struct Case: Decodable {
            let name: String; let shipped: [String]; let own: [String]
            let current: String?; let learnt: Set<String>; let expected: String?
        }
        struct Cases: Decodable { let cases: [Case] }
        let file = Self.file.deletingLastPathComponent().appendingPathComponent("contest_start.json")
        let cases = try JSONDecoder().decode(Cases.self, from: Data(contentsOf: file)).cases
        XCTAssertFalse(cases.isEmpty)
        for c in cases {
            XCTAssertEqual(ContestTest.startKey(shipped: c.shipped, own: c.own, current: c.current, learnt: c.learnt),
                           c.expected, c.name)
        }
    }

    func testContestSavedByAnEarlierVersionStillOpens() throws {
        let old = try JSONDecoder().decode(ContestTest.self, from: Data("""
            {"upTo":"DEP 2 and OYO","lastKey":"a","keys":["a"],"showsAnswers":true,"ownPacks":["1"]}
            """.utf8))
        XCTAssertEqual(old, ContestTest(upTo: "DEP 2 and OYO", lastKey: "a", keys: ["a"], showsAnswers: true))
    }

    func testBooksFollowTheBibleAndVersesFollowTheBook() {
        XCTAssertEqual(groups.map(\.name), ["Nehemiah", "Psalm", "Malachi", "Matthew", "John", "Romans", "Hebrews",
                                            "1 John", "Jude", "No reference", "Family Motto"])
        XCTAssertEqual(groups[1].indices, [4, 5, 3])
        XCTAssertEqual(groups[4].indices, [2, 14, 1])
        XCTAssertEqual(groups[2].testament, "Old Testament")
        XCTAssertEqual(groups[3].testament, "New Testament")
    }

    func testDrawNeverRepeatsAReference() {
        let identities = ["a", "b", "a", "c", "b", "d"]
        for _ in 0..<200 {
            let picked = VerseDraw.pick(10, from: identities).map { identities[$0] }
            XCTAssertEqual(picked.sorted(), ["a", "b", "c", "d"])
        }
    }

    func testDrawUsesUpFreshVersesFirst() {
        let identities = ["a", "b", "c", "d"]
        for _ in 0..<100 {
            XCTAssertEqual(Set(VerseDraw.pick(2, from: identities, avoiding: ["a", "b"]).map { identities[$0] }), ["c", "d"])
            let last = VerseDraw.pick(2, from: identities, avoiding: ["a", "b", "c"]).map { identities[$0] }
            XCTAssertEqual(last.first, "d")
            XCTAssertEqual(last.count, 2)
        }
        XCTAssertEqual(VerseDraw.pick(2, from: []), [])
    }

    func testSpanStaysInOrder() {
        func label(_ span: VerseSpan) -> String { span.label { "\($0 + 1)" } }
        var span = VerseSpan(count: 26)
        XCTAssertEqual(label(span), "All verses")
        span.start(at: 11)
        XCTAssertEqual(label(span), "From 12")
        XCTAssertEqual(span.size, 15)
        span.end(at: 19)
        XCTAssertEqual(label(span), "12 to 20")
        span.end(at: 9)
        XCTAssertEqual(label(span), "Up to 10")
        span.start(at: 9)
        XCTAssertEqual(label(span), "Only 10")
        span.start(at: 20)
        XCTAssertEqual(label(span), "From 21")
    }
}
