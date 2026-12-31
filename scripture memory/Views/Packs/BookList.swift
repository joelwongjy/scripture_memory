import SwiftUI

enum PackArrangement: String, CaseIterable {
    case packs = "Packs"
    case books = "Books"

    static let storageKey = "packs.arrangement.v1"

    static func saved() -> PackArrangement {
        UserDefaults.standard.string(forKey: storageKey).flatMap(PackArrangement.init) ?? .packs
    }
}

struct BookList: View {
    let packs: [Pack]
    let scroller: ScrollViewProxy
    @Binding var glide: CGFloat
    let onOpen: (_ book: Pack, _ index: Int, _ source: Pack) -> Void
    let onReview: (_ book: String, _ verses: [Verse]) -> Void

    @ObservedObject private var learning = LearningStore.shared

    @ScaledMetric(relativeTo: .footnote) private var tileWidth: CGFloat = 148
    @State private var expanded: String?
    @State private var width: CGFloat = 0
    @State private var rows = RowPositions()

    private final class RowPositions {
        var byBook: [String: CGFloat] = [:]
        var opening: (book: String, from: CGFloat)?
    }

    private struct Entry: Identifiable {
        let verse: Verse
        let pack: Pack
        var id: String { verse.srsKey }
    }

    private struct Shelf {
        let testament: BookGroup.Testament
        let books: [(name: String, entries: [Entry])]
    }

    var body: some View {
        Group {
            if isSideBySide {
                HStack(alignment: .top, spacing: 48) {
                    ForEach(shelves, id: \.testament) { shelf in
                        VStack(alignment: .leading, spacing: 8) { section(shelf) }
                            .frame(maxWidth: .infinity)
                    }
                }
            } else {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(shelves, id: \.testament) { section($0) }
                }
            }
        }
        .padding(.horizontal, AppLayout.screenMargin)
        .padding(.bottom, 24)
        .readableColumn(Desktop.isMac ? .infinity : AppLayout.readableWidth)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var isSideBySide: Bool { Desktop.isMac && width >= 880 }

    @ViewBuilder
    private func section(_ shelf: Shelf) -> some View {
        ListHeading(shelf.testament.rawValue)
            .padding(.top, 16)
        VStack(spacing: 0) {
            ForEach(shelf.books, id: \.name) { book in
                if book.name != shelf.books.first?.name { divider }
                bookRow(book.name, count: book.entries.count)
                if expanded == book.name {
                    reviewButton(book.name, book.entries.map(\.verse))
                        .padding(.bottom, 16)
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(Array(book.entries.enumerated()), id: \.element.id) { i, entry in
                            verseTile(entry) {
                                onOpen(Pack(name: book.name, color: entry.pack.color, accentText: "",
                                            verses: book.entries.map(\.verse)), i, entry.pack)
                            }
                        }
                    }
                    .padding(.bottom, 20)
                }
            }
        }
    }

    private var shelves: [Shelf] {
        let entries = packs.flatMap { pack in
            pack.verses.map { Entry(verse: $0, pack: pack) }
        }
        let groups = BookGroup.groups(entries.map { (book: $0.verse.book, reference: $0.verse.reference) })
        return BookGroup.Testament.allCases.compactMap { testament in
            let books = groups.filter { $0.testament == testament }
                .map { group in (name: group.name, entries: group.indices.map { entries[$0] }) }
            return books.isEmpty ? nil : Shelf(testament: testament, books: books)
        }
    }

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: tileWidth, maximum: .infinity), spacing: 8)]
    }

    private var divider: some View {
        Rectangle().fill(AppColour.rule).frame(height: 1)
    }

    private func bookRow(_ name: String, count: Int) -> some View {
        let isExpanded = expanded == name
        return Button {
            toggle(name)
        } label: {
            HStack(spacing: 12) {
                Text(name)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                Text("\(count)")
                    .monospacedDigit()
                    .foregroundStyle(AppColour.grey)
                DisclosureChevron(isExpanded: isExpanded)
            }
            .padding(.vertical, 18)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .id(name)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .scrollView(axis: .vertical)).minY } action: { y in
            rows.byBook[name] = y
            guard let opening = rows.opening, opening.book == name else { return }
            glide = opening.from - y
        }
        .accessibilityLabel("\(name), \(Wording.verses(count))")
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
    }

    private func toggle(_ name: String) {
        guard expanded != name else {
            withAnimation(AppMotion.repeated) { expanded = nil }
            return
        }
        rows.opening = rows.byBook[name].map { (name, $0) }
        expanded = name
        scroller.scrollTo(name, anchor: UnitPoint(x: 0, y: 0.12))
        DispatchQueue.main.async {
            rows.opening = nil
            withAnimation(AppMotion.repeated) { glide = 0 }
        }
    }

    @ViewBuilder
    private func reviewButton(_ name: String, _ verses: [Verse]) -> some View {
        let learnt = verses.filter(learning.isLearnt)
        if learnt.isEmpty {
            Button("Practise \(Wording.verses(verses.count))") { onReview(name, verses) }
                .buttonStyle(QuietButtonStyle())
        } else {
            PrimaryActionButton(title: learnt.count == verses.count
                                ? "Review \(Wording.verses(learnt.count))"
                                : "Review \(learnt.count) learnt \(learnt.count == 1 ? "verse" : "verses")") {
                onReview(name, learnt)
            }
        }
    }

    private func verseTile(_ entry: Entry, open: @escaping () -> Void) -> some View {
        let isLearnt = learning.isLearnt(entry.verse)
        return Button(action: open) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(entry.verse.reference)
                        .font(.headline)
                        .foregroundStyle(AppColour.ink)
                    if isLearnt {
                        Image(systemName: "checkmark")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(AppColour.good)
                    }
                    Spacer(minLength: 0)
                    PackBadge(pack: entry.pack, width: 32)
                }
                VerseNumbering.subtitle(for: entry.verse)
                    .font(.footnote)
                    .foregroundStyle(AppColour.grey)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .outlined()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(entry.verse.book) \(entry.verse.reference), \(entry.verse.title)")
        .accessibilityValue(isLearnt ? "Learnt" : "")
        .accessibilityHint("Opens \(entry.verse.book)")
    }
}
