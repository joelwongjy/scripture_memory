import Foundation

/// Where the app's verses come from.
///
/// The bundled JSON is the floor: it's always present, always complete, and is
/// what a fresh install reads. On top of that sits an optional Supabase-hosted
/// catalog, so a typo or a missing verse can be corrected without shipping a
/// build through review.
///
/// **Updates land on the next launch, not mid-session.** Pack membership and
/// ordering are baked into things computed once and held for the life of the
/// process — printed card numbers (`VerseNumbering`), the search index, an
/// in-flight quiz's verse list, the learning cursor's position in the
/// catalogue. Swapping the catalogue underneath all of that while a session is
/// open would renumber cards mid-quiz for a payoff nobody is waiting on. So the
/// refresh writes to a cache file and stops; the next cold start picks it up.
enum VerseCatalog {

    // MARK: - Reading

    /// Packs for one edition, from the newest catalog available on disk.
    static func packs(edition: String, bundledFile: String) -> [Pack] {
        if let cached = cachedDocument, let packs = cached.editions[edition], !packs.isEmpty {
            return withPackNames(shipped(packs, edition: edition))
        }
        return withPackNames(shipped(bundledPacks(bundledFile), edition: edition))
    }

    // Keep the printed breaks separate from the words used for recall, sharing and search.
    // A change in the catalogue automatically returns the card to normal wrapping.
    private static let printedLines: [String: [String]] = {
        guard let url = Bundle.main.url(forResource: "printedLines", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: [String]].self, from: data)) ?? [:]
    }()

    static func printedLines(for verse: Verse) -> [String]? {
        guard let lines = printedLines[verse.srsKey], !lines.isEmpty,
              lines.joined(separator: " ").replacingOccurrences(of: "- ", with: "") == verse.verse else { return nil }
        return lines
    }

    static let partialEditions: [String: Set<String>] = ["NIV11": BibleVersion.niv11PackNames]

    static func shipped(_ packs: [Pack], edition: String) -> [Pack] {
        guard let allowed = partialEditions[edition] else { return packs }
        return packs.filter { allowed.contains($0.name) }
    }

    /// Back-fills `Verse.packName`, which isn't in the JSON (it's implied by
    /// nesting).
    private static func withPackNames(_ packs: [Pack]) -> [Pack] {
        packs.map { pack in
            Pack(name: pack.name, color: pack.color, accentText: pack.accentText,
                 verses: pack.verses.map { verse in
                     var copy = verse
                     copy.packName = pack.name
                     return copy
                 })
        }
    }

    private static func bundledPacks(_ filename: String) -> [Pack] {
        guard let url = Bundle.main.url(forResource: filename, withExtension: nil) else {
            fatalError("Couldn't find \(filename) in main bundle.")
        }
        do {
            return try JSONDecoder().decode([Pack].self, from: Data(contentsOf: url))
        } catch {
            fatalError("Couldn't parse \(filename):\n\(error)")
        }
    }

    // MARK: - Cache

    /// A whole catalog: every edition, plus the version it was published at.
    struct Document: Codable {
        /// Shape of this file, not the content's publication number.
        ///
        /// Bumped whenever the app needs fields an older cache can't have. A
        /// cache written before `cardUid` existed looked perfectly valid and
        /// decoded fine — it just quietly shadowed the bundled JSON with verses
        /// that had no identity, which disabled the migration and left every
        /// card falling back to the old key. Requiring this field means such a
        /// file fails to decode and gets discarded, which is the behaviour we
        /// wanted all along.
        let schema: Int
        let catalogVersion: Int
        let editions: [String: [Pack]]
    }

    /// Raise when a release needs something older caches don't carry.
    static let currentSchema = 4

    // The bundle includes every published edit through 45 plus the printed DEP corrections.
    static let bundledThrough = 45

    private static let cacheFilename = "verseCatalog.json"

    /// In the shared App Group, not the app's private container.
    ///
    /// The widget is a separate process with its own bundle, so it can't read
    /// the app's Application Support — which is why it fell back to its own
    /// copy of the bundled JSON for the verse picker and went stale the moment
    /// a pack changed remotely. Both targets already share this group for the
    /// live snapshot; putting the catalog beside it means one downloaded file
    /// serves both.
    private static var cacheURL: URL? {
        let shared = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: WidgetBridge.appGroup)?
            .appendingPathComponent(cacheFilename)

        // Move a cache written by an earlier build to the new home, so the first
        // launch after updating doesn't throw away a good catalog and fall back
        // to the bundle until the next refresh.
        if let shared, !FileManager.default.fileExists(atPath: shared.path),
           let legacy = legacyCacheURL, FileManager.default.fileExists(atPath: legacy.path) {
            try? FileManager.default.moveItem(at: legacy, to: shared)
        }
        return shared ?? legacyCacheURL
    }

    private static var legacyCacheURL: URL? {
        guard let dir = try? FileManager.default.url(for: .applicationSupportDirectory,
                                                     in: .userDomainMask,
                                                     appropriateFor: nil, create: true)
        else { return nil }
        return dir.appendingPathComponent(cacheFilename)
    }

    /// Parsed once per launch. A corrupt or truncated cache is discarded rather
    /// than crashed on — the bundle is always there to fall back to, and a bad
    /// download must never be able to brick the app.
    private static let cachedDocument: Document? = {
        guard let url = cacheURL, let data = try? Data(contentsOf: url) else { return nil }
        do {
            let document = try JSONDecoder().decode(Document.self, from: data)
            guard document.schema == currentSchema, document.catalogVersion > bundledThrough else {
                try? FileManager.default.removeItem(at: url)
                return nil
            }
            return document
        } catch {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
    }()

    private static let refresh = Refresh()

    static func refreshIfNeeded() async {
        await refresh.run()
    }

    private actor Refresh {
        private var lastAttempt: ContinuousClock.Instant?
        private var downloadedVersion: Int?

        func run() async {
            let now = ContinuousClock.now
            if let lastAttempt, now - lastAttempt < .seconds(300) { return }
            guard let client = SupabaseCatalogClient() else { return }
            lastAttempt = now
            let installedVersion = downloadedVersion ?? cachedDocument?.catalogVersion ?? 0
            do {
                guard let remoteVersion = try await client.catalogVersion(),
                      remoteVersion > bundledThrough, remoteVersion != installedVersion else { return }
                let document = try await client.fetchCatalog(version: remoteVersion)
                // Reject anything that isn't a complete, fully-identified catalog.
                // A verse with no `cardUid` has no identity to file progress under,
                // and caching one would shadow the bundled JSON — which does have
                // them — with a strictly worse copy. Keeping what we have is always
                // the safer failure.
                //
                // A pack with no verses is the tell-tale of a half-written catalog:
                // seeding deletes everything and re-inserts in several statements,
                // each of which publishes, so a refresh landing mid-run can see
                // packs that exist but aren't populated yet. Such a fetch is
                // discarded; the seed's final publish moves the version again, so
                // the next launch picks up the complete one.
                guard !document.editions.isEmpty,
                      document.editions.values.allSatisfy({ packs in
                          !packs.isEmpty && packs.allSatisfy { pack in
                              !pack.verses.isEmpty
                                  && pack.verses.allSatisfy { $0.cardUid?.isEmpty == false }
                          }
                      })
                else { return }
                guard let url = cacheURL else { return }
                try JSONEncoder().encode(document).write(to: url, options: .atomic)
                downloadedVersion = remoteVersion
            } catch {
                return
            }
        }
    }
}

// MARK: - Supabase

/// Minimal PostgREST client — two GETs, no dependency.
///
/// Reads its configuration from the app's Info.plist; absent or blank
/// configuration means there is no remote catalog and the initialiser fails, so
/// every remote path in the app becomes a no-op rather than a network error.
struct SupabaseCatalogClient {

    private let baseURL: URL
    private let anonKey: String

    init?() {
        let info = Bundle.main.infoDictionary
        guard let urlString = (info?["SupabaseURL"] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              let key = (info?["SupabaseAnonKey"] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !urlString.isEmpty, !key.isEmpty,
              let url = URL(string: urlString)
        else { return nil }
        self.baseURL = url
        self.anonKey = key
    }

    /// The one row of `catalog_meta`. Cheap enough to ask for on every launch.
    func catalogVersion() async throws -> Int? {
        struct Row: Decodable { let version: Int }
        let rows: [Row] = try await get("catalog_meta", query: [
            URLQueryItem(name: "select", value: "version"),
            URLQueryItem(name: "limit", value: "1"),
        ])
        return rows.first?.version
    }

    /// Every pack with its verses, nested by PostgREST's embedded-resource
    /// syntax so the whole catalog arrives in one request.
    func fetchCatalog(version: Int) async throws -> VerseCatalog.Document {
        let rows: [PackRow] = try await get("packs", query: [
            URLQueryItem(name: "select",
                         value: "edition,name,color,accent_text,sort_index,"
                              + "verses(verse_id,card_uid,sort_index,title,verse,book,reference,subpack,part,version)"),
            URLQueryItem(name: "order", value: "sort_index.asc"),
        ] + VerseCatalog.partialEditions.sorted { $0.key < $1.key }.map { edition, names in
            let list = names.sorted().map { "\"\($0)\"" }.joined(separator: ",")
            return URLQueryItem(name: "or", value: "(edition.neq.\(edition),name.in.(\(list)))")
        })

        var editions: [String: [Pack]] = [:]
        for row in rows.sorted(by: { $0.sort_index < $1.sort_index }) {
            let verses = row.verses
                .sorted { $0.sort_index < $1.sort_index }
                .map { Verse(id: $0.verse_id, title: $0.title, verse: $0.verse,
                             book: $0.book, reference: $0.reference,
                             subpack: $0.subpack, version: $0.version,
                             cardUid: $0.card_uid, part: $0.part) }
            if let allowed = VerseCatalog.partialEditions[row.edition], !allowed.contains(row.name) { continue }
            editions[row.edition, default: []].append(
                Pack(name: row.name, color: row.color,
                     accentText: row.accent_text, verses: verses))
        }
        return VerseCatalog.Document(schema: VerseCatalog.currentSchema,
                                     catalogVersion: version, editions: editions)
    }

    // MARK: Transport

    private struct PackRow: Decodable {
        let edition: String
        let name: String
        let color: String
        let accent_text: String
        let sort_index: Int
        let verses: [VerseRow]
    }

    private struct VerseRow: Decodable {
        let verse_id: Int
        let card_uid: String?
        let sort_index: Int
        let title: String
        let verse: String
        let book: String
        let reference: String
        let subpack: String
        let part: String
        let version: String?
    }

    private func get<T: Decodable>(_ table: String, query: [URLQueryItem]) async throws -> T {
        guard var components = URLComponents(
            url: baseURL.appendingPathComponent("rest/v1/\(table)"),
            resolvingAgainstBaseURL: false) else { throw URLError(.badURL) }
        components.queryItems = query
        guard let url = components.url else { throw URLError(.badURL) }

        var request = URLRequest(url: url)
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(anonKey)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 20

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}
