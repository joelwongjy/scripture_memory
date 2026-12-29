import SwiftUI

/// How many of the selected verses to quiz, set like the Move goal in Fitness:
/// the count between a minus and a plus button. Tapping the count types an
/// exact number, with All above the keyboard.
struct QuizCountPicker: View {
    @Binding var count: Int
    /// The number of verses selected; the count stays within 1...maximum.
    let maximum: Int

    @State private var draft = ""
    @FocusState private var typing: Bool

    private var upperBound: Int { max(1, maximum) }
    private var clampedCount: Int { clamp(count) }
    private func clamp(_ n: Int) -> Int { max(1, min(n, upperBound)) }

    var body: some View {
        HStack(spacing: 4) {
            stepButton("minus", label: "Fewer verses", enabled: clampedCount > 1) { set(clampedCount - 1) }
            VStack(spacing: 0) {
                TextField("\(clampedCount)", text: $draft)
                    .keyboardType(.numberPad)
                    .textContentType(nil)
                    .autocorrectionDisabled()
                    .focused($typing)
                    .multilineTextAlignment(.center)
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
                    .frame(minWidth: 56)
                    .accessibilityLabel("Verses to quiz")
                    .accessibilityValue("\(clampedCount) of \(maximum)")
                Text(clampedCount == upperBound ? "all" : "of \(maximum)")
                    .font(.caption)
                    .foregroundStyle(AppColour.grey)
                    .accessibilityHidden(true)
            }
            .fixedSize()
            stepButton("plus", label: "More verses", enabled: clampedCount < upperBound) { set(clampedCount + 1) }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                if typing {
                    Button("All \(maximum)") {
                        draft = "\(upperBound)"
                        typing = false
                    }
                    Spacer()
                    Button("Done") { typing = false }
                        .fontWeight(.semibold)
                }
            }
        }
        .onAppear { draft = "\(clampedCount)" }
        .onChange(of: clampedCount) { _, new in if !typing { draft = "\(new)" } }
        .onChange(of: typing) { _, now in
            if now {
                draft = ""
            } else {
                if let n = Int(draft) { set(n) }
                draft = "\(clampedCount)"
            }
        }
        .onChange(of: draft) { _, new in
            let digits = String(new.filter(\.isNumber).prefix(4))
            if digits != new { draft = digits }
            // Start doesn't end editing, so the count has to follow each digit.
            if typing, let n = Int(digits) { count = clamp(n) }
        }
    }

    private func stepButton(_ symbol: String, label: String, enabled: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(AppColour.ink)
                .frame(width: 44, height: 44)
                .overlay { Circle().strokeBorder(AppColour.line, lineWidth: 1) }
                .contentShape(Circle())
                .opacity(enabled ? 1 : 0.3)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func set(_ n: Int) {
        let new = clamp(n)
        guard new != clampedCount else { return }
        withAnimation(AppMotion.content) { count = new }
        HapticEngine.light()
    }
}
