import SwiftUI

struct ShareVerseView: View {
    let packs: [SharedPackChoice]
    let onCancel: () -> Void
    let onAdd: (SharedVerseDraft) -> Void

    @State private var referenceText: String
    @State private var translation: String
    @State private var text: String
    @State private var title = ""
    @State private var packID: String
    @FocusState private var focus: Field?

    private enum Field { case reference, title, text }

    private static let newPackID = "new"

    init(pasted: PastedVerse, packs: [SharedPackChoice], onCancel: @escaping () -> Void,
         onAdd: @escaping (SharedVerseDraft) -> Void) {
        self.packs = packs
        self.onCancel = onCancel
        self.onAdd = onAdd
        _referenceText = State(initialValue: pasted.reference?.display ?? "")
        _translation = State(initialValue: pasted.version
            ?? SharedVerseInbox.lastTranslation ?? VerseTranslation.niv)
        _text = State(initialValue: pasted.text)
        let last = SharedVerseInbox.lastPackID
        _packID = State(initialValue: packs.first { $0.id == last }?.id ?? packs.first?.id ?? Self.newPackID)
    }

    private var reference: BibleReference? { BibleReference.parse(referenceText) }

    private var referenceProblem: ReferenceProblem? { BibleReference.problem(in: referenceText) }

    private var trimmedText: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var translationChoices: [String] {
        VerseTranslation.choices.contains(translation) ? VerseTranslation.choices
                                                       : VerseTranslation.choices + [translation]
    }

    var body: some View {
        NavigationStack {
            AppList {
                AppSection {
                    LabelledField(label: "Reference", example: "Rom 8:28", text: $referenceText,
                                  focus: $focus, field: .reference, isWrong: referenceProblem != nil)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .fieldRow()
                    if case .unknownBook(_, let near) = referenceProblem, !near.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(near, id: \.usfm) { book in
                                    Button(book.name) {
                                        referenceText = BibleReference.replacingBook(in: referenceText, with: book)
                                    }
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(AppColour.ink)
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: AppLayout.minimumTapSize)
                                    .overlay { Capsule().strokeBorder(AppColour.line, lineWidth: 1) }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .fieldRow()
                    }
                    if let referenceProblem {
                        Label(referenceProblem.message, systemImage: "exclamationmark.circle.fill")
                            .font(.footnote)
                            .foregroundStyle(AppColour.wrong)
                            .listRowSeparator(.hidden)
                    }
                    choice("Translation", value: VerseTranslation.displayName(translation), selection: $translation) {
                        ForEach(translationChoices, id: \.self) { code in
                            Text(VerseTranslation.displayName(code)).tag(code)
                        }
                    }
                    LabelledField(label: "Verse", example: "Type or paste the verse", text: $text,
                                  focus: $focus, field: .text, keepsExample: true, lines: 3...10)
                        .fieldRow()
                    LabelledField(label: "Title", example: "Optional", text: $title, focus: $focus, field: .title)
                        .textInputAutocapitalization(.words)
                        .fieldRow()
                    choice("Pack", value: packName, selection: $packID) {
                        ForEach(packs) { Text($0.name).tag($0.id) }
                        Text(newPackName).tag(Self.newPackID)
                    }
                    ListNote("Appears when you next open Scripture Memory.")
                        .listRowSeparator(.hidden)
                }
            }
            .onAppear { if referenceText.isEmpty { focus = .reference } }
            .navigationTitle("Add Verse")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: add)
                        .disabled(reference == nil || trimmedText.isEmpty)
                }
            }
        }
    }

    private var newPackName: String { packs.isEmpty ? "New Pack “OYO”" : "New Pack" }

    private var packName: String { packs.first { $0.id == packID }?.name ?? newPackName }

    private func choice<Value: Hashable, Options: View>(_ label: String, value: String, selection: Binding<Value>,
                                                         @ViewBuilder options: () -> Options) -> some View {
        Menu {
            Picker(label, selection: selection, content: options)
        } label: {
            LabelledChoice(label: label, value: value)
        }
        .buttonStyle(.plain)
        .fieldRow()
    }

    private func add() {
        guard let reference else { return }
        let isNew = packID == Self.newPackID
        SharedVerseInbox.lastTranslation = translation
        if !isNew { SharedVerseInbox.lastPackID = packID }
        onAdd(SharedVerseDraft(packID: isNew ? nil : packID, newPackName: isNew ? "OYO" : nil,
                               title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                               text: trimmedText, book: reference.book.name,
                               reference: reference.reference, version: translation))
    }
}
