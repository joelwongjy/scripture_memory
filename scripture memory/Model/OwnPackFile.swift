import UIKit

@MainActor
final class OwnPackFile {

    static let shared = OwnPackFile()
    static let didChange = Notification.Name("scripture.ownPackFile.didChange")
    nonisolated static let containerIdentifier = "iCloud.joel.scripture-memory"
    nonisolated private static let filename = "ownPacks.json"
    private static let accountKey = "ownPackFile.account.v1"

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
    private var backgroundTask = UIBackgroundTaskIdentifier.invalid
    private let writer = DispatchQueue(label: "scripture.ownPackFile.writer", qos: .utility)

    private init() {
        let folder = try? FileManager.default
            .url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        localURL = folder?.appendingPathComponent(Self.filename)
        agreedURL = folder?.appendingPathComponent("ownPacks.synced.json")
        document = localURL.flatMap(Self.read)
        // Without a local copy there is nothing the agreed one describes, and merging
        // against it would read as everything having been deleted here.
        agreed = document == nil ? nil : agreedURL.flatMap(Self.read)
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
        forgetAgreedCopyIfAccountChanged()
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

    /// The agreed copy came from one iCloud account and says nothing about another's.
    private func forgetAgreedCopyIfAccountChanged() {
        guard let token = FileManager.default.ubiquityIdentityToken,
              let account = try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: false)
        else { return }
        if let known = UserDefaults.standard.data(forKey: Self.accountKey), known != account {
            agreed = nil
            if let agreedURL { try? FileManager.default.removeItem(at: agreedURL) }
        }
        UserDefaults.standard.set(account, forKey: Self.accountKey)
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
        beginBackgroundTask()
        writer.async {
            let copy = Self.readCloud(cloudURL)
            Task { @MainActor in self.reconcile(with: copy, at: cloudURL) }
        }
    }

    private func reconcile(with copy: CloudCopy?, at cloudURL: URL) {
        // A copy we can't read may hold another device's work, so leave it alone.
        guard let copy else { return finishSync() }
        let local = document ?? .empty
        var merged = copy.merged.map { OwnPackDocument.merge(local, $0, base: agreed) } ?? local
        let changesCloud = copy.current.map { !$0.sameContent(as: merged) } ?? !merged.sameContent(as: .empty)
        if changesCloud { merged.savedAt = Date() }
        if document.map({ !$0.sameContent(as: merged) }) ?? (copy.current != nil) {
            document = merged
            NotificationCenter.default.post(name: Self.didChange, object: self)
        }
        let isAgreed = agreed.map { $0.sameContent(as: merged) } ?? false
        if changesCloud || !copy.conflicts.isEmpty || (copy.current != nil && !isAgreed) {
            settle(on: merged, replacing: copy, writesCloud: changesCloud, at: cloudURL)
        } else {
            finishSync()
        }
    }

    private func finishSync() {
        isSyncing = false
        if needsSync {
            needsSync = false
            sync()
        }
        if !isSyncing { endBackgroundTask() }
    }

    /// A round started by adding a verse should finish even if the app is left.
    private func beginBackgroundTask() {
        guard backgroundTask == .invalid else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Own packs sync") { [weak self] in
            self?.endBackgroundTask()
        }
    }

    private func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    // MARK: - Files

    /// What one read of the iCloud file found. `current` is nil only when there is no
    /// file yet.
    private struct CloudCopy: @unchecked Sendable {
        var current: OwnPackDocument?
        /// `current` with the versions iCloud couldn't reconcile merged in.
        var merged: OwnPackDocument?
        var conflicts: [NSFileVersion] = []
    }

    private func writeLocally(_ document: OwnPackDocument) {
        guard let localURL else { return }
        writer.async { Self.write(Self.encoded(document), to: localURL) }
    }

    /// Saves a merged copy here, then in iCloud, and only then as the agreed one.
    /// Were it agreed before either save and that save failed, the older copy left
    /// behind would look like the newer change and undo this one everywhere.
    private func settle(on document: OwnPackDocument, replacing copy: CloudCopy, writesCloud: Bool, at cloudURL: URL) {
        let localURL = localURL, agreedURL = agreedURL
        writer.async {
            let data = Self.encoded(document)
            var outcome = Outcome.failed
            if let localURL, Self.write(data, to: localURL) {
                outcome = writesCloud ? Self.writeCloud(data, replacing: copy.current, at: cloudURL) : .saved
            }
            if outcome == .saved {
                if let agreedURL { Self.write(data, to: agreedURL) }
                for version in copy.conflicts {
                    version.isResolved = true
                    try? version.remove()
                }
            }
            let result = outcome
            Task { @MainActor in
                if result == .saved { self.agreed = document }
                if result == .overtaken { self.needsSync = true }
                self.finishSync()
            }
        }
    }

    private enum Outcome { case saved, failed, overtaken }

    /// Leaves the file alone if another device's copy arrived since it was read.
    nonisolated private static func writeCloud(_ data: Data?, replacing current: OwnPackDocument?, at url: URL) -> Outcome {
        var outcome = Outcome.failed
        var error: NSError?
        NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: url, options: .forReplacing, error: &error) { target in
            let exists = FileManager.default.fileExists(atPath: target.path)
            guard exists == (current != nil), !exists || read(target) == current else {
                outcome = .overtaken
                return
            }
            outcome = write(data, to: target) ? .saved : .failed
        }
        return outcome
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

    /// Nil if there is a file but it can't be read.
    nonisolated private static func readCloud(_ url: URL) -> CloudCopy? {
        var copy: CloudCopy?
        var error: NSError?
        NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &error) { target in
            if let current = read(target) {
                copy = CloudCopy(current: current, merged: current)
            } else if !FileManager.default.fileExists(atPath: target.path) {
                copy = CloudCopy()
            }
        }
        if copy == nil, !FileManager.default.fileExists(atPath: url.path) { copy = CloudCopy() }
        guard var found = copy, let current = found.current else { return copy }
        for version in NSFileVersion.unresolvedConflictVersionsOfItem(at: url) ?? [] {
            guard let other = read(version.url) else { continue }
            // One of the two may be what this device just wrote and so agreed on, which
            // would make its changes look long settled. Without a base both are kept.
            found.merged = OwnPackDocument.merge(found.merged ?? current, other)
            found.conflicts.append(version)
        }
        return found
    }
}
