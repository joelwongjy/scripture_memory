import SwiftUI

struct GroupCard: View {
    let packs: [Pack]
    let onContest: () -> Void
    let onDraw: () -> Void

    @ObservedObject private var contest = ContestStore.shared

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Test each other")
                .font(.title2.weight(.bold))
                .accessibilityAddTraits(.isHeader)
                .padding(.leading, 4)
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
            layout {
                tile("Verse Draw", detail: "Pick any verse from a pack", action: onDraw) { PackFan(packs: packs) }
                tile("Scripture Memory Contest", detail: contestDetail, action: onContest) { TestPaper() }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var contestDetail: String {
        guard let test = contest.test else { return "Write 15 from memory" }
        return "\(Wording.verses(test.keys.count)), up to \(test.upTo.replacingOccurrences(of: " ", with: "\u{00A0}"))"
    }

    private func tile(_ title: String, detail: String, action: @escaping () -> Void,
                      @ViewBuilder art: () -> some View) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                art()
                    .frame(maxWidth: .infinity, minHeight: 92)
                    .padding(.bottom, 10)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(AppColour.ink)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(AppColour.grey)
                Spacer(minLength: 0)
            }
            .multilineTextAlignment(.leading)
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .floatingCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityElement(children: .combine)
    }
}
