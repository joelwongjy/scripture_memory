import Foundation

@MainActor
final class ContestStore: ObservableObject {
    static let shared = ContestStore()

    static let defaultCount = 15

    private static let testKey = "contest.test.v1"

    private let defaults: UserDefaults

    @Published var test: ContestTest? {
        didSet {
            defaults.set(test.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.testKey)
        }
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

    var upTo: String { test.map { Self.place(ofKey: $0.lastKey) ?? $0.upTo } ?? "" }

    private static func place(ofKey key: String) -> String? {
        let packs = BibleVersion.saved().bundledPacks + UserPackStore.packs
        return packs.lazy.flatMap(\.verses).first { $0.srsKey == key }.flatMap { VerseNumbering.place(of: $0, in: packs) }
    }

    static var packs: [Pack] {
        BibleVersion.saved().bundledPacks + UserPackStore.packs.compactMap { pack in
            let verses = pack.verses.filter { !$0.book.isEmpty && !$0.reference.isEmpty }
            guard !verses.isEmpty else { return nil }
            return Pack(name: pack.name, color: pack.color, accentText: pack.accentText,
                        verses: verses, userPackID: pack.userPackID)
        }
    }

    static func learningUpTo(in packs: [Pack]) -> Verse? {
        let all = packs.flatMap(\.verses)
        let learning = LearningStore.shared
        let key = ContestTest.startKey(shipped: packs.filter { !$0.isUserMade }.flatMap(\.verses).map(\.srsKey),
                                       own: packs.filter(\.isUserMade).flatMap(\.verses).map(\.srsKey),
                                       current: learning.currentKey, learnt: learning.learntKeys)
        return all.first { $0.srsKey == key }
    }

    func create(upTo last: Verse, in packs: [Pack], count: Int) {
        let verses = Self.verses(upTo: last.srsKey, in: packs)
        let picked = VerseDraw.pickSeparate(count, from: verses.map(\.passage)).map { verses[$0].srsKey }
        guard !picked.isEmpty else { return }
        test = ContestTest(upTo: Self.place(ofKey: last.srsKey) ?? "\(last.book) \(last.reference)",
                           lastKey: last.srsKey, keys: picked)
    }
}

extension Verse {
    var identity: String { VersePlace.identity(book: book, reference: reference) }
    var passage: VersePassage { VersePassage(book: book, reference: reference) }
    var shortReference: String { "\(VersePlace.shortBook(book)) \(reference)" }
}
