import SwiftUI

/// The controls `TestSessionView` puts under the card.
///
/// Everything here is a `Button` on purpose: a bare tap target would resign the
/// text field's first responder and dismiss the keyboard mid-verse.

// MARK: - Tile button

/// The 48pt square control tile — hint, mic — in the bottom control band.
struct StudyControlTile: View {
    let systemImage: String
    var tint: Color = .primary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: StudyControlMetrics.buttonSize, height: StudyControlMetrics.buttonSize)
                .systemGlass(in: Circle())
        }
        .buttonStyle(.plain)
    }
}

/// Reveals (or types in) the next hidden word.
struct HintButton: View {
    let action: () -> Void

    var body: some View {
        StudyControlTile(systemImage: "lightbulb") {
            action()
            HapticEngine.light()
        }
        .accessibilityLabel("Reveal next word")
    }
}

/// Entire Verse mode's mic — a full tile, red while listening.
struct DictationTile: View {
    let isListening: Bool
    let action: () -> Void

    var body: some View {
        StudyControlTile(systemImage: isListening ? "mic.fill" : "mic",
                         tint: isListening ? AppColour.wrong : .primary,
                         action: action)
            .accessibilityLabel(isListening ? "Stop dictation" : "Dictate verse")
    }
}

// MARK: - Typing field

/// The single text field first-letter and full-word modes share, with the
/// inline mic on its leading edge and the hint tile beside it.
///
/// The mic takes the slot a decorative "character.cursor.ibeam" glyph used to
/// occupy: the control row (peek, field, hint) has no width for a fourth
/// button, and that glyph was ornament. Entire Verse mode keeps its own larger
/// mic (`DictationTile`) — this field only exists in the two typing modes.
///
/// Typing is scored by the view model; the field only reports a miss, with a
/// haptic and a shake. Only Entire Verse contributes to the session score.
struct RecallInputField: View {
    @ObservedObject var vm: RecallCardViewModel
    let studyMode: StudyMode
    let isListening: Bool
    var isFocused: FocusState<Bool>.Binding
    let onToggleSpeech: () -> Void

    @State private var shakeOffset: CGFloat = 0

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                dictationButton

                if studyMode == .firstLetter {
                    InitialsField(placeholder: studyMode.inputPlaceholder, onInput: acceptInitials)
                        .fixedSize(horizontal: false, vertical: true)
                        .focused(isFocused)
                } else {
                    TextField(studyMode.inputPlaceholder, text: $vm.inputText)
                        .font(.body)
                        .focused(isFocused)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .onChange(of: vm.inputText) { _, value in
                            if !vm.processFullWordInput(value), value.hasSuffix(" ") {
                                miss()
                            }
                        }
                }
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .fieldBox(isFocused: isFocused.wrappedValue)
            .offset(x: shakeOffset)

            HintButton { vm.revealHint() }
        }
    }

    private func acceptInitials(_ text: String) {
        var correct = true
        for letter in text {
            if vm.isCardComplete { break }
            if !vm.processFirstLetterInput(String(letter)) { correct = false }
        }
        if !correct { miss() }
    }

    private func miss() {
        HapticEngine.error()
        triggerShake($shakeOffset)
    }

    private var dictationButton: some View {
        Button(action: onToggleSpeech) {
            Image(systemName: isListening ? "mic.fill" : "mic")
                .font(.system(size: 16))
                .foregroundStyle(isListening ? AppColour.wrong : AppColour.grey)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 22, height: 22)
                .minimumTapTarget(visibleSize: 22)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isListening ? "Stop dictation" : "Dictate verse")
    }
}

/// Initials are commands. Handle each keyboard edit before UIKit inserts it so
/// clearing a SwiftUI text binding can never erase the next keystroke.
private struct InitialsField: UIViewRepresentable {
    let placeholder: String
    let onInput: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.autocapitalizationType = .none
        field.font = AppFont.uiFont(17, .regular, .body)
        field.adjustsFontForContentSizeCategory = true
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        field.placeholder = placeholder
        context.coordinator.onInput = onInput
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var onInput: ((String) -> Void)?

        func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange,
                       replacementString string: String) -> Bool {
            if !string.isEmpty { onInput?(string) }
            return false
        }
    }
}

// MARK: - Action buttons

extension View {
    /// The full-width label shared by the action buttons under the card (Next,
    /// Try Again, Complete, Submit).
    func studyActionLabel(foreground: Color = AppColour.ink,
                          background: Color = AppColour.quiet) -> some View {
        font(.headline)
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(background, in: .rect(cornerRadius: 12, style: .continuous))
    }
}

/// Resets the card for another attempt.
struct TryAgainButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Try Again", systemImage: "arrow.counterclockwise")
                .studyActionLabel()
        }
    }
}

/// Marks the current learning verse complete, which advances the learning cursor.
struct MarkCompleteButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            // Short label: it shares the row with "Try Again", and the checkmark
            // plus its position on the cursor verse carry the meaning.
            Label {
                Text("Complete")
            } icon: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(AppColour.good)
            }
            .studyActionLabel()
        }
    }
}

/// Entire Verse's controls before the answer is checked: mic, hint, Submit.
struct SubmitAnswerRow: View {
    let isListening: Bool
    let canSubmit: Bool
    let onToggleSpeech: () -> Void
    let onHint: () -> Void
    let onSubmit: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            DictationTile(isListening: isListening, action: onToggleSpeech)
            HintButton(action: onHint)
            Button(action: onSubmit) {
                Text("Submit")
                    .studyActionLabel(foreground: canSubmit ? AppColour.onInk : AppColour.grey,
                                      background: canSubmit ? AppColour.ink : AppColour.quiet)
            }
            .disabled(!canSubmit)
        }
    }
}
