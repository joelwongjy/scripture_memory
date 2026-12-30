import XCTest
@testable import SRSCore

final class WordHintsTests: XCTestCase {

    private struct Faded: Decodable { let setting: String; let phase: String?; let interval: Double; let faded: Int }
    private struct Spoken: Decodable { let section: String; let words: [String]; let revealed: Int; let spoken: String }
    private struct Vectors: Decodable { let faded: [Faded]; let blanks: [String]; let spoken: [Spoken] }

    private func vectors() throws -> Vectors {
        let file = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("shared/test-vectors/word_hints.json")
        return try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: file))
    }

    func testVectors() throws {
        let vectors = try vectors()
        XCTAssertFalse(vectors.faded.isEmpty)
        for v in vectors.faded {
            let state = v.phase.flatMap(SRSPhase.init).map { phase -> SRSCardState in
                var state = SRSCardState.newCard(key: "a", now: Date())
                state.phase = phase
                state.interval = v.interval
                return state
            }
            XCTAssertEqual(WordHints(rawValue: v.setting)?.faded(state), v.faded, "\(v)")
        }
        XCTAssertEqual(vectors.blanks.count, WordHints.mostFaded + 1)
        for (faded, row) in vectors.blanks.enumerated() {
            XCTAssertEqual(row.indices.enumerated().map { WordHints.showsBlank(word: $0.offset, faded: faded) },
                           row.map { $0 == "1" })
        }
        for v in vectors.spoken {
            XCTAssertEqual(WordHints.spoken(section: v.section, words: v.words, revealed: v.revealed), v.spoken)
        }
    }

    func testNoticeOnlyOnceBlanksHaveGone() {
        XCTAssertNil(WordHints.notice(faded: 0))
        XCTAssertEqual(WordHints.notice(faded: 1), "You know this one better now, so there are fewer blanks.")
        XCTAssertEqual(WordHints.notice(faded: WordHints.mostFaded), "You know this one well now, so there are no blanks.")
    }

    func testForgettingAVerseBringsEveryBlankBack() {
        var state = SRSCardState.newCard(key: "a", now: Date())
        state.phase = .review
        state.interval = 60
        XCTAssertEqual(WordHints.fading.faded(state), WordHints.mostFaded)
        XCTAssertEqual(WordHints.fading.faded(updateSRS(state: state, grade: .again, now: Date())), 0)
    }

    func testHardModeCarriesOver() throws {
        let name = "WordHintsTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertEqual(WordHints.saved(defaults), .fading)
        defaults.set(true, forKey: WordHints.hardModeKey)
        XCTAssertEqual(WordHints.saved(defaults), .never)
        defaults.set(false, forKey: WordHints.hardModeKey)
        XCTAssertEqual(WordHints.saved(defaults), .always)
        defaults.set(WordHints.fading.rawValue, forKey: WordHints.storageKey)
        XCTAssertEqual(WordHints.saved(defaults), .fading)
    }
}
