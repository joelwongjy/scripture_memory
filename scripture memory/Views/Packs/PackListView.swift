import SwiftUI
import TipKit

private struct NewPersonalPackTip: Tip {
    var title: Text { Text("You can now add OYO packs") }
    var message: Text? { Text("\(Desktop.tap) + and choose New pack.") }
    var options: [TipOption] { MaxDisplayCount(1) }
}

struct PackListView: View {
    @AppStorage(BibleVersion.storageKey) private var bibleVersion: BibleVersion = .niv84
    @ObservedObject private var packPrefs = PackPreferencesStore.shared
    @ObservedObject private var learning  = LearningStore.shared
    @ObservedObject private var favorites = FavoritesStore.shared
    @ObservedObject private var userPacks = UserPackStore.shared
    @AppStorage(PackArrangement.storageKey) private var arrangement: PackArrangement = .packs
    @State private var scrolledPages: Set<PackArrangement> = []
    @State private var bookGlide: CGFloat = 0
    @State private var page: PackArrangement? = PackArrangement.saved()
    @State private var knownPackIDs: [String] = UserPackStore.shared.userPacks.map(\.id)

    @State private var opened:        OpenedPack?       = nil
    @State private var bookSession:   TestSession?      = nil
    @State private var searchText:    String            = ""
    @State private var showOrganizer: Bool              = false
    @State private var tileFrames                       = TileFrames()
    @State private var editing:       EditedPack?       = nil
    @State private var deleting:      UserPack?
    private let addPackTip = NewPersonalPackTip()
    @State private var addingVerse = false
    @State private var importing:     Bool              = false
    @State private var createdPackID: String?           = nil

    private struct EditedPack: Identifiable {
        let packID: String?
        var addsVerse = false
        var id: String { packID ?? "new" }
    }

    /// Where each tile sits on screen.
    private final class TileFrames { var byPack: [String: CGRect] = [:] }

    /// The pack open full screen, from its tile or from a search result.
    private struct OpenedPack: Identifiable {
        let pack: Pack
        var index = 0
        /// Its tile's frame, to fly out of and back into.
        var origin: CGRect?
        var fromSearch = false
        var isBook = false
        var id: String { "\(pack.id)-\(index)" }
    }

    /// Visible packs in the user's custom order (hidden removed).
    private var visiblePacks: [Pack] { packPrefs.visible(from: bibleVersion.packs) }

    /// Name of the pack holding the current stopped verse — badged in the grid so
    /// the user can spot where to resume at a glance.
    private var currentPackName: String? { learning.currentVerse?.packName }

    /// Two columns on a phone; more on a wide window.
    private let columns = [GridItem(.adaptive(minimum: 160), spacing: AppLayout.spacing)]

    // MARK: - Body

    var body: some View {
        MountAfterFirstFrame {
            if searchText.isEmpty {
                pagesWithReview
            } else {
                ScrollView {
                    let results = VerseSearch.results(for: searchText, in: visiblePacks)
                    VerseSearchResultsList(
                        query:   searchText,
                        results: results,
                        onSelect: { result in
                            VerseSearch.logOpened(result, in: results)
                            opened = OpenedPack(pack: result.pack, index: result.verseIndex, fromSearch: true)
                        }
                    )
                }
            }
        }
        .onChange(of: page) { _, page in
            guard let page else { return }
            HapticEngine.light()
            arrangement = page
            if page == .books { Analytics.log(.screenViewed(.books)) }
        }
        .onAppear { if page == .books { Analytics.log(.screenViewed(.books)) } }
        .scrollDismissesKeyboard(.immediately)
        .animation(nil, value: searchText.isEmpty)
        .background(AppColour.page)
        .navigationTitle("Packs")
        .analyticsScreen(.packs)
        .pageBar()
        .toolbar {
            ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
            BarItem(.leading) { titleTabs }
            BarItem(.trailing) {
                HStack(spacing: 8) {
                    Button("Edit") { showOrganizer = true }
                        .buttonStyle(PillButtonStyle())
                        .accessibilityLabel("Edit packs")
                    addMenu
                }
            }
        }
        .alert("Delete \(deleting?.name ?? "this pack")?", isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } }
        ), presenting: deleting) { pack in
            Button("Cancel", role: .cancel) {}
            Button("Delete pack", role: .destructive) { userPacks.deletePack(id: pack.id) }
        } message: { pack in
            Text(pack.deletionMessage)
        }
        .sheet(item: $editing, onDismiss: revealNewPack) { item in
            PackEditorView(packID: item.packID, addsVerseOnOpen: item.addsVerse).roomySheetOnMac().closeHaptic()
        }
        .sheet(isPresented: $addingVerse, onDismiss: revealNewPack) {
            VerseEditorView().roomySheetOnMac().closeHaptic()
        }
        .sheet(isPresented: $importing, onDismiss: revealNewPack) {
            AnkiImportView().roomySheetOnMac().closeHaptic()
        }
        .sheet(isPresented: $showOrganizer) {
            PackOrganizerView(allPacks: bibleVersion.packs).roomySheetOnMac().closeHaptic()
        }
        .modifier(VerseSearchField(text: $searchText))
        // See `HomeView` — index built off the interaction path.
        .task { VerseSearch.prewarm(visiblePacks) }
        .fullScreenCover(item: $opened) { item in
            PouchView(pack: item.pack, startIndex: item.index,
                      shelf: item.origin.map { origin in { tileFrames.byPack[item.pack.id] ?? origin } },
                      animatesPouch: !item.fromSearch,
                      savesPlace: !item.isBook,
                      onPutBack: { withoutPresentationAnimation { opened = nil } })
                .presentationBackground(item.origin == nil ? AnyShapeStyle(AppColour.page)
                                                            : AnyShapeStyle(Color.clear))
        }
    }

    private var pagesWithReview: some View {
        pages.fullScreenCover(item: $bookSession) { session in
            TestSessionView(session: session, onSessionEnded: { bookSession = nil }).closeHaptic()
        }
    }

    private var pages: some View {
        GeometryReader { geo in
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    pageScroll(.packs, in: geo) { _ in
                        TipView(addPackTip)
                            .tipViewStyle(PanelTipStyle())
                            .tipBackground(Color.clear)
                            .tipCornerRadius(AppLayout.boxRadius)
                            .padding(.horizontal, AppLayout.screenMargin)
                            .padding(.top, Desktop.isMac ? 8 : 0)
                        packGrid
                    }
                    pageScroll(.books, in: geo) { scroller in
                        BookList(packs: visiblePacks, scroller: scroller, glide: $bookGlide, onOpen: openFromBook) { book, verses, isLearntReview in
                            bookSession = .book(book, verses: verses, isLearntReview: isLearntReview)
                        }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .defaultScrollAnchor(PackArrangement.saved() == .books ? .trailing : .leading)
            .scrollPosition(id: $page)
            .scrollIndicators(.never)
            .ignoresSafeArea(.container)
            .overlay(alignment: .top) {
                AppColour.page
                    .overlay(alignment: .bottom) { AppColour.rule.frame(height: 1) }
                    .frame(height: geo.safeAreaInsets.top)
                    .offset(y: -geo.safeAreaInsets.top)
                    .ignoresSafeArea(.container, edges: .horizontal)
                    .opacity(scrolledPages.contains(page ?? .packs) ? 1 : 0)
                    .animation(AppMotion.repeated, value: scrolledPages)
                    .allowsHitTesting(false)
            }
        }
    }

    private func pageScroll(_ id: PackArrangement, in geo: GeometryProxy,
                            @ViewBuilder content: @escaping (ScrollViewProxy) -> some View) -> some View {
        ScrollViewReader { scroller in
            ScrollView { content(scroller) }
                .onScrolled { isScrolled in
                    if isScrolled { scrolledPages.insert(id) } else { scrolledPages.remove(id) }
                }
                .contentMargins(.top, geo.safeAreaInsets.top, for: .automatic)
                .contentMargins(.bottom, geo.safeAreaInsets.bottom, for: .automatic)
                .contentMargins(.leading, geo.safeAreaInsets.leading, for: .automatic)
                .contentMargins(.trailing, geo.safeAreaInsets.trailing, for: .automatic)
                .defaultScrollAnchor(.top)
                .scrollClipDisabled(id == .books)
                .offset(y: id == .books ? bookGlide : 0)
                .onChange(of: createdPackID) { _, created in
                    guard id == .packs, let created else { return }
                    withAnimation(AppMotion.repeated) { scroller.scrollTo(created, anchor: .center) }
                    createdPackID = nil
                }
        }
        .frame(width: geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing,
               height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)
        .accessibilityHidden(page != id)
        .id(id)
    }

    private var addMenu: some View {
        Menu {
            Button {
                addingVerse = true
            } label: {
                Label("Add verse", systemImage: "plus")
            }
            Button {
                editing = EditedPack(packID: nil)
            } label: {
                Label("New pack", systemImage: "rectangle.stack.badge.plus")
            }
            Button {
                importing = true
            } label: {
                Label("Import from Anki", systemImage: "square.and.arrow.down")
            }
        } label: {
            Image(systemName: "plus")
        }
        .menuStyle(.button)
        .buttonStyle(RoundButtonStyle(size: AppLayout.barButtonSize))
        .accessibilityLabel("Add pack or verse")
        .simultaneousGesture(LongPressGesture(minimumDuration: 0).onEnded { _ in
            addPackTip.invalidate(reason: .actionPerformed)
        })
    }

    /// The pack grid, with the favourites collection leading it when the user has
    /// starred anything. It's presented as a pack rather than a separate screen so
    /// everything a pack can do — read, review, shuffle — works on it unchanged.
    private var packGrid: some View {
        let packs = visiblePacks
        let split = packs.firstIndex(where: \.isUserMade)
            .flatMap { i in packs[i...].allSatisfy(\.isUserMade) ? i : nil }
        return LazyVGrid(columns: columns, spacing: AppLayout.spacing) {
            if let favorites = favorites.pack(in: packs) {
                packTile(favorites)
            }
            ForEach(packs[..<(split ?? packs.count)]) { pack in
                packTile(pack)
            }
            if let split {
                Section {
                    ForEach(packs[split...]) { pack in
                        packTile(pack)
                    }
                } header: {
                    ListHeading("Your packs")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, AppLayout.spacing)
                }
            }
        }
        .padding(.horizontal, AppLayout.screenMargin)
        .padding(.vertical, 12)
    }

    private var titleTabs: some View {
        TitleTabs(options: PackArrangement.allCases.map { ($0.rawValue, $0) },
                  selection: Binding(get: { page ?? .packs }, set: { page = $0 }))
    }

    private func openFromBook(_ book: Pack, _ index: Int, _ source: Pack) {
        Analytics.log(.packOpened(pack: source.name, from: .books))
        opened = OpenedPack(pack: book, index: index, fromSearch: true, isBook: true)
    }

    private func revealNewPack() {
        let known = Set(knownPackIDs)
        knownPackIDs = userPacks.userPacks.map(\.id)
        guard let new = userPacks.userPacks.last(where: { !known.contains($0.id) }) else { return }
        page = .packs
        createdPackID = new.name
    }

    private func packTile(_ pack: Pack) -> some View {
        Button {
            guard !pack.verses.isEmpty else {
                if let id = pack.userPackID { editing = EditedPack(packID: id, addsVerse: true) }
                return
            }
            let index = PackPositions.startIndex(for: pack, currentKey: learning.currentKey)
            Analytics.log(.packOpened(pack: pack.name, from: .shelf))
            guard !AppMotion.reduceMotion,
                  let origin = tileFrames.byPack[pack.id] else {
                opened = OpenedPack(pack: pack, index: index)
                return
            }
            withoutPresentationAnimation {
                opened = OpenedPack(pack: pack, index: index, origin: origin)
            }
        } label: {
            PackCover(pack: pack, isCurrentPack: pack.name == currentPackName)
        }
        .buttonStyle(CardButtonStyle())
        .id(pack.id)
        .contextMenu {
            if let id = pack.userPackID {
                Button {
                    editing = EditedPack(packID: id, addsVerse: true)
                } label: {
                    Label("Add verse", systemImage: "plus")
                }
                Button {
                    editing = EditedPack(packID: id)
                } label: {
                    Label("Edit pack", systemImage: "pencil")
                }
                Button(role: .destructive) {
                    deleting = userPacks.pack(id: id)
                } label: {
                    Label("Delete pack", systemImage: "trash")
                }
            }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { tileFrames.byPack[pack.id] = $0 }
        .opacity(opened?.origin != nil && opened?.pack.id == pack.id ? 0 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(pack.verses.count == 1 ? "\(pack.name), 1 verse" : "\(pack.name), \(pack.verses.count) verses")
        .accessibilityValue(pack.verses.contains { $0.srsKey == learning.currentVerse?.srsKey } ? "Current pack" : "")
        .accessibilityAddTraits(.isButton)
    }
}

/// Presents or dismisses a full-screen cover without the system's slide, for a
/// cover that animates its own way in and out.
private func withoutPresentationAnimation(_ body: () -> Void) {
    var t = Transaction()
    t.disablesAnimations = true
    withTransaction(t, body)
}

#Preview {
    NavigationStack { PackListView() }
}

/// Search lives in its own tab from iOS 18; before that, it's pinned under the
/// Packs title.
private struct VerseSearchField: ViewModifier {
    @Binding var text: String

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content
        } else {
            content.searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always),
                               prompt: "Search verses")
        }
    }
}
