import SwiftUI
import UniformTypeIdentifiers

struct AnkiImportView: View {
    var initialURL: URL? = nil

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var inbox = AnkiFileInbox.shared
    @State private var stage: Stage = .intro
    @State private var choosing = false
    @State private var decks: [AnkiImporter.DeckChoice] = []
    @State private var includeMatches = true
    @State private var showsSkipped = false
    @FocusState private var namingDeck: String?

    private enum Stage {
        case intro
        case reading
        case review(AnkiImportPlan)
        case failed(String)
        case done(AnkiImportSummary)
    }

    private static let types: [UTType] = [
        UTType(filenameExtension: "apkg"), UTType(filenameExtension: "colpkg"),
        .plainText, .commaSeparatedText, .tabSeparatedText,
    ].compactMap { $0 }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Import from Anki")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbar }
        }
        .fileImporter(isPresented: $choosing, allowedContentTypes: Self.types) { result in
            if case .success(let url) = result { read(url) }
        }
        .task {
            if let initialURL { read(initialURL) }
        }
        .onAppear { inbox.openImports += 1 }
        .onDisappear { inbox.openImports -= 1 }
        .onReceive(inbox.$url.compactMap { $0 }) { url in
            inbox.url = nil
            choosing = false
            read(url)
        }
        .interactiveDismissDisabled(isReviewing)
    }

    private var isReviewing: Bool {
        if case .review = stage { return true }
        return false
    }

    @ViewBuilder
    private var content: some View {
        switch stage {
        case .intro:
            intro
        case .reading:
            ProgressView("Reading…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(AppColour.page)
        case .review(let plan):
            review(plan)
        case .failed(let message):
            EmptyMessage(title: "Couldn’t Read This File", symbol: "doc.questionmark", message: message) {
                Button("Choose Another File") { choosing = true }
                    .buttonStyle(InkButtonStyle(fills: false))
            }
            .background(AppColour.page)
        case .done(let summary):
            done(summary)
        }
    }

    private var intro: some View {
        AppList {
            AppSection {
                ScreenIntro(symbol: "square.and.arrow.down", title: "Bring your deck",
                            message: "Your verses and review schedule come with it.")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .listRowSeparator(.hidden)
            }
            AppSection(title: "Export from Anki", footer: "Works with AnkiMobile, AnkiDroid and desktop Anki.") {
                step(1, "Choose your deck, then Export.")
                step(2, "Pick Anki Deck Package, with scheduling.")
                step(3, "Save to Files, then choose it below.")
            }
        }
        .safeAreaInset(edge: .bottom) {
            PrimaryActionButton(title: "Choose File") { choosing = true }
            .padding(.horizontal, AppLayout.screenMargin)
            .padding(.bottom, 8)
        }
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text("\(number)").monospacedDigit().foregroundStyle(AppColour.grey).accessibilityHidden(true)
            Text(text)
        }
    }

    private func review(_ plan: AnkiImportPlan) -> some View {
        AppList {
            ForEach(Array(plan.decks.enumerated()), id: \.offset) { i, deck in
                if i < decks.count { deckSection(deck, choice: $decks[i]) }
            }
            if !plan.matches.isEmpty {
                AppSection(title: plan.matches.count == 1 ? "1 verse already in the app" : "\(plan.matches.count) verses already in the app",
                           footer: "Matching text and translations use the built-in cards. Your newer reviews stay in place.") {
                    Toggle("Keep Anki Progress", isOn: $includeMatches)
                }
            }
            if !plan.skipped.isEmpty {
                AppSection {
                    Button {
                        withAnimation(AppMotion.repeated) { showsSkipped.toggle() }
                    } label: {
                        HStack {
                            Text(plan.skipped.count == 1 ? "1 note could not be read"
                                                         : "\(plan.skipped.count) notes could not be read")
                                .foregroundStyle(AppColour.ink)
                            Spacer(minLength: 8)
                            DisclosureChevron(isExpanded: showsSkipped)
                        }
                    }
                    .accessibilityValue(showsSkipped ? "Expanded" : "Collapsed")
                    if showsSkipped {
                        ForEach(Array(plan.skipped.prefix(50).enumerated()), id: \.offset) { _, front in
                            Text(front.isEmpty ? "Empty note" : front)
                                .font(.subheadline)
                                .foregroundStyle(AppColour.grey)
                                .lineLimit(2)
                        }
                    }
                }
            }
        }
    }

    private func deckSection(_ deck: AnkiImportPlan.Deck, choice: Binding<AnkiImporter.DeckChoice>) -> some View {
        let withProgress = deck.verses.lazy.filter(\.hasProgress).count
        return AppSection(title: deck.name, footer: Wording.verses(deck.verses.count)
            + (withProgress > 0 ? (choice.wrappedValue.keepSchedule ? " · \(withProgress) scheduled" : " · Start fresh") : "")) {
            Toggle("Import as Pack", isOn: choice.include)
            if choice.wrappedValue.include {
                LabelledField(label: "Pack name", example: UserPack.defaultName, text: choice.name,
                              focus: $namingDeck, field: deck.name, keepsExample: true)
                    .textInputAutocapitalization(.words)
                    .fieldRow()
                if withProgress > 0 {
                    Toggle("Use Anki Schedule", isOn: choice.keepSchedule)
                }
                if let first = deck.verses.first {
                    VStack(alignment: .leading, spacing: 2) {
                        Text([first.reference.display, first.version].compactMap { $0 }.joined(separator: " · "))
                        Text(first.text)
                            .font(.subheadline)
                            .foregroundStyle(AppColour.grey)
                            .lineLimit(2)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func done(_ summary: AnkiImportSummary) -> some View {
        AppList {
            AppSection(title: "Imported", footer: "Known cards come up in Daily Review when due.") {
                if summary.versesAdded > 0 {
                    LabeledContent("Verses added", value: "\(summary.versesAdded)")
                    LabeledContent(summary.packsCreated == 1 ? "New pack" : "New packs", value: "\(summary.packsCreated)")
                }
                if summary.matchedBundled > 0 {
                    LabeledContent("Built-in cards matched", value: "\(summary.matchedBundled)")
                }
                LabeledContent("Schedules imported", value: "\(summary.progressCarried)")
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        switch stage {
        case .review(let plan):
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Import") { apply(plan) }
                    .disabled(!decks.contains(where: \.include) && !(includeMatches && !plan.matches.isEmpty))
            }
        case .done:
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        default:
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }

    private func read(_ url: URL) {
        stage = .reading
        let edition = BibleVersion.saved()
        Task {
            let result = await Task.detached(priority: .userInitiated) {
                Result { try AnkiImporter.plan(for: AnkiImport.read(url: url), edition: edition) }
            }.value
            switch result {
            case .success(let plan):
                guard !plan.decks.isEmpty || !plan.matches.isEmpty else {
                    stage = .failed("No notes have a reference like Romans 8:28.")
                    return
                }
                let names = UserPackStore.shared.availableNames(plan.decks.map(\.name))
                decks = names.map { .init(include: true, name: $0) }
                stage = .review(plan)
            case .failure(let error):
                stage = .failed(message(for: error))
            }
        }
    }

    private func message(for error: Error) -> String {
        switch error as? AnkiImportError {
        case .empty:
            return "This deck is empty."
        default:
            return "Export it again as an Anki Deck Package (.apkg)."
        }
    }

    private func apply(_ plan: AnkiImportPlan) {
        let summary = AnkiImporter.apply(plan, decks: decks, includeMatches: includeMatches)
        Analytics.log(.ankiImported(verses: summary.versesAdded, withHistory: summary.progressCarried,
                                    matched: summary.matchedBundled))
        HapticEngine.success()
        stage = .done(summary)
    }
}
