import Foundation

struct VersePlace: Hashable, Comparable {
    let book: Int
    let chapter: Int
    let verse: Int

    static let firstNewTestamentBook = 39

    init?(book: String, reference: String) {
        guard let found = BibleBooks.book(named: book),
              let index = BibleBooks.all.firstIndex(of: found) else { return nil }
        let numbers = reference.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        self.book = index
        chapter = numbers.first ?? 0
        verse = numbers.dropFirst().first ?? 0
    }

    static func < (a: VersePlace, b: VersePlace) -> Bool {
        (a.book, a.chapter, a.verse) < (b.book, b.chapter, b.verse)
    }

    static func shortBook(_ book: String) -> String {
        guard let short = BibleBooks.book(named: book)?.aliases.first, book.count - short.count > 3 else { return book }
        return short
    }

    static func identity(book: String, reference: String) -> String {
        let name = BibleBooks.book(named: book)?.usfm ?? book.lowercased()
        return "\(name) \(reference.filter { !$0.isWhitespace }.lowercased())"
    }
}

struct BookGroup: Equatable {
    let name: String
    let testament: Testament
    let indices: [Int]

    enum Testament: String, CaseIterable {
        case old = "Old Testament"
        case new = "New Testament"
        case other = "Other"
    }

    static func groups(_ references: [(book: String, reference: String)]) -> [BookGroup] {
        var placed: [Int: [(place: VersePlace, index: Int)]] = [:]
        var other: [String: [Int]] = [:]
        for (i, r) in references.enumerated() {
            if let place = VersePlace(book: r.book, reference: r.reference) {
                placed[place.book, default: []].append((place, i))
            } else {
                other[r.book, default: []].append(i)
            }
        }
        let known = placed.keys.sorted().map { book in
            BookGroup(name: BibleBooks.all[book].name,
                      testament: book < VersePlace.firstNewTestamentBook ? .old : .new,
                      indices: placed[book, default: []]
                          .sorted { ($0.place, $0.index) < ($1.place, $1.index) }
                          .map(\.index))
        }
        return known + other.keys.sorted().map {
            BookGroup(name: $0.isEmpty ? "No Reference" : $0, testament: .other, indices: other[$0] ?? [])
        }
    }
}

enum VerseDraw {
    static func pick<R: RandomNumberGenerator>(_ count: Int, from identities: [String],
                                               avoiding drawn: Set<String> = [],
                                               using random: inout R) -> [Int] {
        var seen = Set<String>()
        let order = identities.indices.shuffled(using: &random).filter { seen.insert(identities[$0]).inserted }
        let fresh = order.filter { !drawn.contains(identities[$0]) }
        let repeats = order.filter { drawn.contains(identities[$0]) }
        return Array((fresh + repeats).prefix(max(0, count)))
    }

    static func pick(_ count: Int, from identities: [String], avoiding drawn: Set<String> = []) -> [Int] {
        var random = SystemRandomNumberGenerator()
        return pick(count, from: identities, avoiding: drawn, using: &random)
    }
}

struct VerseSpan: Equatable {
    let count: Int
    private(set) var first = 0
    private(set) var last: Int

    init(count: Int) {
        self.count = count
        last = count - 1
    }

    var isWhole: Bool { first == 0 && last == count - 1 }
    var size: Int { last - first + 1 }

    mutating func start(at index: Int) {
        first = index
        if last < first { last = count - 1 }
    }

    mutating func end(at index: Int) {
        last = index
        if first > last { first = 0 }
    }

    func label(_ name: (Int) -> String) -> String {
        if isWhole { return "All verses" }
        if first == last { return "Only \(name(first))" }
        if last == count - 1 { return "From \(name(first))" }
        if first == 0 { return "Up to \(name(last))" }
        return "\(name(first)) to \(name(last))"
    }
}

struct ContestTest: Codable, Equatable {
    let upTo: String
    let lastKey: String
    let keys: [String]
    var showsAnswers = false
}
