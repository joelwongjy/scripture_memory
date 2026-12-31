import SwiftUI

struct ContentView: View {
    @AppStorage("hasOnboardedLearning.v1") private var hasOnboarded = false
    @AppStorage(BibleVersion.storageKey)            private var bibleVersion: BibleVersion = .niv84
    @AppStorage(NewCardCap.amountKey)      private var newCapAmount   = NewCardCap.fallback.amount
    @AppStorage(NewCardCap.unitKey)        private var newCapUnit     = NewCardCap.fallback.unit
    /// The two stored halves as the one value the queue builder takes.
    private var newCap: NewCardCap { NewCardCap(amount: newCapAmount, unit: newCapUnit) }
    @AppStorage(NewCardCap.dailyReviewCapKey) private var dailyReviewCap = NewCardCap.dailyReviewCapDefault
    @ObservedObject private var learning  = LearningStore.shared
    @ObservedObject private var packPrefs = PackPreferencesStore.shared
    @Environment(\.scenePhase) private var scenePhase

    /// One cover, enum-driven — two `.fullScreenCover` modifiers on a single view
    /// conflict, so onboarding and widget deep-links share this.
    @State private var cover: ActiveCover?
    @State private var searchText = ""
    @ObservedObject private var tabs = AppTabs.shared
    @State private var widgetSync: Task<Void, Never>?
    @State private var ankiFile: OpenedFile?
    @State private var startingVerse: ActiveCover?

    private enum ActiveCover: Identifiable {
        case onboarding(showsWelcome: Bool)
        case read(pack: Pack, index: Int)
        case review(TestSession)
        var id: String {
            switch self {
            case .onboarding:         return "onboarding"
            case .read(let p, let i): return "read-\(p.id)-\(i)"
            case .review(let s):      return "review-\(s.id)"
            }
        }
    }

    var body: some View {
        tabView
        .fullScreenCover(item: $cover, onDismiss: openStartingVerse) { c in
            Group {
                switch c {
                case .onboarding(let showsWelcome):
                    LearningSetupView(isOnboarding: true,
                                      showsWelcome: showsWelcome,
                                      onComplete: finishOnboarding)
                case .read(let pack, let index):
                    PouchView(pack: pack, startIndex: index)
                case .review(let session):
                    DailyReviewScreen(session: session, onFinished: { cover = nil })
                }
            }
            .closeHaptic()
        }
        .onAppear {
            limitWindowSize()
            syncWidget()
            if !hasOnboarded {
                if hasRestoredProgress {
                    // A reinstall with progress already back from iCloud: there's
                    // nothing to set up, and asking "where have you got to?"
                    // would overwrite the answer we just restored.
                    Analytics.log(.onboardingFinished(start: .restoredFromICloud, bibleVersion: bibleVersion.rawValue))
                    hasOnboarded = true
                } else {
                    // Fresh installs already have onboarding. The Home tip is for upgrades.
                    UserDefaults.standard.set(true, forKey: StudyMode.flashcardsNoticeKey)
                    // Already-studying users skip the "Welcome to the app" hero and
                    // just set their starting point; fresh installs get the full intro.
                    cover = .onboarding(showsWelcome: SRSStore.shared.states.isEmpty)
                }
            }
        }
        // iCloud usually lands a moment *after* first appear on a fresh install.
        // If the onboarding cover is up and progress arrives underneath it, the
        // setup question is moot — take it down.
        .onReceive(NotificationCenter.default.publisher(for: ProgressStorage.didChangeExternally)) { _ in
            if case .onboarding = cover, hasRestoredProgress {
                Analytics.log(.onboardingFinished(start: .restoredFromICloud, bibleVersion: bibleVersion.rawValue))
                hasOnboarded = true
                cover = nil
            }
            syncWidget()
        }
        .onChange(of: learning.learntKeys) { _, _ in syncWidget() }
        .onChange(of: learning.pinnedKey)  { _, _ in syncWidget() }
        // Belt-and-braces: a direct signal so pinning/unpinning always re-syncs the
        // widget, even if the onChange above is missed while the picker sheet is up.
        .onReceive(NotificationCenter.default.publisher(for: .featuredVerseDidChange)) { _ in syncWidget() }
        .onChange(of: bibleVersion)        { _, _ in syncWidget() }
        .onChange(of: hasOnboarded)        { _, done in
            if done { StreakStore.shared.recordToday() }
            syncWidget()
        }
        // Refresh the widget snapshot when leaving/returning — catches streak and
        // due-count changes made during a review session.
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active, hasOnboarded { StreakStore.shared.recordToday() }
            if phase == .background {
                widgetSync?.cancel()
                writeWidget()
            } else if phase == .active {
                syncWidget()
            }
        }
        .onOpenURL { handleDeepLink($0) }
        .sheet(item: $ankiFile) { file in
            AnkiImportView(initialURL: file.url).roomySheetOnMac().closeHaptic()
        }
    }

    private func limitWindowSize() {
        guard Desktop.isMac else { return }
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.sizeRestrictions?.minimumSize = CGSize(width: 480, height: 680)
        }
    }

    private func finishOnboarding() {
        hasOnboarded = true
        guard let verse = learning.currentVerse,
              let pack = packPrefs.visible(from: bibleVersion.packs)
                .first(where: { $0.verses.contains { $0.srsKey == verse.srsKey } }),
              let index = pack.verses.firstIndex(where: { $0.srsKey == verse.srsKey }) else { return }
        startingVerse = .read(pack: pack, index: index)
    }

    private func openStartingVerse() {
        guard let next = startingVerse, cover == nil else { return }
        startingVerse = nil
        if case .read(let pack, _) = next { Analytics.log(.packOpened(pack: pack.name, from: .onboarding)) }
        cover = next
    }

    private struct OpenedFile: Identifiable {
        let url: URL
        var id: URL { url }
    }

    private var packsLabel: some View {
        let packs = packPrefs.visible(from: bibleVersion.packs)
        return Label {
            Text("Packs")
        } icon: {
            if let name = learning.currentVerse?.packName,
               let index = packs.firstIndex(where: { $0.name == name }),
               let cover = TabCover.image(for: packs[index], next: packs.dropFirst(index + 1).first) {
                Image(uiImage: cover)
            } else {
                Image(systemName: "rectangle.stack.fill")
            }
        }
    }

    /// The app's tabs. From iOS 18 search is a tab of its own, which iOS 26
    /// draws as the search button beside the tab bar.
    @ViewBuilder
    private var tabView: some View {
        if #available(iOS 18, *) {
            TabView(selection: $tabs.selected) {
                Tab("Home", systemImage: "house.fill", value: AppTab.home) { NavigationStack { HomeView() }.pageColumn(AppLayout.pageWidth) }
                Tab(value: AppTab.packs) { NavigationStack { PackListView() }.pageColumn(AppLayout.pageWidth) } label: { packsLabel }
                Tab("Quiz", systemImage: "checkmark.circle.fill", value: AppTab.quiz) { NavigationStack { TestSetupView() }.pageColumn(AppLayout.readableWidth) }
                Tab("Settings", systemImage: "gearshape", value: AppTab.settings) { NavigationStack { SettingsView() }.pageColumn(AppLayout.readableWidth) }
                Tab(value: AppTab.search, role: .search) {
                    if Desktop.isMac {
                        NavigationStack { VerseSearchView(searchText: $searchText) }.pageColumn(AppLayout.readableWidth)
                    } else {
                        NavigationStack { VerseSearchView(searchText: $searchText) }
                            .searchable(text: $searchText, prompt: "Search verses")
                    }
                }
            }
            .modifier(SearchOnTabSelection())
        } else {
            TabView(selection: $tabs.selected) {
                NavigationStack { HomeView() }
                    .tabItem { Label("Home", systemImage: "house.fill") }
                    .tag(AppTab.home)
                NavigationStack { PackListView() }
                    .tabItem { packsLabel }
                    .tag(AppTab.packs)
                NavigationStack { TestSetupView() }
                    .tabItem { Label("Quiz", systemImage: "checkmark.circle.fill") }
                    .tag(AppTab.quiz)
                NavigationStack { SettingsView() }
                    .tabItem { Label("Settings", systemImage: "gearshape") }
                    .tag(AppTab.settings)
            }
        }
    }

    /// Anything that only exists once someone has studied — a learning cursor or
    /// a scheduled card. Empty on a true first install.
    private var hasRestoredProgress: Bool {
        !learning.learntKeys.isEmpty || !SRSStore.shared.states.isEmpty
    }

    /// Mirror the current learning verse + streak + due-count + week into the App Group.
    private func syncWidget() {
        widgetSync?.cancel()
        widgetSync = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            writeWidget()
        }
    }

    private func writeWidget() {
        let visible   = packPrefs.visible(from: bibleVersion.packs)
        let displayed = learning.displayed(in: Catalogue.verses(in: visible))
        let today     = Calendar.current.startOfDay(for: Date())
        let upcoming  = (1...WidgetBridge.daysAhead).compactMap { offset in
            Calendar.current.date(byAdding: .day, value: offset, to: today).map { day in
                WidgetBridge.Day(start: day,
                                 streak: StreakStore.shared.current(on: day),
                                 dueToday: dailyQueueSize(packs: visible, now: day),
                                 week: widgetWeek(on: day))
            }
        }
        WidgetBridge.setEdition(bibleVersion.rawValue)
        WidgetBridge.update(verse: displayed?.verse,
                            isPinned: displayed?.isPinned ?? false,
                            streak: StreakStore.shared.current,
                            dueToday: dailyQueueSize(packs: visible),
                            learned: learning.learntKeys.count,
                            week: widgetWeek(on: today),
                            upcoming: upcoming)
    }

    private func widgetWeek(on day: Date) -> [WidgetBridge.WeekDay] {
        StreakStore.shared.thisWeek(on: day).map {
            WidgetBridge.WeekDay(letter: $0.initial, done: $0.done, today: $0.isToday)
        }
    }

    /// Cards due at `now` across active packs — the same number Home shows.
    private func dailyQueueSize(packs: [Pack], now: Date = Date()) -> Int {
        return SRSQueueBuilder.dueSummary(activePacks: SRSStore.shared.activePacks(packs), store: SRSStore.shared,
                                          newCap: newCap, dailyReviewCap: dailyReviewCap,
                                          now: now).total
    }

    private func handleDeepLink(_ url: URL) {
        if url.isFileURL {
            openAnkiFile(url)
            return
        }
        guard url.scheme == "scripturememory" else { return }
        switch url.host {
        case "read":
            Analytics.log(.openedFromWidget(destination: .read))
            openRead(url)
        case "review":
            Analytics.log(.openedFromWidget(destination: .review))
            openReview()
        default:       break
        }
    }

    private func openAnkiFile(_ url: URL) {
        if AnkiFileInbox.shared.openImports > 0 {
            AnkiFileInbox.shared.url = url
            return
        }
        if case .onboarding = cover { return }
        let root = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
        guard let root, root.presentedViewController != nil else {
            ankiFile = OpenedFile(url: url)
            return
        }
        root.dismiss(animated: true) {
            cover = nil
            ankiFile = OpenedFile(url: url)
        }
    }

    /// `scripturememory://read?pack=&book=&ref=` — opens that verse in Read mode.
    private func openRead(_ url: URL) {
        guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }
        let q = comps.queryItems ?? []
        func val(_ n: String) -> String? { q.first(where: { $0.name == n })?.value }
        guard let packName = val("pack"),
              let pack = packPrefs.visible(from: bibleVersion.packs).first(where: { $0.name == packName })
        else { return }
        let idx = pack.verses.firstIndex { $0.book == val("book") && $0.reference == val("ref") } ?? 0
        Analytics.log(.packOpened(pack: pack.name, from: .widget))
        cover = .read(pack: pack, index: idx)
    }

    /// `scripturememory://review` — starts today's review across active packs.
    private func openReview() {
        let active = SRSStore.shared.activePacks(packPrefs.visible(from: bibleVersion.packs))
        guard let session = TestSession.dailyReview(activePacks: active, newCap: newCap,
                                                    dailyReviewCap: dailyReviewCap) else { return }
        TestSessionViewModel.clearPersistedProgress(for: .srs)
        cover = .review(session)
    }
}

private struct SearchOnTabSelection: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.tabViewSearchActivation(.searchTabSelection)
        } else {
            content
        }
    }
}
