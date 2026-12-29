import SwiftUI

struct GroupCard: View {
    let onContest: () -> Void
    let onDraw: () -> Void

    @ObservedObject private var contest = ContestStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Test Each Other")
                .font(.title3.weight(.bold))
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 20)
            VStack(spacing: 0) {
                row("Verse Draw", detail: "Open a pack and pick any verse", symbol: "rectangle.on.rectangle.angled",
                    action: onDraw)
                Divider().padding(.leading, AppLayout.panelPadding)
                row("Scripture Memory Contest", detail: contestDetail, symbol: "list.number", action: onContest)
            }
            .groupedPanel()
        }
    }

    private var contestDetail: String {
        guard let test = contest.test else { return "Set a written test" }
        return "\(Wording.verses(test.keys.count)), up to \(test.upTo)"
    }

    private func row(_ title: String, detail: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
                    .frame(minWidth: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                RowChevron()
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, AppLayout.panelPadding)
            .padding(.vertical, AppLayout.panelRowPadding)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}
