import Foundation

/// A verse the widget can render: decoded from the verse catalogue, or rebuilt
/// from the snapshot the app writes into the shared App Group. `packName` is
/// injected after decode, mirroring how the app builds its own `Verse`.
struct WidgetVerse: Decodable, Hashable, Identifiable {
    let title:     String
    let verse:     String
    let book:      String
    let reference: String
    var packName:  String = ""

    private enum CodingKeys: String, CodingKey { case title, verse, book, reference }

    /// Stable identity across the catalogue: pack + canonical reference.
    var id: String { "\(packName)|\(book) \(reference)" }

    /// Full human reference, e.g. "John 3:16".
    var fullReference: String { "\(book) \(reference)" }

    /// Deep link back into the app — open this verse in Read mode, in its pack.
    var deepLinkURL: URL? {
        var c = URLComponents()
        c.scheme = "scripturememory"
        c.host   = "read"
        c.queryItems = [
            URLQueryItem(name: "pack", value: packName),
            URLQueryItem(name: "book", value: book),
            URLQueryItem(name: "ref",  value: reference),
        ]
        return c.url
    }
}

private struct WidgetPack: Decodable {
    let name:   String
    let verses: [WidgetVerse]
}

/// The verse catalogue — the fallback when the app hasn't shared a current
/// learning verse yet.
///
/// Prefers the catalog the app downloaded into the shared App Group, and only
/// falls back to the copy bundled with the widget. Before this, the picker was
/// permanently on whatever shipped with the build, so a pack added or a verse
/// corrected in Supabase never appeared here even though the featured verse
/// (which comes through the App Group snapshot) updated fine.
enum VerseLibrary {

    /// Mirrors `VerseCatalog.Document` on the app side. Only the fields the
    /// widget needs are decoded; `schema` is required so a file written by an
    /// older app build is rejected rather than half-read.
    private struct SharedCatalog: Decodable {
        let schema: Int
        let catalogVersion: Int
        let editions: [String: [WidgetPack]]
    }

    private static let currentSchema = 4
    private static let bundledThrough = 45

    static let allVerses: [WidgetVerse] = shared() ?? bundled()

    private static func shared() -> [WidgetVerse]? {
        guard let url = FileManager.default
                .containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroup)?
                .appendingPathComponent("verseCatalog.json"),
              let data = try? Data(contentsOf: url),
              let doc  = try? JSONDecoder().decode(SharedCatalog.self, from: data),
              doc.schema == currentSchema, doc.catalogVersion > bundledThrough
        else { return nil }

        guard let packs = doc.editions["NIV84"] ?? doc.editions.values.first, !packs.isEmpty else { return nil }
        return flatten(selectedEdition(packs, niv11: doc.editions["NIV11"]))
    }

    /// Mirrors `BibleVersion.niv11PackNames` on the app side (separate target).
    private static let niv11PackNames: Set<String> = ["TMS 60"]

    private static func selectedEdition(_ base: [WidgetPack], niv11: @autoclosure () -> [WidgetPack]?) -> [WidgetPack] {
        guard UserDefaults(suiteName: SharedStore.appGroup)?.string(forKey: SharedStore.editionKey) == "NIV11",
              let newer = niv11() else { return base }
        return base.map { pack in
            guard niv11PackNames.contains(pack.name) else { return pack }
            return newer.first { $0.name == pack.name } ?? pack
        }
    }

    private static func bundled() -> [WidgetVerse] {
        func read(_ name: String) -> [WidgetPack]? {
            guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
                  let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONDecoder().decode([WidgetPack].self, from: data)
        }
        guard let base = read("verseData") else { return [] }
        return flatten(selectedEdition(base, niv11: read("verseDataNIV11")))
    }

    private static func flatten(_ packs: [WidgetPack]) -> [WidgetVerse] {
        packs.flatMap { pack in
            pack.verses.map { var v = $0; v.packName = pack.name; return v }
        }
    }
}

/// Reads the live snapshot the app writes into the shared App Group: current
/// learning verse + streak + cards due today (see `WidgetBridge` on the app side).
enum SharedStore {
    static let appGroup    = "group.joel.scripture-memory"
    static let snapshotKey = "widget.snapshot.v1"
    static let editionKey  = "widget.edition.v1"

    struct SharedVerse: Codable {
        var title, verse, book, reference, packName: String
    }
    struct WeekDay: Codable {
        var letter: String
        var done:   Bool
        var today:  Bool
    }
    struct Snapshot: Codable {
        var verse:    SharedVerse?
        var isPinned: Bool = false
        var streak:   Int
        var dueToday: Int
        var learned:  Int
        var week:     [WeekDay]
        /// Missing from a snapshot written before the app sent days ahead.
        var upcoming: [Day]?

        /// The snapshot as it stands on `date`: the last midnight reached, or as sent.
        func on(_ date: Date) -> Snapshot {
            guard let day = upcoming?.last(where: { $0.start <= date }) else { return self }
            var s = self
            s.streak   = day.streak
            s.dueToday = day.dueToday
            s.week     = day.week
            return s
        }
    }
    struct Day: Codable {
        var start:    Date
        var streak:   Int
        var dueToday: Int
        var week:     [WeekDay]
    }

    /// Now, then each midnight the app sent numbers for: when the widget must redraw.
    static func entryDates(now: Date = Date()) -> [Date] {
        [now] + (snapshot()?.upcoming ?? []).map(\.start).filter { $0 > now }
    }

    static func snapshot() -> Snapshot? {
        guard let data = UserDefaults(suiteName: appGroup)?.data(forKey: snapshotKey),
              let s = try? JSONDecoder().decode(Snapshot.self, from: data) else { return nil }
        return s
    }

}

extension SharedStore.Snapshot {
    /// The verse the app is featuring: the pinned one, or the current learning
    /// verse (`isPinned` says which).
    var featuredVerse: WidgetVerse? {
        guard let s = verse else { return nil }
        var v = WidgetVerse(title: s.title, verse: s.verse, book: s.book, reference: s.reference)
        v.packName = s.packName
        return v
    }
}
