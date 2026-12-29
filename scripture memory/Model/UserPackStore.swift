import Foundation
import Combine
import os
import UIKit

@MainActor
final class UserPackStore: ObservableObject {

    static let shared = UserPackStore(storage: .shared)

    @Published private(set) var userPacks: [UserPack] = []

    private let storage: ProgressStorage
    private static let storageKey = "userPacks.v2"
    private static let legacyKey = "userPacks.v1"

    private struct Snapshot {
        var packs: [Pack] = []
        var revision = 0
    }

    nonisolated private static let snapshot = OSAllocatedUnfairLock(initialState: Snapshot())

    nonisolated static var packs: [Pack] { snapshot.withLock { $0.packs } }

    nonisolated static var revision: Int { snapshot.withLock { $0.revision } }

    private init(storage: ProgressStorage) {
        self.storage = storage
        load()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(fileChanged(_:)),
            name: OwnPackFile.didChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(becameActive(_:)),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
        ingestShared()
    }

    @objc private func becameActive(_ note: Notification) {
        ingestShared()
    }

    @discardableResult
    func ingestShared() -> Int {
        let drafts = SharedVerseInbox.takeAll()
        guard !drafts.isEmpty else { return 0 }
        var packs = userPacks
        for draft in drafts {
            let verse = UserVerse(id: UserVerse.newID(), title: draft.title, text: draft.text,
                                  book: draft.book, reference: draft.reference, version: draft.version)
            if let id = draft.packID, let i = packs.firstIndex(where: { $0.id == id }) {
                packs[i].verses.append(verse)
            } else {
                let name = draft.newPackName ?? UserPack.defaultName
                if let i = packs.firstIndex(where: { $0.name == name }) {
                    packs[i].verses.append(verse)
                } else {
                    packs.append(UserPack(id: UserVerse.newID(), name: availableName(name),
                                          color: UserPack.colors[0], verses: [verse]))
                }
            }
        }
        commit(packs)
        return drafts.count
    }

    @objc private func fileChanged(_ note: Notification) {
        load()
    }

    private func load() {
        let file = OwnPackFile.shared
        if file.document == nil,
           let legacy = storage.decodeCompressed([UserPack].self, forKey: Self.storageKey)
            ?? storage.decode([UserPack].self, forKey: Self.legacyKey) {
            file.adopt(OwnPackDocument(savedAt: .distantPast, packs: legacy, states: [:], removedPackIDs: []))
            storage.removeObject(forKey: Self.storageKey)
            storage.removeObject(forKey: Self.legacyKey)
        }
        let decoded = file.document?.packs ?? []
        guard decoded != userPacks || Self.revision == 0 else { return }
        publish(decoded)
    }

    private func publish(_ packs: [UserPack]) {
        userPacks = packs
        SharedVerseInbox.setPacks(packs.map { SharedPackChoice(id: $0.id, name: $0.name) })
        let built = packs.map(\.pack)
        Self.snapshot.withLock {
            $0.packs = built
            $0.revision += 1
        }
    }

    private func commit(_ packs: [UserPack]) {
        publish(packs)
        OwnPackFile.shared.savePacks(packs)
    }

    func pack(id: String) -> UserPack? { userPacks.first { $0.id == id } }

    // MARK: - Packs

    private var reservedNames: Set<String> {
        Set(packsNIV84.map(\.name) + packsNIV11.map(\.name) + [FavoritesStore.packName])
    }

    func availableName(_ proposed: String, excluding id: String? = nil) -> String {
        availableNames([proposed], excluding: id)[0]
    }

    func availableNames(_ proposed: [String], excluding id: String? = nil) -> [String] {
        var taken = Set(reservedNames.union(userPacks.filter { $0.id != id }.map(\.name))
            .map { $0.lowercased() })
        return proposed.map { name in
            let base = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let root = base.isEmpty ? UserPack.defaultName : base
            var result = root
            var n = 2
            while !taken.insert(result.lowercased()).inserted {
                result = "\(root) \(n)"
                n += 1
            }
            return result
        }
    }

    /// Publish the whole import together. Each commit builds every pack and writes the library.
    func createImportedPacks(_ decks: [(name: String, verses: [UserVerse])]) {
        guard !decks.isEmpty else { return }
        let names = availableNames(decks.map { $0.name })
        let packs = decks.enumerated().map { i, deck in
            let color = UserPack.colors[(userPacks.count + i) % UserPack.colors.count]
            return UserPack(id: UserVerse.newID(), name: names[i], color: color, verses: deck.verses)
        }
        commit(userPacks + packs)
    }

    @discardableResult
    func createPack(name: String, color: String, verses: [UserVerse] = []) -> UserPack {
        let pack = UserPack(id: UserVerse.newID(), name: availableName(name), color: color, verses: verses)
        commit(userPacks + [pack])
        return pack
    }

    func updatePack(id: String, name: String, color: String) {
        guard let i = userPacks.firstIndex(where: { $0.id == id }) else { return }
        var packs = userPacks
        let oldName = packs[i].name
        let newName = availableName(name, excluding: id)
        guard oldName != newName || packs[i].color != color else { return }
        packs[i].name = newName
        packs[i].color = color
        commit(packs)
        if oldName != newName {
            PackPreferencesStore.shared.renamePack(from: oldName, to: newName)
            SRSStore.shared.renamePack(from: oldName, to: newName)
            PackPositions.renamePack(from: oldName, to: newName)
        }
    }

    func deletePack(id: String) {
        guard let removed = pack(id: id) else { return }
        commit(userPacks.filter { $0.id != id })
        SRSStore.shared.removeDeletedCards(Set(removed.verses.map(\.id)))
    }

    // MARK: - Verses

    func addVerse(_ verse: UserVerse, to packID: String) {
        mutate(packID) { $0.verses.append(verse) }
    }

    func updateVerse(_ verse: UserVerse, in packID: String) {
        mutate(packID) { pack in
            guard let i = pack.verses.firstIndex(where: { $0.id == verse.id }) else { return }
            pack.verses[i] = verse
        }
    }

    func deleteVerses(_ ids: Set<String>, in packID: String) {
        guard let pack = pack(id: packID) else { return }
        let removed = ids.intersection(pack.verses.map(\.id))
        guard !removed.isEmpty else { return }
        mutate(packID) { $0.verses.removeAll { removed.contains($0.id) } }
        SRSStore.shared.removeDeletedCards(removed)
    }

    func moveVerses(in packID: String, from source: IndexSet, to destination: Int) {
        mutate(packID) { pack in
            let moving = source.sorted().map { pack.verses[$0] }
            for i in source.sorted(by: >) { pack.verses.remove(at: i) }
            let before = source.filter { $0 < destination }.count
            pack.verses.insert(contentsOf: moving, at: min(max(destination - before, 0), pack.verses.count))
        }
    }

    private func mutate(_ packID: String, _ change: (inout UserPack) -> Void) {
        guard let i = userPacks.firstIndex(where: { $0.id == packID }) else { return }
        var packs = userPacks
        change(&packs[i])
        commit(packs)
    }
}

extension UserPack {
    var pack: Pack {
        Pack(name: name, color: color, accentText: "",
             verses: verses.map { v in
                 Verse(id: v.numericID, title: v.title, verse: v.text, book: v.book,
                       reference: v.reference, subpack: "",
                       version: v.version.flatMap { $0.uppercased() == "NIV" ? nil : $0 },
                       cardUid: v.id, packName: name)
             },
             userPackID: id)
    }
}
