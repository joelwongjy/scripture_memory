import Foundation

@MainActor
final class OwnPackFile {

    static let shared = OwnPackFile()
    static let didChange = Notification.Name("scripture.ownPackFile.didChange")
    nonisolated static let containerIdentifier = "iCloud.joel.scripture-memory"
    nonisolated private static let filename = "ownPacks.json"

    private(set) var document: OwnPackDocument?
    /// The last copy this device and iCloud agreed on. Merging against it is what
    /// tells a verse deleted here from one added on another device.
    private var agreed: OwnPackDocument?
    private let localURL: URL?
    private let agreedURL: URL?
    private var cloudURL: URL?
    private var query: NSMetadataQuery?
    private var hasGathered = false
    private var isSyncing = false
    private var needsSync = false
    private let writer = DispatchQueue(label: "scripture.ownPackFile.writer", qos: .utility)

    private init() {
        let folder = try? FileManager.default
            .url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        localURL = folder?.appendingPathComponent(Self.filename)
        agreedURL = folder?.appendingPathComponent("ownPacks.synced.json")
        document = localURL.flatMap(Self.read)
        agreed = agreedURL.flatMap(Self.read)
        DispatchQueue.global(qos: .utility).async {
            let url = FileManager.default.url(forUbiquityContainerIdentifier: Self.containerIdentifier)?
                .appendingPathComponent(Self.filename)
            Task { @MainActor in self.connect(url) }
        }
    }

    func adopt(_ legacy: OwnPackDocument) {
        save(OwnPackDocument.merge(document ?? .empty, legacy))
    }

    func savePacks(_ packs: [UserPack]) {
        var next = document ?? .empty
        let gone = Set(next.packs.map(\.id)).subtracting(packs.map(\.id))
        next.removedPackIDs.formUnion(gone)
        next.packs = packs
        save(next)
    }

    func saveStates(_ states: [String: SRSCardState]) {
        var next = document ?? .empty
        guard next.states != states else { return }
        next.states = states
        save(next)
    }

    private func save(_ next: OwnPackDocument) {
        if let document, document.sameContent(as: next) { return }
        var stamped = next
        stamped.savedAt = Date()
        document = stamped
        writeLocally(stamped)
        sync()
    }

    // MARK: - iCloud

    private func connect(_ url: URL?) {
        guard let url else { return }
        cloudURL = url
        let query = NSMetadataQuery()
        query.searchScopes = [NSMetadataQueryUbiquitousDataScope]
        query.predicate = NSPredicate(format: "%K == %@", NSMetadataItemFSNameKey, Self.filename)
        NotificationCenter.default.addObserver(self, selector: #selector(queryUpdated),
                                               name: .NSMetadataQueryDidFinishGathering, object: query)
        NotificationCenter.default.addObserver(self, selector: #selector(queryUpdated),
                                               name: .NSMetadataQueryDidUpdate, object: query)
        self.query = query
        query.start()
    }

    @objc private func queryUpdated() {
        hasGathered = true
        sync()
    }

    /// Reads iCloud's copy, merges it with ours and writes the result back. Never
    /// writes without reading first, since another device may have saved meanwhile.
    /// One round runs at a time, so none compares against a copy read before the
    /// previous round's write.
    private func sync() {
        guard hasGathered, let query, let cloudURL else { return }
        guard !isSyncing else {
            needsSync = true
            return
        }
        query.disableUpdates()
        defer { query.enableUpdates() }
        if let item = query.results.first as? NSMetadataItem {
            let status = item.value(forAttribute: NSMetadataUbiquitousItemDownloadingStatusKey) as? String
            guard status == NSMetadataUbiquitousItemDownloadingStatusCurrent else {
                try? FileManager.default.startDownloadingUbiquitousItem(at: cloudURL)
                return
            }
        }
        isSyncing = true
        let base = agreed
        writer.async {
            let (remote, hadConflicts) = Self.coordinatedRead(cloudURL, base: base)
            Task { @MainActor in self.reconcile(with: remote, rewrite: hadConflicts, at: cloudURL) }
        }
    }

    private func reconcile(with remote: OwnPackDocument?, rewrite: Bool, at cloudURL: URL) {
        let local = document ?? .empty
        guard let remote else {
            if local.packs.isEmpty, local.states.isEmpty {
                finishSync()
            } else {
                writeToCloud(local, at: cloudURL)
            }
            return
        }
        var merged = OwnPackDocument.merge(local, remote, base: agreed)
        let changesCloud = rewrite || !remote.sameContent(as: merged)
        if changesCloud { merged.savedAt = Date() }
        if document.map({ !$0.sameContent(as: merged) }) ?? true {
            document = merged
            writeLocally(merged)
            NotificationCenter.default.post(name: Self.didChange, object: self)
        }
        if changesCloud {
            writeToCloud(merged, at: cloudURL)
        } else {
            if agreed.map({ !$0.sameContent(as: merged) }) ?? true {
                agreed = merged
                if let agreedURL {
                    writer.async { Self.write(Self.encoded(merged), to: agreedURL) }
                }
            }
            finishSync()
        }
    }

    private func finishSync() {
        isSyncing = false
        guard needsSync else { return }
        needsSync = false
        sync()
    }

    // MARK: - Files

    private func writeLocally(_ document: OwnPackDocument) {
        guard let localURL else { return }
        writer.async { Self.write(Self.encoded(document), to: localURL) }
    }

    /// Records `document` as agreed only once it has reached the iCloud file. Were
    /// it recorded first and the write failed, iCloud's older copy would look like
    /// the newer change and undo ours.
    private func writeToCloud(_ document: OwnPackDocument, at cloudURL: URL) {
        let agreedURL = agreedURL
        writer.async {
            let data = Self.encoded(document)
            var saved = false
            var error: NSError?
            NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: cloudURL, options: .forReplacing, error: &error) { target in
                saved = Self.write(data, to: target)
            }
            if saved, let agreedURL { Self.write(data, to: agreedURL) }
            let reachedCloud = saved
            Task { @MainActor in
                if reachedCloud { self.agreed = document }
                self.finishSync()
            }
        }
    }

    nonisolated private static func encoded(_ document: OwnPackDocument) -> Data? {
        try? JSONEncoder().encode(document)
    }

    @discardableResult
    nonisolated private static func write(_ data: Data?, to url: URL) -> Bool {
        guard let data else { return false }
        return (try? data.write(to: url, options: .atomic)) != nil
    }

    nonisolated private static func read(_ url: URL) -> OwnPackDocument? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(OwnPackDocument.self, from: data)
    }

    nonisolated private static func coordinatedRead(_ url: URL, base: OwnPackDocument?) -> (OwnPackDocument?, Bool) {
        var result: OwnPackDocument?
        var error: NSError?
        NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &error) { target in
            result = read(target)
        }
        let conflicts = NSFileVersion.unresolvedConflictVersionsOfItem(at: url) ?? []
        guard !conflicts.isEmpty else { return (result, false) }
        for version in conflicts {
            if let other = read(version.url) {
                result = result.map { OwnPackDocument.merge($0, other, base: base) } ?? other
            }
            version.isResolved = true
        }
        try? NSFileVersion.removeOtherVersionsOfItem(at: url)
        return (result, true)
    }
}
