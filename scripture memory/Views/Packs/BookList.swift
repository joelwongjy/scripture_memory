import SwiftUI

enum PackArrangement: String, CaseIterable {
    case packs = "Packs"
    case books = "Books"

    static let storageKey = "packs.arrangement.v1"
}

struct BookList: View {
    let packs: [Pack]
    let onOpen: (Pack, Int) -> Void

    @State private var expanded: Set<String> = []

    private struct Entry: Identifiable {
        let verse: Verse
        let pack: Pack
        let index: Int
        var id: String { verse.srsKey }
    }

    private struct Shelf {
        let testament: BookGroup.Testament
        let books: [(name: String, entries: [Entry])]
    }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 8) {
            ForEach(shelves, id: \.testament) { shelf in
                Text(shelf.testament.rawValue)
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, AppLayout.panelPadding)
                    .padding(.top, 12)
                VStack(spacing: 0) {
                    ForEach(shelf.books, id: \.name) { book in
                        if book.name != shelf.books.first?.name { divider }
                        bookRow(book.name, count: book.entries.count)
                        if expanded.contains(book.name) {
                            ForEach(book.entries) { entry in
                                divider
                                verseRow(entry)
                            }
                        }
                    }
                }
                .groupedPanel()
                .roundedRect()
            }
        }
        .padding(.horizontal, AppLayout.screenMargin)
        .padding(.bottom, 24)
        .readableColumn()
        .analyticsScreen(.books)
    }

    private var shelves: [Shelf] {
        let entries = packs.flatMap { pack in
            pack.verses.enumerated().map { Entry(verse: $0.element, pack: pack, index: $0.offset) }
        }
        let groups = BookGroup.groups(entries.map { (book: $0.verse.book, reference: $0.verse.reference) })
        return BookGroup.Testament.allCases.compactMap { testament in
            let books = groups.filter { $0.testament == testament }
                .map { group in (name: group.name, entries: group.indices.map { entries[$0] }) }
            return books.isEmpty ? nil : Shelf(testament: testament, books: books)
        }
    }

    private var divider: some View {
        Divider().padding(.leading, AppLayout.panelPadding)
    }

    private func bookRow(_ name: String, count: Int) -> some View {
        let isExpanded = expanded.contains(name)
        return Button {
            withAnimation(AppMotion.repeated) {
                if isExpanded { expanded.remove(name) } else { expanded.insert(name) }
            }
        } label: {
            HStack(spacing: 8) {
                Text(name)
                    .font(.body.weight(isExpanded ? .semibold : .regular))
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                Text("\(count)")
                    .monospacedDigit()
                    .foregroundStyle(AppColour.grey)
                RowChevron()
                    .rotationEffect(isExpanded ? .degrees(90) : .zero)
            }
            .padding(.horizontal, AppLayout.panelPadding)
            .padding(.vertical, AppLayout.panelRowPadding)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(name), \(Wording.verses(count))")
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
    }

    private func verseRow(_ entry: Entry) -> some View {
        Button {
            onOpen(entry.pack, entry.index)
        } label: {
            VerseRowLabel(verse: entry.verse, leading: {
                PackBadge(pack: entry.pack)
            }, trailing: {
                RowChevron()
            })
            .padding(.horizontal, AppLayout.panelPadding)
            .padding(.vertical, 10)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens \(entry.pack.name)")
    }
}
