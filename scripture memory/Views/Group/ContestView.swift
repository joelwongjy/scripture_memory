import SwiftUI

struct ContestView: View {
    @AppStorage(BibleVersion.storageKey) private var bibleVersion: BibleVersion = .niv84
    @ObservedObject private var store = ContestStore.shared
    @Environment(\.dismiss) private var dismiss

    @State private var last: Verse?
    @State private var count = ContestStore.defaultCount
    @State private var confirmsNewTest = false

    private var packs: [Pack] { bibleVersion.bundledPacks }

    var body: some View {
        NavigationStack {
            Group {
                if let test = store.test {
                    if test.showsAnswers { answers } else { paper }
                } else {
                    setup
                }
            }
            .background(AppColour.page)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseBarItem { dismiss() }
                if store.test != nil {
                    ToolbarItem(placement: .principal) { pagePicker }
                    BarItem(.trailing) {
                        BarTextButton("New") { confirmsNewTest = true }
                            .accessibilityLabel("New Test")
                    }
                }
            }
            .confirmationDialog("Discard this test?", isPresented: $confirmsNewTest, titleVisibility: .visible) {
                Button("Discard Test", role: .destructive, action: startOver)
            } message: {
                Text("This list of verses and its answers will be gone.")
            }
        }
        .analyticsScreen(.contest)
        .onAppear(perform: restore)
    }

    private var pagePicker: some View {
        Picker("Page", selection: Binding(get: { store.test?.showsAnswers ?? false },
                                          set: { shows in
            if shows, store.test?.showsAnswers == false { Analytics.log(.contestAnswersViewed) }
            store.test?.showsAnswers = shows
        })) {
            Text("Verse List").tag(false)
            Text("Answers").tag(true)
        }
        .pickerStyle(.segmented)
        .fixedSize()
    }

    private func restore() {
        guard last == nil else { return }
        let start = packs.first { $0.name == LearningStore.shared.currentVerse?.packName }
            ?? packs.first { $0.verses.count >= ContestStore.defaultCount }
        last = packs.flatMap(\.verses).first { $0.srsKey == store.lastVerse } ?? start?.verses.last
    }

    private func startOver() {
        withAnimation(AppMotion.content) { store.test = nil }
    }

    // MARK: - Setup

    private var lastPackIndex: Int { packs.firstIndex { $0.name == last?.packName } ?? -1 }

    private var available: Int {
        Set(ContestStore.verses(upTo: last?.srsKey, in: packs).map(\.identity)).count
    }

    private var setup: some View {
        ScrollViewReader { scroller in
            AppList {
                Group {
                    AppSection(title: "Test up to", note: "Every pack before the one you pick is included.") {
                        ForEach(Array(packs.enumerated()), id: \.element.id) { i, pack in
                            packRow(pack, isIncluded: i <= lastPackIndex, isLast: i == lastPackIndex)
                            if i == lastPackIndex, let last { lastVerseRow(last, in: pack) }
                        }
                    }
                }
            }
            .onAppear {
                if let last { scroller.scrollTo(last.packName, anchor: .center) }
            }
        }
        .navigationTitle("Scripture Memory Contest")
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CountActionBar(count: $count, maximum: available, title: "Create Test", isEnabled: available > 0) {
                guard let last else { return }
                withAnimation(AppMotion.content) {
                    store.create(upTo: last, in: packs, count: min(count, available))
                }
                Analytics.log(.contestCreated(verses: min(count, available), pack: last.packName,
                                              wholePack: packs.contains { $0.verses.last?.srsKey == last.srsKey }))
                HapticEngine.success()
            }
        }
    }

    private func packRow(_ pack: Pack, isIncluded: Bool, isLast: Bool) -> some View {
        Button {
            withAnimation(AppMotion.repeated) { last = pack.verses.last }
            HapticEngine.light()
        } label: {
            PackRowLabel(pack: pack, showsBadge: true) {
                if isLast { Radio(isOn: true) } else if isIncluded {
                    Image(systemName: "checkmark").font(.subheadline.weight(.semibold)).foregroundStyle(AppColour.grey)
                        .frame(width: 24)
                } else { Radio(isOn: false) }
            }
        }
        .buttonStyle(.plain)
        .id(pack.name)
        .accessibilityLabel("\(pack.name), \(Wording.verses(pack.verses.count))")
        .accessibilityValue(isIncluded ? "Included" : "Not included")
        .accessibilityAddTraits(isLast ? .isSelected : [])
    }

    private func lastVerseRow(_ verse: Verse, in pack: Pack) -> some View {
        NavigationLink {
            VersePickList(pack: pack, selectedKey: verse.srsKey, marker: .checkmark) { last = $0 }
        } label: {
            LabeledContent("Last verse") {
                Text(reference(verse))
                    .foregroundStyle(Color.accentColor)
            }
        }
    }

    // MARK: - Paper

    private var verses: [Verse?] {
        let byKey = Dictionary(packs.flatMap(\.verses).map { ($0.srsKey, $0) }, uniquingKeysWith: { a, _ in a })
        return store.test?.keys.map { byKey[$0] } ?? []
    }

    private func reference(_ verse: Verse?) -> String {
        verse.map { "\($0.book) \($0.reference)" } ?? "Verse no longer available"
    }

    private var paper: some View {
        AppList {
            Group {
                AppSection(title: "Up to \(store.test?.upTo ?? "")", footer: "Write these on the test paper. The list is saved for marking later.") {
                    ForEach(Array(verses.enumerated()), id: \.offset) { i, verse in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text("\(i + 1)")
                                .monospacedDigit()
                                .foregroundStyle(AppColour.grey)
                                .frame(minWidth: 28, alignment: .trailing)
                            Text(reference(verse))
                                .fontWeight(.semibold)
                        }
                        .font(.title3)
                        .accessibilityElement(children: .combine)
                        .alignmentGuide(.listRowSeparatorLeading) { _ in 40 }
                    }
                }
            }
        }
        .navigationTitle("Verse List")
        .keepsScreenAwake()
    }

    // MARK: - Answers

    private var answers: some View {
        GeometryReader { geo in
            let width = min(geo.size.width, AppLayout.studyColumnWidth) - 2 * AppLayout.screenMargin
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    ForEach(Array(verses.enumerated()), id: \.offset) { i, verse in
                        answer(verse, number: i + 1, width: max(1, width))
                    }
                }
                .padding(AppLayout.screenMargin)
                .readableColumn(AppLayout.studyColumnWidth)
            }
        }
        .navigationTitle("Answers")
        .keepsScreenAwake()
    }

    private func answer(_ verse: Verse?, number: Int, width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            let sources = verse.map(sources) ?? []
            HStack(spacing: 6) {
                Text("\(number). \(reference(verse))")
                    .font(.title3.weight(.bold))
                Spacer(minLength: 8)
                ForEach(sources) { PackBadge(pack: $0) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(number). \(reference(verse)), \(sources.map(\.name).joined(separator: ", "))")
            .accessibilityAddTraits(.isHeader)
            if let verse {
                PouchVerseCard(verse: verse, isLearnt: false, width: width) { EmptyView() }
                    .paperAppearance()
                    .listCardShadow()
            }
        }
    }

    private func sources(of verse: Verse) -> [Pack] {
        let names = Set(ContestStore.verses(upTo: store.test?.lastKey, in: packs)
            .filter { $0.identity == verse.identity }.map(\.packName))
        return packs.filter { names.contains($0.name) }
    }
}

extension View {
    func keepsScreenAwake() -> some View {
        onAppear { UIApplication.shared.isIdleTimerDisabled = true }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}
