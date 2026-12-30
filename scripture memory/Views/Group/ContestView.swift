import SwiftUI

struct ContestView: View {
    @AppStorage(BibleVersion.storageKey) private var bibleVersion: BibleVersion = .niv84
    @ObservedObject private var store = ContestStore.shared
    @Environment(\.dismiss) private var dismiss

    @State private var last: Verse?
    @State private var count = ContestStore.defaultCount
    @State private var confirmsNewTest = false

    private var packs: [Pack] { bibleVersion.bundledPacks }
    private var ownPacks: [Pack] { ContestStore.ownPacks }
    private var includedOwnPacks: [Pack] { ownPacks.filter(store.includes) }

    var body: some View {
        NavigationStack {
            Group {
                if let test = store.test {
                    Group { if test.showsAnswers { answers } else { paper } }
                        .safeAreaInset(edge: .top, spacing: 0) { pageTabs }
                } else {
                    setup
                }
            }
            .background(AppColour.page)
            .pageBar()
            .toolbar {
                CloseBarItem { dismiss() }
                if store.test != nil {
                    BarItem(.trailing) {
                        BarTextButton("New") { confirmsNewTest = true }
                            .accessibilityLabel("New test")
                    }
                }
            }
            .alert("Discard this test?", isPresented: $confirmsNewTest) {
                Button("Cancel", role: .cancel) {}
                Button("Discard test", role: .destructive, action: startOver)
            } message: {
                Text("You won't be able to see this list or its answers again.")
            }
        }
        .analyticsScreen(.contest)
        .onAppear(perform: restore)
    }

    private var pageTabs: some View {
        UnderlineTabs(options: [("Verse list", false), ("Answers", true)],
                  selection: Binding(get: { store.test?.showsAnswers ?? false },
                                     set: { shows in
            guard shows != store.test?.showsAnswers else { return }
            if shows { Analytics.log(.contestAnswersViewed) }
            store.test?.showsAnswers = shows
            HapticEngine.light()
        }))
        .padding(.horizontal, AppLayout.screenMargin)
        .readableColumn()
        .background(alignment: .bottom) { Rectangle().fill(AppColour.rule).frame(height: 1) }
        .background(AppColour.page)
    }

    private func restore() {
        guard last == nil else { return }
        last = packs.flatMap(\.verses).first { $0.srsKey == store.lastVerse } ?? ContestStore.learntSoFar(in: packs)
    }

    private func startOver() {
        withAnimation(AppMotion.content) { store.test = nil }
    }

    // MARK: - Setup

    private var lastPackIndex: Int { packs.firstIndex { $0.name == last?.packName } ?? -1 }

    private var available: Int {
        let verses = ContestStore.verses(upTo: last?.srsKey, in: packs) + includedOwnPacks.flatMap(ContestStore.testable)
        return VersePassage.separateCount(verses.map(\.passage))
    }

    private var setup: some View {
        ScrollViewReader { scroller in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 4) {
                        ListHeading("Test up to")
                        ListNote(ownPacks.isEmpty ? "Every pack before the one you pick is included."
                            : "Every pack before the one you pick is included. Tap your own packs to add or remove them.")
                    }
                    .padding(.bottom, 12)
                    ForEach(Array(packs.enumerated()), id: \.element.id) { i, pack in
                        packRow(pack, at: i)
                        if i == lastPackIndex, let last {
                            lastVerseRow(last, in: pack)
                        }
                    }
                    ForEach(Array(ownPacks.enumerated()), id: \.element.id) { i, pack in
                        ownPackRow(pack, at: i)
                    }
                }
                .padding(.horizontal, AppLayout.screenMargin)
                .padding(.vertical, 12)
                .readableColumn()
            }
            .onAppear {
                if let last, lastPackIndex > 3 { scroller.scrollTo(last.packName, anchor: .center) }
            }
        }
        .navigationTitle("Scripture Memory Contest")
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CountActionBar(count: $count, maximum: available, title: "Create test", isEnabled: available > 0) {
                guard let last else { return }
                let own = includedOwnPacks
                withAnimation(AppMotion.content) {
                    store.create(upTo: last, in: packs, adding: own, count: min(count, available))
                }
                Analytics.log(.contestCreated(verses: min(count, available), pack: last.packName,
                                              wholePack: packs.contains { $0.verses.last?.srsKey == last.srsKey },
                                              ownPacks: own.count))
                HapticEngine.success()
            }
        }
    }

    private static let stripWidth: CGFloat = 60
    private static let tileHeight: CGFloat = 42
    private static let textInset: CGFloat = stripWidth + 14

    private func packRow(_ pack: Pack, at index: Int) -> some View {
        let isLast = index == lastPackIndex
        let isIncluded = index <= lastPackIndex
        return Button {
            withAnimation(AppMotion.repeated) { last = pack.verses.last }
            HapticEngine.light()
        } label: {
            rowLabel(pack, count: pack.verses.count, isOutlined: isLast,
                     strip: isIncluded ? Strip(isTop: index == 0, isBottom: isLast) : nil, isFirst: index == 0)
        }
        .buttonStyle(.plain)
        .id(pack.name)
        .accessibilityLabel("\(pack.name), \(Wording.verses(pack.verses.count))")
        .accessibilityValue(isLast ? "Up to here" : isIncluded ? "Included" : "Not included")
        .accessibilityAddTraits(isLast ? .isSelected : [])
    }

    private func ownPackRow(_ pack: Pack, at index: Int) -> some View {
        let count = ContestStore.testable(pack).count
        let isIncluded = store.includes(pack)
        return Button {
            withAnimation(AppMotion.repeated) { store.include(pack, !isIncluded) }
            HapticEngine.light()
        } label: {
            rowLabel(pack, count: count, isOutlined: false,
                     strip: isIncluded ? Strip(isTop: index == 0 || !store.includes(ownPacks[index - 1]),
                                               isBottom: index == ownPacks.count - 1 || !store.includes(ownPacks[index + 1])) : nil,
                     isFirst: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(pack.name), \(Wording.verses(count))")
        .accessibilityValue(isIncluded ? "Included" : "Not included")
        .accessibilityHint(isIncluded ? "Leaves this pack out" : "Adds this pack")
    }

    private struct Strip {
        let isTop: Bool
        let isBottom: Bool
    }

    private func rowLabel(_ pack: Pack, count: Int, isOutlined: Bool, strip: Strip?, isFirst: Bool) -> some View {
        HStack(spacing: Self.textInset - Self.stripWidth) {
            PackBadge(pack: pack)
                .overlay {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .inset(by: -2)
                        .strokeBorder(isOutlined ? AppColour.ink : .clear, lineWidth: 1)
                }
                .frame(width: Self.stripWidth, height: Self.tileHeight)
            PackRowLabel(pack: pack, detail: Wording.verses(count))
        }
        .padding(.vertical, 12)
        .background(alignment: .leading) {
            if let strip { stripShape(strip).frame(width: Self.stripWidth) }
        }
        .overlay(alignment: .top) {
            if !isFirst { rowRule }
        }
        .contentShape(Rectangle())
    }

    private var rowRule: some View {
        Rectangle().fill(AppColour.rule).frame(height: 1).padding(.leading, Self.textInset)
    }

    private func stripShape(_ strip: Strip) -> some View {
        GeometryReader { geo in
            let end = (geo.size.height - Self.tileHeight) / 2
            let top = strip.isTop ? end : 0
            let head: CGFloat = strip.isTop ? 12 : 0
            let tail: CGFloat = strip.isBottom ? 12 : 0
            UnevenRoundedRectangle(topLeadingRadius: head, bottomLeadingRadius: tail,
                                   bottomTrailingRadius: tail, topTrailingRadius: head, style: .continuous)
                .fill(AppColour.line)
                .frame(height: max(0, geo.size.height - top - (strip.isBottom ? end : 0)))
                .offset(y: top)
        }
    }

    private func lastVerseRow(_ verse: Verse, in pack: Pack) -> some View {
        NavigationLink {
            VersePickList(pack: pack, selectedKey: verse.srsKey, marker: .checkmark) { last = $0 }
        } label: {
            HStack(spacing: 8) {
                Text("Last verse")
                Spacer(minLength: 8)
                Text(reference(verse)).foregroundStyle(AppColour.grey)
                RowChevron()
            }
            .foregroundStyle(AppColour.ink)
            .padding(.leading, Self.textInset)
            .frame(minHeight: 48)
            .overlay(alignment: .top) { rowRule }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Paper

    private var verses: [Verse?] {
        let byKey = Dictionary((packs + ownPacks).flatMap(\.verses).map { ($0.srsKey, $0) }, uniquingKeysWith: { a, _ in a })
        return store.test?.keys.map { byKey[$0] } ?? []
    }

    private func reference(_ verse: Verse?) -> String {
        verse.map { "\($0.book) \($0.reference)" } ?? "Verse no longer available"
    }

    private var paper: some View {
        let sources = sources
        return AppList {
            Group {
                AppSection(title: store.test?.coversEverything == true ? "All packs" : "Up to \(store.test?.upTo ?? "")", footer: "Write each verse on paper. This list stays here for marking later.") {
                    ForEach(Array(verses.enumerated()), id: \.offset) { i, verse in
                        let printedIn = verse.flatMap { sources[$0.identity] } ?? []
                        HStack(spacing: 6) {
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Text("\(i + 1)")
                                    .monospacedDigit()
                                    .foregroundStyle(AppColour.grey)
                                    .frame(minWidth: 28, alignment: .trailing)
                                Text(reference(verse))
                                    .fontWeight(.semibold)
                            }
                            .font(.title3)
                            Spacer(minLength: 8)
                            ForEach(printedIn) { PackBadge(pack: $0) }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(spoken(verse, number: i + 1, in: printedIn))
                        .alignmentGuide(.listRowSeparatorLeading) { _ in 40 }
                    }
                }
            }
        }
        .navigationTitle("Scripture Memory Contest")
        .keepsScreenAwake()
    }

    // MARK: - Answers

    private var answers: some View {
        let sources = sources
        return GeometryReader { geo in
            let width = min(geo.size.width, AppLayout.studyColumnWidth) - 2 * AppLayout.screenMargin
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    ForEach(Array(verses.enumerated()), id: \.offset) { i, verse in
                        answer(verse, number: i + 1, in: verse.flatMap { sources[$0.identity] } ?? [], width: max(1, width))
                    }
                }
                .padding(AppLayout.screenMargin)
                .readableColumn(AppLayout.studyColumnWidth)
            }
        }
        .navigationTitle("Scripture Memory Contest")
        .keepsScreenAwake()
    }

    private func answer(_ verse: Verse?, number: Int, in sources: [Pack], width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text("\(number). \(reference(verse))")
                    .font(.title3.weight(.bold))
                Spacer(minLength: 8)
                ForEach(sources) { PackBadge(pack: $0) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken(verse, number: number, in: sources))
            .accessibilityAddTraits(.isHeader)
            if let verse {
                PouchVerseCard(verse: verse, isLearnt: false, width: width) { EmptyView() }
                    .paperAppearance()
                    .listCardShadow()
            }
        }
    }

    private func spoken(_ verse: Verse?, number: Int, in sources: [Pack]) -> String {
        (["\(number). \(reference(verse))"] + sources.map(\.name)).joined(separator: ", ")
    }

    private var sources: [String: [Pack]] {
        let own = ownPacks.filter { store.test?.ownPacks?.contains($0.userPackID ?? "") == true }
        let byName = Dictionary((packs + own).map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
        let tested = ContestStore.verses(upTo: store.test?.lastKey, in: packs) + own.flatMap(ContestStore.testable)
        return Dictionary(grouping: tested, by: \.identity).mapValues { verses in
            var seen = Set<String>()
            return verses.map(\.packName).filter { seen.insert($0).inserted }.compactMap { byName[$0] }
        }
    }
}

extension View {
    func keepsScreenAwake() -> some View {
        onAppear { UIApplication.shared.isIdleTimerDisabled = true }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}
