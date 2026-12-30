import SwiftUI

// MARK: - Welcome (Apple-style hero + feature callouts)

struct WelcomeScreen: View {
    var onContinue: () -> Void

    /// On a wide window the hero stays the width of an onboarding sheet.
    private static let columnWidth: CGFloat = 520

    private let heroPacks = [1, 3, 0].compactMap { i in
        let packs = BibleVersion.saved().packs
        return packs.indices.contains(i) ? packs[i] : nil
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                PackFan(packs: heroPacks, width: 170)
                    .padding(.top, 64)
                    .padding(.bottom, 40)

                Text("Welcome to\nScripture Memory")
                    .font(.largeTitle.weight(.bold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 44)

                VStack(alignment: .leading, spacing: 30) {
                    FeatureRow(icon: "text.book.closed.fill",
                               title: "Learn verse by verse",
                               subtitle: "One verse at a time, in order, at your own pace.")
                    FeatureRow(icon: "arrow.triangle.2.circlepath",
                               title: "Review regularly",
                               subtitle: "Verses come back when it's time to review them.")
                    FeatureRow(icon: "person.2.fill",
                               title: "Test each other",
                               subtitle: "Draw random verses together, or prepare for the Scripture Memory Contest.")
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 24)
            }
            .readableColumn(Self.columnWidth)
        }
        .safeAreaInset(edge: .bottom) {
            // Floating, not barred — a hero screen has nothing scrolling under it.
            PrimaryActionButton(title: "Continue", action: onContinue)
                .padding(.horizontal, AppLayout.screenMargin)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .readableColumn(Self.columnWidth)
        }
    }
}

private struct FeatureRow: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(AppColour.ink)
                .frame(width: 42, alignment: .center)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(AppColour.grey)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}
