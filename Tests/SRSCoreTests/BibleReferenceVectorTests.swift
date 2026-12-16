import XCTest
import Foundation
@testable import SRSCore

final class BibleReferenceVectorTests: XCTestCase {

    private static let file = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("shared/test-vectors/bible_reference.json")

    private struct ReferenceCase: Codable, Equatable {
        let input: String
        let display: String?
        let usfm: String?
    }

    private struct PasteCase: Codable, Equatable {
        let input: String
        let reference: String?
        let version: String?
        let text: String
    }

    private struct ProblemCase: Codable, Equatable {
        let input: String
        let problem: String?
        let book: String?
        let suggestions: [String]
        let replaced: [String]
    }

    private struct Vectors: Codable {
        let description: String
        let references: [ReferenceCase]
        let pastes: [PasteCase]
        let problems: [ProblemCase]
    }

    private static let problemInputs = [
        "Eth 2:8-9", "Eth", "Et", "Eph 2:8-9", "Eph", "Jo", "Ephesians 7:1", "Rev 23:1", "Jude 3", "Mathew 6:33",
        "Phillipians 4:13", "Ephesains 2:8", "4 John 1:9", "Xyz 3:16", "3:16", "", "Romans", "Rom 8:28 extra",
        "1 Co", "Song of S", "Gen 51", "Psalm 151:1", "Jhon 3:16", "Revalation 3:20",
    ]

    private static let referenceInputs = [
        "John 3:16", "jn 3 16", "Rom 8:28-29", "1 Cor 13:4-7", "I John 1:9", "1jn1:9", "Psalms 119:9,11",
        "Ps 143:8, 10", "Jude 3", "Phil 4:6\u{2013}7", "john 3:16-4:2", "Genesis 1", "Hello 3:16", "Mt 6:33a",
        "Second Timothy 3:16-17", "Song 2:4", "Is 41:10", "Rev 22:21", "Rev 23:1", "Obadiah 1:3", "", "3:16",
        "2 Tim. 2:15", "Prov 3:5-6", "Eph 2:8,9", "1 Thess 5:16-18",
    ]

    private static let pasteInputs = [
        "“A short passage.” Jude 1:3 NASB1995 https://bible.com/bible/100/jud.1.3.NASB1995",
        "Colossians 2:8 NASB1995\nSee to it that no one",
        "Colossians 2:8 (NASB95) See to it that no one",
        "See to it that no one\nColossians 2:8 New American Standard Bible 1995 (NASB1995)",
        "Colossians 2:8 NASB2020\nSee to it that no one",
        "Do not be anxious about anything, but in every situation, by prayer and petition, with thanksgiving, present your requests to God.\u{201D}\n\nPhilippians 4:6 NIV",
        "\u{201C}The LORD is my shepherd, I lack nothing.\nPsalm 23:1 NIV",
        "Jesus answered, \u{201C}I am the way and the truth and the life. No one comes to the Father except through me.\u{201D}\nJohn 14:6 NIV",
        "\u{201C}For God so loved the world that he gave his one and only Son, that whoever believes in him shall not perish but have eternal life.\u{201D}\n\nJohn 3:16 NIV\nhttps://bible.com/bible/111/jhn.3.16.NIV",
        "16 For God so loved the world that he gave his one and only Son,[a] that whoever believes in him shall not perish but have eternal life. 17 For God did not send his Son into the world to condemn the world, but to save the world through him.\nJohn 3:16-17 New International Version (NIV)",
        "Romans 8:28 ESV\nAnd we know that for those who love God all things work together for good, for those who are called according to his purpose.",
        "Trust in the LORD with all your heart and lean not on your own understanding; Proverbs 3:5 (NIV)",
        "Philippians 4:13 - I can do all this through him who gives me strength.",
        "I can do all this through him who gives me strength.",
        "",
        "\u{201C}Rejoice always, pray continually, give thanks in all circumstances; for this is God\u{2019}s will for you in Christ Jesus.\u{201D} \u{202D}\u{202D}1 Thessalonians\u{202C} \u{202D}5\u{202C}:\u{202D}16\u{202C}-\u{202D}18\u{202C} \u{202D}NIV\u{202C}\u{202C}\nhttps://bible.com/bible/111/1th.5.16-18.NIV",
        "Romans 8:28 ESV\n[28] And we know that for those who love God all things work together for good, for those who are called according to his purpose.",
        "\u{201C}And we know that in all things God works for the good of those who love him, who have been called according to his purpose.\u{201D}\nRomans 8:28 NIV\nhttps://bible.com/bible/111/rom.8.28.NIV",
    ]

    private func referenceCase(_ input: String) -> ReferenceCase {
        let r = BibleReference.parse(input)
        return ReferenceCase(input: input, display: r?.display, usfm: r?.usfm)
    }

    private func problemCase(_ input: String) -> ProblemCase {
        switch BibleReference.problem(in: input) {
        case .unknownBook(let typed, let near):
            return ProblemCase(input: input, problem: "unknownBook", book: typed, suggestions: near.map(\.name),
                               replaced: near.map { BibleReference.replacingBook(in: input, with: $0) })
        case .noSuchChapter(let book):
            return ProblemCase(input: input, problem: "noSuchChapter", book: book.name, suggestions: [], replaced: [])
        case nil:
            return ProblemCase(input: input, problem: nil, book: nil, suggestions: [], replaced: [])
        }
    }

    private func pasteCase(_ input: String) -> PasteCase {
        let p = PastedVerse.parse(input)
        return PasteCase(input: input, reference: p.reference?.display, version: p.version, text: p.text)
    }

    func testVectors() throws {
        if ProcessInfo.processInfo.environment["REGENERATE_VECTORS"] == "1" {
            let vectors = Vectors(description: "BibleReference.parse, BibleReference.problem and PastedVerse.parse.",
                                  references: Self.referenceInputs.map(referenceCase),
                                  pastes: Self.pasteInputs.map(pasteCase),
                                  problems: Self.problemInputs.map(problemCase))
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try encoder.encode(vectors).write(to: Self.file)
        }
        let vectors = try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: Self.file))
        for c in vectors.references { XCTAssertEqual(c, referenceCase(c.input), c.input) }
        for c in vectors.pastes { XCTAssertEqual(c, pasteCase(c.input), c.input) }
        for c in vectors.problems { XCTAssertEqual(c, problemCase(c.input), c.input) }
    }

    func testShareIsOnlyFoundWhenThereIsSomethingToStrip() {
        XCTAssertEqual(PastedVerse.share(in: Self.pasteInputs.last!)?.reference?.display, "Romans 8:28")
        XCTAssertNil(PastedVerse.share(in: "I can do all this through him who gives me strength."))
        XCTAssertNil(PastedVerse.share(in: ""))
        let singleLine = PastedVerse.share(in: Self.pasteInputs[0])
        XCTAssertEqual(singleLine?.reference?.display, "Jude 1:3")
        XCTAssertEqual(singleLine?.version, "NASB95")
        XCTAssertEqual(singleLine?.text, "A short passage.")
        XCTAssertNil(PastedVerse.share(in: "https://bible.com/bible/100/jud.1.3.NASB1995"))
    }

    func testOwnPacksFromAnExportStayOwn() {
        let fields = ["Reference", "Title", "Verse", "Version"]
        let notes = [
            AnkiNote(deck: "Scripture Memory::DEP 2: Quiet Time", noteType: "Scripture Memory", fieldNames: fields,
                     fields: ["Hebrews 12:2", "Looking on the Lord", "Let us fix our eyes on Jesus.", "NIV84"], tags: [], cards: []),
            AnkiNote(deck: "Scripture Memory::Mine", noteType: "Scripture Memory", fieldNames: fields,
                     fields: ["Romans 8:28", "", "And we know that in all things God works for the good.", "ESV"], tags: [], cards: []),
        ]
        let cards = [
            AnkiVerseImport.BundledCard(uid: "heb", pack: "DEP 2: Quiet Time", book: "Hebrews", reference: "12:2",
                                        version: "NIV84", text: notes[0].fields[2], title: notes[0].fields[1]),
            AnkiVerseImport.BundledCard(uid: "rom", pack: "TMS 60", book: "Romans", reference: "8:28",
                                        version: "ESV", text: notes[1].fields[2], title: ""),
        ]
        let plan = AnkiVerseImport.plan(AnkiImport(notes: notes), bundled: cards)
        XCTAssertEqual(plan.matches.map(\.cardUid), ["heb"])
        XCTAssertEqual(plan.decks.map(\.name), ["Mine"])
        XCTAssertEqual(plan.decks.first?.verses.first?.version, "ESV")
    }

    func testAnkiKeepsDistinctTranslationsWordingAndPersonalTitles() {
        let fields = ["Reference", "Title", "Verse", "Version"]
        let text = "See to it that no one takes you captive."
        func note(_ version: String, text body: String = "See to it that no one takes you captive.",
                  title: String = "") -> AnkiNote {
            AnkiNote(deck: "Study", noteType: "Verse", fieldNames: fields,
                     fields: ["Colossians 2:8", title, body, version], tags: [], cards: [])
        }
        let cards = ["Other", "Study"].map {
            AnkiVerseImport.BundledCard(uid: $0, pack: $0, book: "Colossians", reference: "2:8",
                                        version: "NASB95", text: text, title: "Wisdom")
        }
        let notes = [note("NASB1995"), note("ESV"), note("ESV"), note("KJV"),
                     note("NASB95", text: "See to it that no one."), note("NASB95", title: "My title")]
        let plan = AnkiVerseImport.plan(AnkiImport(notes: notes), bundled: cards)
        XCTAssertEqual(plan.matches.map(\.cardUid), ["Study"])
        XCTAssertEqual(plan.decks.first?.verses.compactMap(\.version), ["ESV", "KJV", "NASB95", "NASB95"])
        XCTAssertEqual(plan.decks.first?.verses.last?.title, "My title")
    }

    func testNASBYearIsPreserved() {
        for code in ["NASB95", "NASB1995", "NASB (1995)", "New American Standard Bible 1995 (NASB1995)"] {
            XCTAssertEqual(PastedVerse.versionCode(code), "NASB95")
        }
        XCTAssertEqual(PastedVerse.versionCode("NASB2020"), "NASB")
    }

    func testSingleChapterBookTakesTheNumberAsVerse() {
        XCTAssertEqual(BibleReference.parse("Jude 3")?.display, "Jude 1:3")
    }

    func testAnkiPlanMatchesBundledVersesAndKeepsTheRest() {
        let review = AnkiCardSchedule(kind: .review, isSuspended: false, intervalDays: 37, ease: 2.35,
                                      due: Date(timeIntervalSince1970: 1_800_000_000), reps: 6, lapses: 1,
                                      lastReviewed: Date(timeIntervalSince1970: 1_796_800_000))
        let notes = [
            AnkiNote(deck: "Verses::OYO", noteType: "Basic", fieldNames: ["Front", "Back"],
                     fields: ["John 3:16", "For God so loved the world that he gave his one and only Son"],
                     tags: [], cards: [review]),
            AnkiNote(deck: "Verses::OYO", noteType: "Basic", fieldNames: ["Front", "Back"],
                     fields: ["Micah 6:8", "He has shown all you people what is good."],
                     tags: [], cards: []),
            AnkiNote(deck: "Verses::OYO", noteType: "Basic", fieldNames: ["Front", "Back"],
                     fields: ["What is grace?", "Undeserved favour"], tags: [], cards: []),
        ]
        let card = AnkiVerseImport.BundledCard(uid: "uid-john", pack: "TMS 60", book: "John", reference: "3:16",
                                               version: "NIV", text: notes[0].fields[1], title: "")
        let plan = AnkiVerseImport.plan(AnkiImport(notes: notes), bundled: [card])
        XCTAssertEqual(plan.matches.map(\.cardUid), ["uid-john"])
        XCTAssertEqual(plan.decks.map(\.name), ["OYO"])
        XCTAssertEqual(plan.decks.first?.verses.map(\.reference.display), ["Micah 6:8"])
        XCTAssertEqual(plan.skipped.count, 1)
        let state = AnkiVerseImport.state(for: review, key: "k", now: Date())
        XCTAssertEqual(state?.phase, .review)
        XCTAssertEqual(state?.interval, 37)
        XCTAssertEqual(state?.ease, 2.35)
        XCTAssertEqual(state?.lastReviewed, review.lastReviewed)
        let undated = AnkiCardSchedule(kind: .review, isSuspended: false, intervalDays: 37, ease: 2.35,
                                       due: review.due, reps: 6, lapses: 1, lastReviewed: nil)
        let now = Date()
        let imported = AnkiVerseImport.state(for: undated, key: "k", now: now)
        XCTAssertNil(imported?.lastReviewed)
        XCTAssertEqual(imported?.isUngraded, false)
        if let imported {
            let graded = updateSRS(state: imported, grade: .good, now: now)
            XCTAssertEqual(graded.lastReviewed, now)
            XCTAssertNil(graded.importedWithoutReviewDate)
            XCTAssertNil(SRSCardState.activity(reviewed: imported.lastReviewed, practised: nil, now: now))
            XCTAssertEqual(SRSCardState.activity(reviewed: graded.lastReviewed, practised: nil, now: now)?.label, "Last reviewed just now")
            XCTAssertEqual(SRSCardState.activity(reviewed: graded.lastReviewed, practised: nil, now: now.addingTimeInterval(60))?.label, "Last reviewed 1 minute ago")
            XCTAssertEqual(SRSCardState.activity(reviewed: graded.lastReviewed, practised: nil, now: now.addingTimeInterval(10_800))?.label, "Last reviewed 3 hours ago")
            XCTAssertEqual(SRSCardState.activity(reviewed: graded.lastReviewed, practised: nil, now: now.addingTimeInterval(12 * 86_400))?.label, "Last reviewed 12 days ago")
        }
    }

    func testMostRecentPracticeOrReviewWins() {
        let now = Date()
        let past = now.addingTimeInterval(-120)
        let future = now.addingTimeInterval(10)
        XCTAssertNil(SRSCardState.activity(reviewed: nil, practised: nil, now: now))
        XCTAssertNil(SRSCardState.activity(reviewed: future, practised: nil, now: now))
        XCTAssertEqual(SRSCardState.activity(reviewed: nil, practised: past, now: now)?.label, "Last practised 2 minutes ago")
        XCTAssertEqual(SRSCardState.activity(reviewed: future, practised: past, now: now)?.label, "Last practised 2 minutes ago")
        XCTAssertEqual(SRSCardState.activity(reviewed: past, practised: now, now: now)?.label, "Last practised just now")
        XCTAssertEqual(SRSCardState.activity(reviewed: now, practised: past, now: now)?.label, "Last reviewed just now")
        XCTAssertEqual(SRSCardState.activity(reviewed: now, practised: now, now: now)?.label, "Last reviewed just now")
    }

    func testBibleShareRemovesOnlyTheQuotationAroundTheWholeVerse() {
        let parsed = PastedVerse.share(in: "“For it is written: “The righteous will live by faith.””\nRomans 1:17 NIV")
        XCTAssertEqual(parsed?.text, #"For it is written: "The righteous will live by faith.""#)
        XCTAssertEqual(parsed?.reference?.display, "Romans 1:17")
        XCTAssertEqual(parsed?.version, "NIV")
        XCTAssertEqual(PastedVerse.parse("“He said, “Go,” and left.”").text, #"He said, "Go," and left."#)
        XCTAssertEqual(PastedVerse.parse("“Go,” he said, “in peace.”").text, #""Go," he said, "in peace.""#)
        XCTAssertEqual(PastedVerse.parse("He said, “Go.”").text, #"He said, "Go.""#)
    }

    func testAnkiPlanReadsVersionFieldsAndReferencesWithVersions() {
        let notes = [
            AnkiNote(deck: "Verses", noteType: "Bible Verse", fieldNames: ["Reference", "Text", "Version", "Notes"],
                     fields: ["Psalm 23:1", "The LORD is my shepherd, I lack nothing.", "NIV", "Shepherd"],
                     tags: [], cards: []),
            AnkiNote(deck: "Verses", noteType: "Basic (and reversed card)", fieldNames: ["Front", "Back"],
                     fields: ["I can do all this through him who gives me strength.", "Phil 4:13 (ESV)"],
                     tags: [], cards: []),
        ]
        let verses = AnkiVerseImport.plan(AnkiImport(notes: notes)).decks.flatMap(\.verses)
        XCTAssertEqual(verses.map(\.reference.display), ["Psalm 23:1", "Philippians 4:13"])
        XCTAssertEqual(verses.map(\.version), ["NIV", "ESV"])
        XCTAssertEqual(verses.map(\.title), ["Shepherd", ""])
        XCTAssertEqual(verses.last?.text, "I can do all this through him who gives me strength.")
    }
}
