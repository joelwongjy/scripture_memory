import SwiftUI

/// The streak in full: the flame and count with your best and total,
/// and a month calendar where
/// consecutive days join into one band.
struct StreakView: View {
    @ObservedObject private var streak = StreakStore.shared
    @State private var page: Int? = 0

    var body: some View {
        ScrollView {
            VStack(spacing: AppLayout.spacing) {
                hero
                calendar
            }
            .padding(.horizontal, AppLayout.screenMargin)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .readableColumn()
        }
        .background(AppColour.page)
        .navigationTitle("Streak")
        .bareBackButton()
        .analyticsScreen(.streak)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Hero

    private var hero: some View {
        let count = streak.current
        let lit = streak.isTodayDone
        return VStack(spacing: 28) {
            VStack(spacing: 4) {
                Image(systemName: "flame.fill")
                    .font(AppFont.font(36, .largeTitle))
                    .foregroundStyle(lit ? AppColour.flame : AppColour.line)
                    .symbolEffect(.bounce, options: .nonRepeating, value: count)
                Text("\(count)")
                    .font(AppFont.font(60, .largeTitle, .bold))
                    .monospacedDigit()
                    .foregroundStyle(AppColour.ink)
                    .contentTransition(.numericText())
                Text("day streak")
                    .font(.headline)
                    .foregroundStyle(AppColour.grey)
            }
            .accessibilityElement(children: .combine)
            StatRow(stats: [("best streak", "\(streak.longest)"), ("days active", "\(streak.totalDays)")])
        }
        .padding(.top, 8)
        .padding(.bottom, 16)
    }

    // MARK: - Calendar

    private var calendar: some View {
        let shown = page ?? 0
        let oldest = oldestPage
        return VStack(spacing: 12) {
            HStack {
                Text(month(shown), format: .dateTime.month(.wide).year())
                    .font(.headline)
                    .contentTransition(.numericText())
                Spacer()
                Button { turn(to: shown - 1, oldest: oldest) } label: { RoundSymbol(name: "chevron.left") }
                    .disabled(shown <= oldest)
                    .accessibilityLabel("Previous month")
                Button { turn(to: shown + 1, oldest: oldest) } label: { RoundSymbol(name: "chevron.right") }
                    .disabled(shown >= 0)
                    .accessibilityLabel("Next month")
            }
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(oldest...0, id: \.self) { offset in
                        MonthGrid(month: month(offset), isDone: streak.isDone)
                            .containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $page)
            .scrollIndicators(.hidden)
            .defaultScrollAnchor(.trailing)
        }
        .padding(AppLayout.cardPadding)
        .floatingCard()
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private var thisMonth: Date {
        Calendar.current.dateInterval(of: .month, for: Date())?.start ?? Date()
    }

    private func month(_ offset: Int) -> Date {
        Calendar.current.date(byAdding: .month, value: offset, to: thisMonth) ?? thisMonth
    }

    private var oldestPage: Int {
        guard let first = streak.firstDay,
              let start = Calendar.current.dateInterval(of: .month, for: first)?.start,
              let months = Calendar.current.dateComponents([.month], from: start, to: thisMonth).month else { return 0 }
        return -max(months, 0)
    }

    private func turn(to offset: Int, oldest: Int) {
        withAnimation(AppMotion.repeated) { page = min(max(offset, oldest), 0) }
    }

}

/// One month, a week per row. Practised days are filled; back-to-back practised
/// days in the same row are joined by a band.
private struct MonthGrid: View {
    let month: Date
    let isDone: (Date) -> Bool

    private let cal = Calendar.current
    private let cell: CGFloat = 34

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, s in
                    Text(s)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppColour.grey)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(weeks, id: \.self) { week in
                HStack(spacing: 0) {
                    ForEach(Array(week.enumerated()), id: \.offset) { column, day in
                        dayCell(day, column: column)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    @ViewBuilder
    private func dayCell(_ day: Date?, column: Int) -> some View {
        if let day {
            let done = isDone(day)
            let joinsLeft  = done && column > 0 && isDone(shift(day, -1))
            let joinsRight = done && column < 6 && isDone(shift(day, 1))
            let isToday = cal.isDateInToday(day)
            ZStack {
                // The band: half-width bars toward each practised neighbour.
                HStack(spacing: 0) {
                    Rectangle().fill(joinsLeft ? AppColour.quiet : .clear)
                    Rectangle().fill(joinsRight ? AppColour.quiet : .clear)
                }
                .frame(height: cell)
                Circle()
                    .fill(done ? AppColour.ink : .clear)
                    .frame(width: cell, height: cell)
                if isToday && !done {
                    Circle().strokeBorder(AppColour.ink, lineWidth: 1.5).frame(width: cell, height: cell)
                }
                Text("\(cal.component(.day, from: day))")
                    .font(.subheadline.weight(done ? .bold : .regular))
                    .foregroundStyle(done ? AppColour.onInk : (day > Date() ? AppColour.grey.opacity(0.75) : Color.primary))
            }
            .frame(height: cell)
        } else {
            Color.clear.frame(height: cell)
        }
    }

    private func shift(_ d: Date, _ by: Int) -> Date { cal.date(byAdding: .day, value: by, to: d) ?? d }

    private var weekdaySymbols: [String] {
        let symbols = cal.veryShortWeekdaySymbols
        let first = cal.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    /// The month's days laid out by week, `nil` for the padding before day 1
    /// and after the last day.
    private var weeks: [[Date?]] {
        guard let range = cal.range(of: .day, in: .month, for: month),
              let first = cal.date(from: cal.dateComponents([.year, .month], from: month)) else { return [] }
        let leading = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        var days: [Date?] = Array(repeating: nil, count: leading)
        for d in range { days.append(cal.date(byAdding: .day, value: d - 1, to: first)) }
        while days.count % 7 != 0 { days.append(nil) }
        return stride(from: 0, to: days.count, by: 7).map { Array(days[$0..<$0 + 7]) }
    }

    private var accessibilitySummary: String {
        let all = weeks.flatMap { $0 }.compactMap { $0 }
        let practised = all.filter(isDone)
        return "\(month.formatted(.dateTime.month(.wide).year())): \(practised.count) of \(all.count) days active"
            + (practised.isEmpty ? "" : ", on the " + practised.map { "\(cal.component(.day, from: $0))" }.formatted(.list(type: .and)))
    }
}

#Preview {
    NavigationStack { StreakView() }
}
