import Foundation

@MainActor
final class ContestStore: ObservableObject {
    static let shared = ContestStore()

    static let defaultCount = 15

    private static let testKey = "contest.test.v1"
    private static let lastVerseKey = "contest.lastVerse.v1"

    private static let leftOutKey = "contest.leftOutOwnPacks.v1"

    private let defaults: UserDefaults

    @Published var test: ContestTest? {
        didSet {
            defaults.set(test.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.testKey)
        }
    }

    @Published private(set) var leftOut: Set<String> {
        didSet { defaults.set(leftOut.sorted(), forKey: Self.leftOutKey) }
    }

    var lastVerse: String? {
        get { defaults.string(forKey: Self.lastVerseKey) }
        set { defaults.set(newValue, forKey: Self.lastVerseKey) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.data(forKey: Self.testKey)
            .flatMap { try? JSONDecoder().decode(ContestTest.self, from: $0) }
        leftOut = Set(defaults.stringArray(forKey: Self.leftOutKey) ?? [])
        test = saved?.keys.isEmpty == false ? saved : nil
    }

    static func verses(upTo key: String?, in packs: [Pack]) -> [Verse] {
        let all = packs.flatMap(\.verses)
        guard let last = all.firstIndex(where: { $0.srsKey == key }) else { return [] }
        return Array(all[...last])
    }

    static func learntSoFar(in packs: [Pack]) -> Verse? {
        let all = packs.flatMap(\.verses)
        let learning = LearningStore.shared
        if let current = learning.currentKey, let next = all.firstIndex(where: { $0.srsKey == current }), next > 0 {
            return all[next - 1]
        }
        return all.last(where: learning.isLearnt) ?? packs.first { $0.verses.count >= defaultCount }?.verses.last
    }

    static var ownPacks: [Pack] { UserPackStore.packs.filter { !testable($0).isEmpty } }

    static func testable(_ pack: Pack) -> [Verse] {
        pack.verses.filter { !$0.book.isEmpty && !$0.reference.isEmpty }
    }

    func includes(_ pack: Pack) -> Bool { !leftOut.contains(pack.userPackID ?? "") }

    func include(_ pack: Pack, _ isIncluded: Bool) {
        guard let id = pack.userPackID else { return }
        if isIncluded { leftOut.remove(id) } else { leftOut.insert(id) }
    }

    func create(upTo last: Verse, in packs: [Pack], adding own: [Pack], count: Int) {
        let verses = Self.verses(upTo: last.srsKey, in: packs) + own.flatMap(Self.testable)
        let picked = VerseDraw.pickSeparate(count, from: verses.map(\.passage)).map { verses[$0].srsKey }
        guard !picked.isEmpty else { return }
        let isWholePack = packs.contains { $0.verses.last?.srsKey == last.srsKey }
        lastVerse = last.srsKey
        let packName = last.packName.replacingOccurrences(of: " · ", with: ": ")
        let base = isWholePack ? packName : VerseNumbering.code(for: last) ?? packName
        let isEverything = last.srsKey == packs.last?.verses.last?.srsKey && own.count == Self.ownPacks.count
        test = ContestTest(upTo: isEverything ? "" : ContestTest.label(base, adding: own.map(\.name)),
                           lastKey: last.srsKey, keys: picked, ownPacks: own.compactMap(\.userPackID))
    }
}

extension Verse {
    var identity: String { VersePlace.identity(book: book, reference: reference) }
    var passage: VersePassage { VersePassage(book: book, reference: reference) }
    var shortReference: String { "\(VersePlace.shortBook(book)) \(reference)" }
}
