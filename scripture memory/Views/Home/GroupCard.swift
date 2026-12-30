import SwiftUI

struct GroupCard: View {
    let onContest: () -> Void
    let onDraw: () -> Void

    @ObservedObject private var contest = ContestStore.shared

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Test each other")
                .font(.title2.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: AppLayout.spacing)) : AnyLayout(HStackLayout(spacing: AppLayout.spacing))
            layout {
                tile("Verse Draw", detail: "A random verse from any pack", action: onDraw) { VerseCardFan() }
                tile("Scripture Memory Contest", detail: contestDetail, action: onContest) { TestPaper() }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var contestDetail: String {
        guard let test = contest.test else { return "Write 15 from memory" }
        if test.coversEverything { return "\(Wording.verses(test.keys.count)), all packs" }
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
