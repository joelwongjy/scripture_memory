import SwiftUI

/// Four grading buttons (Again / Hard / Good / Easy) shown after a card is
/// finished in an SRS session. A tap rates the card and moves on, as in Anki;
/// Undo in the top bar takes a rating back.
///
/// - The **selected** grade, a rating already given this session, is filled
///   with its colour.
/// - The **suggested** grade is outlined and carries a "Suggested" tag above
///   it. `suggested` is `nil` in the typing modes, where typos make a
///   performance-based suggestion unreliable; then no tag shows.
struct SRSGradingButtons: View {

    let state:     SRSCardState
    let suggested: SRSGrade?
    let selected:  SRSGrade?
    let now:       Date
    let onPick:    (SRSGrade) -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(SRSGrade.allCases, id: \.self) { grade in
                gradeButton(grade)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        // Headroom so the "Suggested" tag can sit above its button without clipping.
        .padding(.top, 16)
    }

    private func gradeButton(_ grade: SRSGrade) -> some View {
        let isSuggested = (grade == suggested)
        let isSelected  = (grade == selected)
        let label = predictedIntervalLabel(state: state, grade: grade, now: now)
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return Button {
            HapticEngine.light()
            onPick(grade)
        } label: {
            VStack(spacing: 2) {
                Text(grade.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(textColor(grade: grade, selected: isSelected, suggested: isSuggested))
                Text(label)
                    .font(.footnote.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(textColor(grade: grade, selected: isSelected, suggested: isSuggested).opacity(0.85))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            // Filled only when this grade is the current selection.
            .background(shape.fill(isSelected ? color(for: grade) : AppColour.quiet))
            // Outline marks the suggestion when it isn't (also) the filled selection.
            .overlay(shape.strokeBorder(isSuggested && !isSelected ? color(for: grade) : .clear, lineWidth: 2))
            // "Suggested" tag straddling the top edge of the recommended button.
            .overlay(alignment: .top) {
                if isSuggested { suggestedTag(color: color(for: grade)) }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(grade.displayName)
        .accessibilityValue(isSuggested ? "\(label), suggested" : label)
    }

    /// A small pill anchored to the top edge of the suggested button. The
    /// background-coloured ring makes it read as a tag sitting on the button.
    private func suggestedTag(color: Color) -> some View {
        Text("Suggested")
            .font(.caption2.weight(.bold))
            .foregroundStyle(AppColour.onInk)
            .fixedSize()
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(color))
            .overlay(Capsule().stroke(AppColour.page, lineWidth: 1.5))
            .offset(y: -12)
    }

    private func color(for grade: SRSGrade) -> Color {
        switch grade {
        case .again: return AppColour.wrong
        case .hard:  return AppColour.flame
        case .good:  return AppColour.good
        case .easy:  return ReviewColor.new
        }
    }

    private func textColor(grade: SRSGrade, selected: Bool, suggested: Bool) -> Color {
        if selected  { return AppColour.onInk }            // filled selection
        if suggested { return color(for: grade) } // outlined recommendation
        return .primary
    }
}
