import Foundation

struct DrawMemory: Codable {
    var packs: [String] = []
    var ranges: [String: [String]] = [:]

    private static let key = "draw.memory.v1"

    static func load() -> DrawMemory {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(DrawMemory.self, from: $0) }
            ?? DrawMemory()
    }

    func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }

    func span(of pack: Pack) -> VerseSpan {
        var span = VerseSpan(count: pack.verses.count)
        guard let ends = ranges[pack.name], ends.count == 2,
              let first = pack.verses.firstIndex(where: { $0.srsKey == ends[0] }),
              let last = pack.verses.firstIndex(where: { $0.srsKey == ends[1] }), first <= last else { return span }
        span.start(at: first)
        span.end(at: last)
        return span
    }

    mutating func remember(_ span: VerseSpan, of pack: Pack) {
        ranges[pack.name] = span.isWhole ? nil : [pack.verses[span.first].srsKey, pack.verses[span.last].srsKey]
    }
}
