import SwiftUI

// MARK: - List Item

private enum PackListItem: Identifiable {
    case packHeader(Pack)
    case verse(Verse, Pack)

    var id: String {
        switch self {
        case .packHeader(let p): return "pack_\(p.id)"
        case .verse(let v, _):  return "verse_\(v.id)"
        }
    }
}

// MARK: - View

struct TestSetupView: View {

    @AppStorage(BibleVersion.storageKey) private var bibleVersion: BibleVersion = .niv84
    @ObservedObject private var packPrefs = PackPreferencesStore.shared
    @ObservedObject private var learning  = LearningStore.shared
    @ObservedObject private var favorites = FavoritesStore.shared

    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var selectedVerseIds:  Set<Int>    = []
    @State private var expandedPackIds:   Set<String> = []

    @State private var quizCount:         Int         = 5
    @State private var activeSession:     TestSession? = nil
    @State private var savedSession:      TestSession? = nil
    @State private var showOverwriteAlert = false
    @State private var preselected: Set<Int>?
    @State private var startedThisVisit = false

    private static let savedSessionKey = "lastTestSessionVerseIds"
    private static let quizCountKey    = "quizSetupCount"

    private var selectedCount: Int { selectedVerseIds.count }
    private var clampedCount:  Int { max(1, min(quizCount, selectedCount)) }

    private var visiblePacks: [Pack] { packPrefs.visible(from: bibleVersion.packs) }

    /// Every visible verse in catalogue order — the sequence the learning cursor
    /// walks, and what "everything before this one" means.
    private var catalogue: [Verse] { Catalogue.verses(in: visiblePacks) }

    private var packSeries: [(title: String, packs: [Pack])] {
        var series: [(title: String, packs: [Pack])] = []
        for pack in visiblePacks {
            let title = Self.seriesTitle(pack)
            if let i = series.firstIndex(where: { $0.title == title }) {
                series[i].packs.append(pack)
            } else {
                series.append((title, [pack]))
            }
        }
        return series
    }

    private static func seriesTitle(_ pack: Pack) -> String {
        if pack.isUserMade { return "Your Packs" }
        if pack.name.hasPrefix("DEP") { return "DEP 242" }
        if pack.name.hasPrefix("TMS 180") { return "TMS 180" }
        if pack.name == "5 Assurances" || pack.name == "TMS 60" { return "Growing in Christ" }
        return "More Packs"
    }

    // Flat items for packs + their expanded verses — driven by expandedPackIds
    private func packItems(_ packs: [Pack]) -> [PackListItem] {
        var items: [PackListItem] = []
        for pack in packs {
            items.append(.packHeader(pack))
            if expandedPackIds.contains(pack.id) {
                for verse in pack.verses {
                    items.append(.verse(verse, pack))
                }
            }
        }
        return items
    }

    var body: some View {
        AppList {
            Group {
                // Resume card — separate section so it stands apart
                if let session = savedSession {
                    TitledSection("In Progress") {
                        resumeRow(session)
                    }
                }

                TitledSection("Quick Pick") {
                    shortcutTiles
                }

                ForEach(packSeries, id: \.title) { series in
                    TitledSection(series.title) {
                        ForEach(packItems(series.packs)) { item in
                            switch item {
                            case .packHeader(let pack):
                                packHeaderRow(pack)
                                    .padding(.leading, -11)
                                    .padding(.trailing, -15)
                                    .appListRow()

                            case .verse(let verse, _):
                                verseRow(verse)
                                    .padding(.leading, 22)
                                    .padding(.trailing, -12)
                                    .appListRow(vertical: 4)
                            }
                        }
                    }
                }
            }
        }
        .animation(AppMotion.content, value: expandedPackIds)
        .animation(AppMotion.content, value: savedSession != nil)
        .tabTitle("Quiz")
        .analyticsScreen(.quiz)
        .toolbar {
            BarItem(.trailing) { deselectAllButton }
        }
        .onAppear {
            loadPersistedQuizCount()
            loadSavedSession()
            startedThisVisit = false
            preselectIfEmpty()
        }
        .onDisappear(perform: logLeftWithoutStarting)
        .onChange(of: activeSession?.id) { _, id in
            if id != nil { startedThisVisit = true }
        }
        .onChange(of: quizCount) { _, _ in
            UserDefaults.standard.set(quizCount, forKey: Self.quizCountKey)
        }
        .alert("Existing Session", isPresented: $showOverwriteAlert) {
            Button("Keep Session", role: .cancel) { }
            Button("Start New", role: .destructive) { launchNewSession() }
        } message: {
            Text("You have an unfinished session. Starting a new one will overwrite it.")
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !selectedVerseIds.isEmpty { bottomBar }
        }
        .fullScreenCover(item: $activeSession) { session in
            TestSessionView(session: session, onSessionEnded: clearSession)
                .closeHaptic()
        }
    }

    // MARK: - Resume Row

    private func resumeRow(_ session: TestSession) -> some View {
        let sessionIds = Set(session.verses.map(\.id))
        let packsText  = bibleVersion.packs
            .filter { pack in pack.verses.contains { sessionIds.contains($0.id) } }
            .map(\.shortName)
            .formatted(.list(type: .and))
        let total = session.verses.count
        let done  = TestSessionViewModel.savedCompletedCount(for: .custom, verses: session.verses)

        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(done) of \(total) verses done")
                    .font(.headline)
                    .monospacedDigit()
                Text(packsText)
                    .font(.subheadline)
                    .foregroundStyle(AppColour.grey)
                    .lineLimit(1)
                ProgressView(value: Double(done), total: Double(total))
                    .tint(Color.accentColor)
            }
            Button("Resume") { activeSession = session }
                .buttonStyle(InkButtonStyle(fills: false))
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture { activeSession = session }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Unfinished quiz, \(done) of \(total) verses done, \(packsText)")
        .accessibilityAction { activeSession = session }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                dismissSavedSession()
            } label: {
                Label("End", systemImage: "trash")
            }
        }
    }

    // MARK: - Shortcuts

    private var shortcuts: [(title: String, verses: [Verse])] {
        var found: [(title: String, verses: [Verse])] = []
        if let pack = currentPack { found.append(("\(pack.shortName) so far", currentPackUpToCurrent)) }
        let upToCurrent = versesUpToCurrent()
        if !upToCurrent.isEmpty, upToCurrent.count != found.first?.verses.count {
            found.append(("Everything so far", upToCurrent))
        }
        let starred = favorites.verses(in: visiblePacks)
        if !starred.isEmpty { found.append(("Favourites", starred)) }
        return found
    }

    private var shortcutTiles: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            ForEach(shortcuts, id: \.title) { shortcut in
                shortcutTile(shortcut.title, verses: shortcut.verses)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 2)
        .listRowSeparator(.hidden)
    }

    /// Clearing the selection, in the navigation bar where Mail and Files put it.
    @ViewBuilder
    private var deselectAllButton: some View {
        if !selectedVerseIds.isEmpty {
            Button("Deselect All") {
                selectedVerseIds = []
                HapticEngine.light()
            }
            .buttonStyle(PillButtonStyle())
        }
    }

    private func shortcutTile(_ title: String, verses: [Verse]) -> some View {
        let isOn = selectedVerseIds == Set(verses.map(\.id))
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return Button {
            select(verses)
            HapticEngine.light()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColour.ink)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Text(Wording.verses(verses.count))
                    .font(.footnote)
                    .foregroundStyle(AppColour.grey)
            }
            .multilineTextAlignment(.leading)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 64, maxHeight: .infinity, alignment: .topLeading)
            .background(isOn ? AppColour.quiet : .clear, in: shape)
            .overlay { shape.strokeBorder(isOn ? AppColour.ink : AppColour.fieldLine, lineWidth: 1) }
            .contentShape(shape)
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: - Pack Header Row

    /// The checkbox selects the whole pack; the rest of the row expands it. The
    /// row does the reversible thing and the checkbox the committal one.
    private func packHeaderRow(_ pack: Pack) -> some View {
        let packVerseIds   = Set(pack.verses.map(\.id))
        let selectedInPack = packVerseIds.intersection(selectedVerseIds).count
        let allSelected    = selectedInPack == pack.verses.count && !pack.verses.isEmpty
        let someSelected   = selectedInPack > 0
        let isExpanded     = expandedPackIds.contains(pack.id)

        return HStack(spacing: 0) {
            // ① Checkbox
            Button {
                if allSelected {
                    for verse in pack.verses { selectedVerseIds.remove(verse.id) }
                } else {
                    for verse in pack.verses { selectedVerseIds.insert(verse.id) }
                }
                HapticEngine.light()
            } label: {
                SelectionCircle(isSelected: allSelected, mixed: someSelected && !allSelected, size: 22)
                    .frame(width: 44, height: 56)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(allSelected ? "Deselect all verses in \(pack.name)" : "Select all verses in \(pack.name)")
            .accessibilityValue(allSelected ? "Selected" : packDetail(pack, selected: selectedInPack))

            // ② + ③ Name and chevron — one expand target
            Button {
                if isExpanded { expandedPackIds.remove(pack.id) }
                else          { expandedPackIds.insert(pack.id) }
            } label: {
                PackRowLabel(pack: pack, title: pack.shortName, showsBadge: true,
                             detail: packDetail(pack, selected: selectedInPack)) {
                    DisclosureChevron(isExpanded: isExpanded)
                        .frame(width: 44, height: 56)
                }
                .frame(maxHeight: .infinity)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isExpanded ? "Collapse \(pack.name)" : "Expand \(pack.name) to pick individual verses")
            .accessibilityValue(packDetail(pack, selected: selectedInPack))
        }
    }

    private func packDetail(_ pack: Pack, selected: Int) -> String {
        if selected > 0 { return "\(selected) of \(pack.verses.count) selected" }
        let learnt = pack.verses.filter(learning.isLearnt).count
        let count = Wording.verses(pack.verses.count)
        if learnt == 0 { return count }
        return "\(count) · \(learnt == pack.verses.count ? "all" : "\(learnt)") learnt"
    }

    // MARK: - Verse Row

    /// One line: tick, card number, title, reference. Tapping the row toggles it
    /// in or out of the quiz; the trailing arrow selects everything up to here.
    private func verseRow(_ verse: Verse) -> some View {
        let isSelected = selectedVerseIds.contains(verse.id)
        return Button {
            if isSelected { selectedVerseIds.remove(verse.id) }
            else          { selectedVerseIds.insert(verse.id) }
            HapticEngine.light()
        } label: {
            VerseRowLabel(verse: verse, previewLines: 1, leading: {
                SelectionCircle(isSelected: isSelected)
            }, trailing: {})
            .padding(.vertical, 2)
            // Room for the "up to here" control overlaid at the trailing edge.
            .padding(.trailing, 30)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .trailing) { upToHereButton(verse) }
        .accessibilityLabel("\(verse.spokenHeading)")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: - Span selection

    /// Every visible verse up to and including `verse`, in catalogue order.
    private func versesUpTo(_ verse: Verse) -> [Verse] {
        let all = catalogue
        guard let i = all.firstIndex(where: { $0.id == verse.id }) else { return [] }
        return Array(all[...i])
    }

    /// Everything up to and including the learning cursor. Once every verse is
    /// learnt there is no cursor, and the span is the whole catalogue.
    private func versesUpToCurrent() -> [Verse] {
        guard let current = learning.currentVerse else { return catalogue }
        let all = catalogue
        guard let i = all.firstIndex(where: { $0.srsKey == current.srsKey }) else { return [] }
        return Array(all[...i])
    }

    private var currentPack: Pack? {
        guard let current = learning.currentVerse else { return nil }
        return visiblePacks.first { pack in pack.verses.contains { $0.srsKey == current.srsKey } }
    }

    private var currentPackUpToCurrent: [Verse] {
        guard let current = learning.currentVerse, let pack = currentPack,
              let i = pack.verses.firstIndex(where: { $0.srsKey == current.srsKey }) else { return [] }
        return Array(pack.verses[...i])
    }

    /// Selects everything up to and including this verse, across the whole
    /// catalogue rather than just this pack. A bare glyph rather than a labelled button: on a list this long a label
    /// would be thirty copies of the same sentence.
    private func upToHereButton(_ verse: Verse) -> some View {
        Button {
            select(versesUpTo(verse))
            HapticEngine.light()
        } label: {
            Image(systemName: "arrow.up.to.line")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.tertiary)
                .frame(width: 30, height: 36)
                .minimumTapTarget(visibleSize: 30)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Select all verses up to \(verse.spokenHeading)")
    }

    /// Replaces the selection rather than adding to it: the shortcuts read as
    /// "quiz me on X", so Favourites after Up to Current leaves just the favourites.
    private func select(_ verses: [Verse]) {
        selectedVerseIds = Set(verses.map(\.id))
    }

    // MARK: - Bottom Bar

    private var bottomBar: some View {
        CountActionBar(count: $quizCount, maximum: selectedCount,
                       title: selectedCount == 1 ? "Quiz 1 Verse" : "Start") {
            if savedSession != nil { showOverwriteAlert = true }
            else                   { launchNewSession() }
        }
    }

    // MARK: - Actions

    private func launchNewSession() {
        // Wipe any stale progress so the new session starts clean
        TestSessionViewModel.clearPersistedProgress(for: .custom)

        var verses: [Verse] = []
        for pack in bibleVersion.packs {
            for verse in pack.verses where selectedVerseIds.contains(verse.id) {
                verses.append(verse)
            }
        }
        let session = TestSession(verses: Array(verses.shuffled().prefix(clampedCount)))
        persistSession(session)
        savedSession  = session
        activeSession = session
    }

    private func preselectIfEmpty() {
        guard preselected == nil, selectedVerseIds.isEmpty, savedSession == nil else { return }
        let preset = currentPackUpToCurrent
        let ids = Set((preset.isEmpty ? versesUpToCurrent() : preset).map(\.id))
        selectedVerseIds = ids
        preselected = ids
    }

    private func logLeftWithoutStarting() {
        guard !startedThisVisit, activeSession == nil else { return }
        Analytics.log(.quizSetupLeft(selected: selectedVerseIds.count,
                                     preselected: preselected == selectedVerseIds))
    }

    private func clearSession() {
        savedSession = nil
        UserDefaults.standard.removeObject(forKey: Self.savedSessionKey)
    }

    /// Discards the saved in-progress session and its progress.
    private func dismissSavedSession() {
        clearSession()
        TestSessionViewModel.clearPersistedProgress(for: .custom)
    }

    // MARK: - Persistence

    private func persistSession(_ session: TestSession) {
        UserDefaults.standard.set(session.verses.map(\.id), forKey: Self.savedSessionKey)
    }

    private func loadSavedSession() {
        guard savedSession == nil,
              let ids = UserDefaults.standard.array(forKey: Self.savedSessionKey) as? [Int],
              !ids.isEmpty else { return }
        let idSet = Set(ids)
        var byId: [Int: Verse] = [:]
        for pack in bibleVersion.packs {
            for verse in pack.verses where idSet.contains(verse.id) { byId[verse.id] = verse }
        }
        let ordered = ids.compactMap { byId[$0] }
        if !ordered.isEmpty { savedSession = TestSession(verses: ordered) }
    }

    private func loadPersistedQuizCount() {
        if let saved = UserDefaults.standard.object(forKey: Self.quizCountKey) as? Int, saved >= 1 {
            quizCount = saved
        }
    }
}

#Preview {
    NavigationStack { TestSetupView() }
}
