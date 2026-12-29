import XCTest
@testable import SRSCore

final class VersePlaceTests: XCTestCase {

    private static let file = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("shared/test-vectors/verse_place.json")

    private struct Reference: Codable { let book: String; let reference: String; let identity: String }
    private struct Group: Codable, Equatable { let name: String; let testament: String; let indices: [Int] }
    private struct Vectors: Codable { let description: String; let references: [Reference]; let groups: [Group] }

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
            let vectors = Vectors(description: "BookGroup.groups over references, and VersePlace.identity for each.",
                                  references: Self.inputs.map {
                                      Reference(book: $0.0, reference: $0.1,
                                                identity: VersePlace.identity(book: $0.0, reference: $0.1))
                                  }, groups: groups)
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

    func testBooksFollowTheBibleAndVersesFollowTheBook() {
        XCTAssertEqual(groups.map(\.name), ["Nehemiah", "Psalm", "Malachi", "Matthew", "John", "Romans", "Hebrews",
                                            "1 John", "Jude", "No Reference", "Family Motto"])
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
