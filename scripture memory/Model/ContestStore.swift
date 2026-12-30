import Foundation

@MainActor
final class ContestStore: ObservableObject {
    static let shared = ContestStore()

    static let defaultCount = 15

    private static let testKey = "contest.test.v1"
    private static let lastVerseKey = "contest.lastVerse.v1"

    private let defaults: UserDefaults

    @Published var test: ContestTest? {
        didSet {
            defaults.set(test.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.testKey)
        }
    }

    var lastVerse: String? {
        get { defaults.string(forKey: Self.lastVerseKey) }
        set { defaults.set(newValue, forKey: Self.lastVerseKey) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.data(forKey: Self.testKey)
            .flatMap { try? JSONDecoder().decode(ContestTest.self, from: $0) }
        test = saved?.keys.isEmpty == false ? saved : nil
    }

    static func verses(upTo key: String?, in packs: [Pack]) -> [Verse] {
        let all = packs.flatMap(\.verses)
        guard let last = all.firstIndex(where: { $0.srsKey == key }) else { return [] }
        return Array(all[...last])
    }

    func create(upTo last: Verse, in packs: [Pack], count: Int) {
        let verses = Self.verses(upTo: last.srsKey, in: packs)
        let picked = VerseDraw.pickSeparate(count, from: verses.map(\.passage)).map { verses[$0].srsKey }
        guard !picked.isEmpty else { return }
        let isWholePack = packs.contains { $0.verses.last?.srsKey == last.srsKey }
        lastVerse = last.srsKey
        test = ContestTest(upTo: isWholePack ? last.packName : VerseNumbering.code(for: last) ?? last.packName,
                           lastKey: last.srsKey, keys: picked)
    }
}

extension Verse {
    var identity: String { VersePlace.identity(book: book, reference: reference) }
    var passage: VersePassage { VersePassage(book: book, reference: reference) }
    var shortReference: String { "\(VersePlace.shortBook(book)) \(reference)" }
}
