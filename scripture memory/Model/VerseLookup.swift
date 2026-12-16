import Foundation

struct VerseLookupResult: Equatable {
    let text: String
    let title: String
    let pack: String
    let translation: String
}

enum VerseLookup {
    private static let index: [String: [String: VerseLookupResult]] = {
        var results: [String: [String: VerseLookupResult]] = [:]
        for (packs, edition) in [(packsNIV84, VerseTranslation.niv84), (packsNIV11, VerseTranslation.niv)] {
            for pack in packs {
                for verse in pack.verses {
                    guard let book = BibleBooks.book(named: verse.book) else { continue }
                    let key = book.usfm + "|" + SRSKey.normalizedReference(verse.reference)
                    let code = verse.pinnedVersion ?? edition
                    guard results[key]?[code] == nil else { continue }
                    results[key, default: [:]][code] = VerseLookupResult(
                        text: verse.verse, title: verse.title, pack: pack.name, translation: code)
                }
            }
        }
        return results
    }()

    private static func entries(_ reference: BibleReference) -> [String: VerseLookupResult]? {
        index[reference.book.usfm + "|" + SRSKey.normalizedReference(reference.reference)]
    }

    static func bundled(_ reference: BibleReference, translation: String) -> VerseLookupResult? {
        entries(reference)?[translation.uppercased()]
    }

    static func alternative(_ reference: BibleReference, translation: String) -> VerseLookupResult? {
        guard let options = entries(reference), options[translation] == nil else { return nil }
        return VerseTranslation.choices.lazy.compactMap { options[$0] }.first
    }
}
