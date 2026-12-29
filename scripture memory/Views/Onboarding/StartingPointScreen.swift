import SwiftUI

// MARK: - Starting-point picker (pack list → exact verse)

struct StartingPointScreen: View {
    let packs:   [Pack]
    let ordered: [Verse]
    var isOnboarding: Bool
    var onPick:   (Verse) -> Void
    var onCancel: () -> Void

    /// The starting point the user has tapped but not yet confirmed. Seeded from
    /// the existing progress so re-opening shows the current pick.
    @State private var pending: Verse?
    @State private var confirmsMoveBack = false

    init(packs: [Pack], ordered: [Verse], isOnboarding: Bool, currentKey: String?,
         onPick: @escaping (Verse) -> Void, onCancel: @escaping () -> Void) {
        self.packs        = packs
        self.ordered      = ordered
        self.isOnboarding = isOnboarding
        self.onPick       = onPick
        self.onCancel     = onCancel
        _pending = State(initialValue: ordered.first { $0.srsKey == currentKey })
    }

    var body: some View {
        AppList {
            AppSection {
                Button {
                    guard let first = ordered.first else { return }
                    pending = first
                    HapticEngine.light()
                } label: {
                    HStack {
                        Text("Start from the beginning")
                            .fontWeight(.medium)
                            .foregroundStyle(AppColour.ink)
                        Spacer()
                        Radio(isOn: isSelected(ordered.first))
                    }
                }
                .accessibilityAddTraits(isSelected(ordered.first) ? .isSelected : [])
            }

            // The first verse is represented by "Start from the beginning" above
            // (which carries its own check), so a pack is only badged for a
            // specific, non-first verse — otherwise both would show a check.
            PackVersePicker(packs: packs,
                            selectedKey: pending?.srsKey == ordered.first?.srsKey ? nil : pending?.srsKey,
                            header: "Or pick the verse you’re learning next",
                            note: "Verses before it are marked as learnt.") { pending = $0 }
        }
        .navigationTitle(isOnboarding ? "Your Starting Point" : "Current Verse")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) { confirmBar }
        .toolbar {
            if !isOnboarding {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onCancel() }
                }
            }
        }
    }

    private var confirmBar: some View {
        BottomActionBar {
            PrimaryActionButton(title: pending.map { "Start at \($0.book) \($0.reference)" } ?? "Choose a Verse",
                                isEnabled: pending != nil) {
                guard let pending else { return }
                HapticEngine.light()
                if unlearnt(by: pending) > 0 { confirmsMoveBack = true } else { onPick(pending) }
            }
            .alert(pending.map { "Move back to \($0.book) \($0.reference)?" } ?? "", isPresented: $confirmsMoveBack, presenting: pending) { verse in
                Button("Cancel", role: .cancel) {}
                Button("Move Back", role: .destructive) { onPick(verse) }
            } message: { verse in
                Text("\(Wording.verses(unlearnt(by: verse))) will be marked as not learnt.")
            }
        }
    }

    private func unlearnt(by verse: Verse) -> Int {
        guard let i = ordered.firstIndex(where: { $0.srsKey == verse.srsKey }) else { return 0 }
        return ordered[i...].filter(LearningStore.shared.isLearnt).count
    }

    private func isSelected(_ verse: Verse?) -> Bool {
        guard let verse, let pending else { return false }
        return verse.srsKey == pending.srsKey
    }

}
