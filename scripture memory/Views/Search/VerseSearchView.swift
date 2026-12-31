import SwiftUI

/// The Search tab: every visible verse, searched with the system field. On
/// iOS 26 the tab bar turns into that field at the bottom of the screen.
struct VerseSearchView: View {
    @AppStorage(BibleVersion.storageKey) private var bibleVersion: BibleVersion = .niv84
    @ObservedObject private var packPrefs = PackPreferencesStore.shared

    @Binding var searchText: String
    @FocusState private var isSearching: Bool
    @State private var opened: OpenedVerse?

    private struct OpenedVerse: Identifiable {
        let pack: Pack
        let index: Int
        var id: String { "\(pack.id)-\(index)" }
    }

    private var visiblePacks: [Pack] { packPrefs.visible(from: bibleVersion.packs) }

    var body: some View {
        let results = VerseSearch.results(for: searchText, in: visiblePacks)
        AppList {
            Group {
                VerseSearchSections(query: searchText, results: results) {
                    VerseSearch.logOpened($0, in: results)
                    opened = OpenedVerse(pack: $0.pack, index: $0.verseIndex)
                }
            }
        }
        .overlay {
            if searchText.isEmpty {
                EmptyMessage(title: "Search verses", symbol: "magnifyingglass",
                             message: "Find a verse by its words, reference or title.")
            } else if results.isEmpty {
                VerseSearchNoResults(query: searchText)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if Desktop.isMac { searchBar }
        }
        .scrollDismissesKeyboard(.immediately)
        .tabTitle("Search")
        .analyticsScreen(.search)
        .task(id: searchText) {
            guard !searchText.isEmpty else { return }
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            Analytics.log(.searchPerformed(results: results.count))
            if results.isEmpty { Analytics.log(.searchFoundNothing) }
        }
        .task { VerseSearch.prewarm(visiblePacks) }
        .fullScreenCover(item: $opened) { item in
            PouchView(pack: item.pack, startIndex: item.index, animatesPouch: false)
                .presentationBackground(AppColour.page)
        }
    }

    private var searchBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .fontWeight(.semibold)
                .foregroundStyle(AppColour.ink)
                .accessibilityHidden(true)
            TextField("Search verses", text: $searchText,
                      prompt: Text("Words, reference or title").foregroundStyle(AppColour.grey))
                .textFieldStyle(.plain)
                .foregroundStyle(AppColour.ink)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($isSearching)
            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(AppColour.grey)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .font(.body)
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
        .fieldBox(isFocused: isSearching)
        .contentShape(.rect)
        .onTapGesture { isSearching = true }
        .padding(.horizontal, AppLayout.screenMargin)
        .padding(.vertical, 8)
        .background(AppColour.page)
        .onAppear { isSearching = true }
    }
}
