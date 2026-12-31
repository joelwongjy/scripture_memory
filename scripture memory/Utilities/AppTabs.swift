import SwiftUI

enum AppTab: CaseIterable {
    case home, packs, quiz, search, settings

    var title: String {
        switch self {
        case .home:     "Home"
        case .packs:    "Packs"
        case .quiz:     "Quiz"
        case .search:   "Search"
        case .settings: "Settings"
        }
    }

    var key: KeyEquivalent {
        switch self {
        case .home:     "1"
        case .packs:    "2"
        case .quiz:     "3"
        case .search:   "f"
        case .settings: ","
        }
    }
}

@MainActor
final class AppTabs: ObservableObject {
    static let shared = AppTabs()
    @Published var selected = AppTab.home
}

struct TabCommands: Commands {
    var body: some Commands {
        CommandGroup(replacing: .appSettings) { button(.settings, title: "Settings…") }
        CommandMenu("Go") {
            ForEach([AppTab.home, .packs, .quiz, .search], id: \.self) { button($0, title: $0.title) }
        }
    }

    private func button(_ tab: AppTab, title: String) -> some View {
        Button(title) { AppTabs.shared.selected = tab }
            .keyboardShortcut(tab.key)
    }
}
