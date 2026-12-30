import SwiftUI

struct StreakBadge: View {
    @ObservedObject private var streak = StreakStore.shared
    @AppStorage("streak.shown.v1") private var shown = -1
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let count = streak.current
        let lit = streak.isTodayDone
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .foregroundStyle(lit ? AppColour.flame : AppColour.fieldLine)
                .symbolEffect(.bounce, options: .nonRepeating, value: shown)
            Text("\(shown < 0 || count < shown ? count : shown)")
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(.primary)
                .contentTransition(.numericText())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lit || count == 0 ? "\(count) day streak" : "\(count) day streak, open the app today to keep it")
        .accessibilityHint("Shows your streak")
        .task(id: scenePhase == .active ? count : nil) {
            guard scenePhase == .active, shown != count else { return }
            guard shown >= 0, count > shown else { shown = count; return }
            try? await Task.sleep(for: .seconds(0.7))
            guard !Task.isCancelled else { return }
            withAnimation(AppMotion.content) { shown = count }
        }
    }
}
