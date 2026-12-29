import SwiftUI
import UniformTypeIdentifiers

struct VerseEditorView: View {
    let packID: String?
    let editing: UserVerse?
    let draft: PastedVerse?

    @ObservedObject private var store = UserPackStore.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage("userVerse.lastTranslation.v1") private var lastTranslation = VerseTranslation.niv

    @State private var referenceText = ""
    @State private var translation = VerseTranslation.niv
    @State private var text = ""
    @State private var title = ""
    @State private var autofilled: VerseLookupResult?
    @State private var added = 0
    @State private var selectedID: String?
    @State private var pastedText: String?
    @State private var pasteFailed = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var clipboardRevision = 0
    @State private var confirmDelete = false
    @State private var confirmDiscard = false
    @State private var addedToast: UndoToastState?
    @FocusState private var focus: Field?
    @Environment(\.dynamicTypeSize) private var dynamicType

    private enum Field { case reference, text, title }

    init(packID: String? = nil, editing: UserVerse? = nil, draft: PastedVerse? = nil) {
        self.packID = packID
        self.editing = editing
        self.draft = draft
    }

    private var destination: UserPack? {
        if let packID { return store.pack(id: packID) }
        return selectedID.flatMap { store.pack(id: $0) }
            ?? store.userPacks.first { $0.name == UserPack.defaultName }
            ?? store.userPacks.first
    }

    private var reference: BibleReference? { BibleReference.parse(referenceText) }

    private var trimmedText: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var canSave: Bool {
        reference != nil && !trimmedText.isEmpty && (packID == nil || destination != nil)
    }

    private var hasChanges: Bool {
        if let editing {
            return referenceText != "\(editing.book) \(editing.reference)" || text != editing.text
                || title != editing.title || translation != (editing.version ?? VerseTranslation.niv)
        }
        return !referenceText.trimmingCharacters(in: .whitespaces).isEmpty || !trimmedText.isEmpty
            || !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var translationChoices: [String] {
        VerseTranslation.choices.contains(translation) ? VerseTranslation.choices
                                                       : VerseTranslation.choices + [translation]
    }

    private var duplicate: Bool {
        guard let reference, let pack = destination else { return false }
        let wanted = SRSKey.normalizedReference(reference.reference)
        return pack.verses.contains {
            $0.id != editing?.id && $0.book == reference.book.name && ($0.version ?? VerseTranslation.niv) == translation
                && SRSKey.normalizedReference($0.reference) == wanted
        }
    }

    private var referenceProblem: ReferenceProblem? { BibleReference.problem(in: referenceText) }

    private var bookSuggestions: [BibleBook] {
        if case .unknownBook(_, let near) = referenceProblem { return near }
        guard reference == nil, focus == .reference,
              !referenceText.contains(where: \.isNumber) || referenceText.first?.isNumber == true,
              referenceText.filter(\.isNumber).count <= 1 else { return [] }
        return BibleBooks.matching(prefix: referenceText)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppList {
                    Group {
                        detailsSection
                        verseSection
                        AppSection(footer: "Optional. Shown on the front of the card.") {
                            LabelledField(label: "Title", example: "Christ the Center", text: $title,
                                          focus: $focus, field: .title)
                                .textInputAutocapitalization(.words)
                                .submitLabel(.done)
                                .onSubmit { focus = nil }
                                .fieldRow()
                        }
                        if editing != nil {
                            AppSection {
                                Button("Delete Verse", role: .destructive) { confirmDelete = true }
                            }
                        }
                    }
                }
                .scrollDismissesKeyboard(.interactively)
                .id(added)
                .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .identity))
            }
            .background(AppColour.page)
            .dismissesKeyboardOnTap()
            .undoToast($addedToast)
            .navigationTitle(editing != nil ? "Edit Verse" : added == 0 ? "Add Verse" : "Add Another Verse")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .confirmationDialog("Delete Verse?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete Verse", role: .destructive) {
                    if let editing, let packID { store.deleteVerses([editing.id], in: packID) }
                    dismiss()
                }
            } message: {
                Text("Its review history is deleted too.")
            }
            .onAppear(perform: start)
            .dismissGuard(hasChanges) { confirmDiscard = true }
            .onChange(of: referenceText) { old, new in
                pasteFailed = false
                if focus == .reference, new.count > old.count + 1, let pasted = PastedVerse.share(in: new) {
                    applyPaste(pasted)
                } else {
                    autofill()
                }
            }
            .onChange(of: text) { old, new in
                pasteFailed = false
                if new.count == old.count + 1, new.filter({ $0 == "\n" }).count > old.filter({ $0 == "\n" }).count {
                    text = old
                    focus = nil
                } else if new != autofilled?.text, new != pastedText, new.count > old.count + 1,
                          let pasted = PastedVerse.share(in: new) {
                    applyPaste(pasted)
                } else if editing == nil, old.isEmpty, new.count >= 40, new != autofilled?.text {
                    pastedText = new
                    focus = nil
                }
            }
            .onChange(of: translation) { _, _ in autofill() }
        }
    }

    private var detailsSection: some View {
        AppSection {
            if packID == nil {
                if let destination, store.userPacks.count > 1 {
                    Menu {
                        Picker("Pack", selection: Binding(get: { destination.id }, set: { selectedID = $0 })) {
                            ForEach(store.userPacks) { pack in Text(pack.name).tag(pack.id) }
                        }
                    } label: {
                        LabelledChoice(label: "Pack", value: destination.name)
                    }
                    .buttonStyle(.plain)
                    .fieldRow()
                } else {
                    LabeledContent("Pack", value: destination?.name ?? "OYO (new)")
                }
            }
            LabelledField(label: "Reference", example: "Rom 8:28", text: $referenceText,
                          focus: $focus, field: .reference, isWrong: referenceProblem != nil)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit { focus = nil }
                .fieldRow()
            if !bookSuggestions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(bookSuggestions, id: \.usfm) { book in
                            Button(book.name) { referenceText = BibleReference.replacingBook(in: referenceText, with: book) }
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(AppColour.ink)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 44)
                                .overlay { Capsule().strokeBorder(AppColour.line, lineWidth: 1) }
                                .contentShape(Capsule())
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(1)
                }
                .listRowSeparator(.hidden)
            }
            Menu {
                Picker("Translation", selection: $translation) {
                    ForEach(translationChoices, id: \.self) { code in
                        Text(VerseTranslation.displayName(code)).tag(code)
                    }
                }
            } label: {
                LabelledChoice(label: "Translation", value: VerseTranslation.displayName(translation))
            }
            .buttonStyle(.plain)
            .fieldRow()
            referenceFooter.listRowSeparator(.hidden)
        }
    }

    @ViewBuilder
    private var referenceFooter: some View {
        if let builtIn = alternative, !duplicate {
            Button {
                translation = builtIn.translation
            } label: {
                Text("Use \(VerseTranslation.displayName(builtIn.translation)) from \(builtIn.pack)")
                    .multilineTextAlignment(.leading)
            }
            .font(.footnote.weight(.semibold))
        } else if reference != nil {
            if duplicate {
                Label("Already in this pack", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppColour.hard)
            }
        } else if let problem = referenceProblem {
            Label(problem.message, systemImage: "exclamationmark.circle.fill")
                .foregroundStyle(AppColour.wrong)
        } else if !referenceText.isEmpty {
            ListNote("Try “Rom 8:28”")
        }
    }

    private var alternative: VerseLookupResult? {
        guard let reference, trimmedText.isEmpty else { return nil }
        return VerseLookup.alternative(reference, translation: translation)
    }

    private var bibleAppURL: URL? {
        guard let reference else { return nil }
        return VerseTranslation.bibleAppURL(for: reference, translation: translation)
    }

    private var verseSection: some View {
        AppSection {
            LabelledField(label: "Verse", example: "Type or paste the verse", text: $text,
                          focus: $focus, field: .text, keepsExample: true, lines: 4...14)
                .submitLabel(.done)
                .fieldRow()
            (dynamicType.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12))
                                             : AnyLayout(HStackLayout(spacing: 12))) {
                Button {
                    if let bibleAppURL { openURL(bibleAppURL) }
                } label: {
                    Label("Open in Bible", systemImage: "book")
                        .lineLimit(1)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColour.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(AppColour.page, in: .capsule)
                        .overlay { Capsule().strokeBorder(AppColour.line, lineWidth: 1) }
                        .opacity(bibleAppURL == nil ? 0.4 : 1)
                }
                .buttonStyle(.plain)
                .disabled(bibleAppURL == nil)
                .accessibilityLabel(reference.map { "Find \($0.display) in the Bible app" } ?? "Find in the Bible app")
                PasteButton(supportedContentTypes: [.text, .rtf, .html]) { providers in
                    guard let item = providers.first else { return }
                    // A Bible app may provide rich text without a plain string.
                    if item.canLoadObject(ofClass: NSString.self) {
                        item.loadObject(ofClass: NSString.self) { value, _ in
                            let text = value as? String ?? ""
                            Task { @MainActor in applyPaste(PastedVerse.parse(text)) }
                        }
                    } else {
                        item.loadObject(ofClass: NSAttributedString.self) { value, _ in
                            let text = (value as? NSAttributedString)?.string ?? ""
                            Task { @MainActor in applyPaste(PastedVerse.parse(text)) }
                        }
                    }
                }
                .labelStyle(.titleAndIcon)
                // Recheck the available types when returning from Open in Bible.
                // The system reads the contents only when the user taps Paste.
                .id(clipboardRevision)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { clipboardRevision += 1 }
                }
            }
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .listRowSeparator(.hidden)
            Group {
            if pasteFailed {
                ListNote("Copy the verse text and its reference, then tap Paste again.")
            } else if autofilled?.text == text {
                ListNote("From the app’s \(VerseTranslation.displayName(translation)) text")
            } else if pastedText == text, !trimmedText.isEmpty {
                ListNote(reference == nil ? "Add the reference above to finish the card." : "Check the reference and translation before saving.")
            } else if trimmedText.isEmpty {
                ListNote("Copy a verse with its reference and translation. Tap Paste to fill in all three.")
            }
            }
            .listRowSeparator(.hidden)
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(editing == nil && added > 0 && !hasChanges ? "Done" : "Cancel") {
                if hasChanges { confirmDiscard = true } else { dismiss() }
            }
            .confirmationDialog(editing == nil ? "Discard this verse?" : "Discard your changes?", isPresented: $confirmDiscard) {
                Button(editing == nil ? "Discard Verse" : "Discard Changes", role: .destructive) { dismiss() }
                Button("Keep Editing", role: .cancel) {}
            }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button(editing == nil ? "Add" : "Save", action: save)
                .disabled(!canSave)
        }
    }

    private func start() {
        if let editing {
            referenceText = "\(editing.book) \(editing.reference)"
            text = editing.text
            title = editing.title
            translation = editing.version ?? VerseTranslation.niv
        } else if let draft {
            translation = draft.version ?? lastTranslation
            referenceText = draft.reference?.display ?? ""
            text = draft.text
            pastedText = draft.text
        } else {
            translation = lastTranslation
        }
    }

    private func autofill() {
        let isUntouched = trimmedText.isEmpty || text == autofilled?.text
        guard isUntouched, let reference, let found = VerseLookup.bundled(reference, translation: translation) else {
            if let previous = autofilled {
                if isUntouched { text = "" }
                if title == previous.title { title = "" }
                autofilled = nil
            }
            return
        }
        if title.isEmpty || title == autofilled?.title { title = found.title }
        text = found.text
        autofilled = found
    }

    private func applyPaste(_ pasted: PastedVerse) {
        pasteFailed = pasted.reference == nil && pasted.text.isEmpty
        guard !pasteFailed else { return }
        if let reference = pasted.reference {
            if reference != self.reference, title == autofilled?.title { title = "" }
            referenceText = reference.display
        }
        if let version = pasted.version {
            translation = version == "NIV" ? VerseTranslation.niv : version
        }
        if !pasted.text.isEmpty {
            text = pasted.text
            pastedText = pasted.text
            autofilled = nil
        }
        focus = nil
        HapticEngine.light()
    }

    private func save() {
        guard let reference, canSave else { return }
        let verse = UserVerse(id: editing?.id ?? UserVerse.newID(),
                              title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                              text: trimmedText,
                              book: reference.book.name,
                              reference: reference.reference,
                              version: translation)
        lastTranslation = translation
        if editing != nil, let packID {
            store.updateVerse(verse, in: packID)
            dismiss()
            return
        }
        let target: UserPack
        let isNew = destination == nil
        if let destination {
            target = destination
            store.addVerse(verse, to: destination.id)
        } else {
            target = store.createPack(name: UserPack.defaultName, color: UserPack.colors[0], verses: [verse])
            selectedID = target.id
            Analytics.log(.ownPackCreated(from: .newPack))
        }
        Analytics.log(.ownVerseAdded(source: autofilled?.text == text ? .bundledText
                                     : pastedText == text ? .pasted : .typed))
        HapticEngine.success()
        addedToast = UndoToastState(message: "Added \(reference.display) to \(target.name)") {
            if isNew, store.pack(id: target.id) == target {
                store.deletePack(id: target.id)
                selectedID = nil
            } else {
                store.deleteVerses([verse.id], in: target.id)
            }
            added -= 1
        }
        focus = nil
        withAnimation(AppMotion.content) {
            added += 1
            referenceText = ""
            text = ""
            title = ""
            autofilled = nil
            pastedText = nil
        }
    }
}
