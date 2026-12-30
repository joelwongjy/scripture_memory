import WidgetKit
import SwiftUI

// MARK: - Timeline

struct VerseEntry: TimelineEntry {
    let date:     Date
    let verse:    WidgetVerse?
    /// True when `verse` is a user-pinned spotlight (vs the live cursor).
    let isPinned: Bool
    let streak:   Int
    let dueToday: Int
    let learned:  Int
    let week:     [SharedStore.WeekDay]
}

struct VerseProvider: TimelineProvider {
    func placeholder(in context: Context) -> VerseEntry {
        VerseEntry(date: Date(), verse: VerseLibrary.allVerses.first, isPinned: false,
                   streak: 0, dueToday: 0, learned: 0, week: [])
    }

    func getSnapshot(in context: Context, completion: @escaping (VerseEntry) -> Void) {
        completion(resolve(on: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VerseEntry>) -> Void) {
        completion(Timeline(entries: SharedStore.entryDates().map(resolve), policy: .after(nextRefresh())))
    }

    /// The widget mirrors whatever the app is featuring — a pinned verse or the
    /// live cursor — both chosen in-app, so the widget itself has no configuration.
    private func resolve(on date: Date) -> VerseEntry {
        let snap  = SharedStore.snapshot()?.on(date)
        let verse = snap?.featuredVerse ?? VerseLibrary.allVerses.first
        return VerseEntry(date: date, verse: verse, isPinned: snap?.isPinned ?? false,
                          streak: snap?.streak ?? 0, dueToday: snap?.dueToday ?? 0,
                          learned: snap?.learned ?? 0, week: snap?.week ?? [])
    }
}

/// When to ask for a fresh timeline. The app reloads the widgets whenever what
/// they show changes, and the timeline already holds the coming midnights; this
/// re-poll is only a safety net.
private func nextRefresh() -> Date {
    Calendar.current.date(byAdding: .hour, value: 6, to: Date()) ?? Date().addingTimeInterval(21_600)
}

// MARK: - Appearance

/// Adaptive parchment background — matches the app's flashcards.
private let ink = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.95, alpha: 1) : UIColor(white: 0.13, alpha: 1) })
private let grey = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.65, alpha: 1) : UIColor(white: 0.415, alpha: 1) })
private let onInk = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.13, alpha: 1) : .white })
private let good = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.36, green: 0.77, blue: 0.54, alpha: 1) : UIColor(red: 0.12, green: 0.5, blue: 0.31, alpha: 1) })
private let flame = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 1, green: 0.57, blue: 0.28, alpha: 1) : UIColor(red: 0.91, green: 0.35, blue: 0.05, alpha: 1) })

private let parchment = Color(uiColor: UIColor { tc in
    tc.userInterfaceStyle == .dark
        ? UIColor(white: 0.13, alpha: 1)
        : UIColor(red: 0.98, green: 0.965, blue: 0.94, alpha: 1)
})

// MARK: - View

struct VerseEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: VerseEntry

    var body: some View {
        Group {
            if let v = entry.verse {
                content(v).widgetURL(v.deepLinkURL)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Scripture Memory")
                        .font(.custom(AppFont.family, fixedSize: 11).weight(.semibold))
                        .foregroundStyle(grey)
                    Text("Open the app to set the verse you're learning.")
                        .font(.system(.footnote, design: .serif))
                        .foregroundStyle(grey)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(parchment, for: .widget)
    }

    /// Mirrors the app's read-mode flashcard: title (bold serif) → reference
    /// (secondary) → verse (serif) → pack label (caption, bottom).
    ///
    /// Sizes sit on the iOS text-style ladder rather than being numbers that
    /// looked right. 11pt is Apple's floor for legibility at arm's length, so
    /// it's where the *chrome* sits — the verse and its reference are the things
    /// being read and are sized above it.
    ///
    /// The title is deliberately close to the verse rather than towering over it:
    /// at `title3` it was the loudest thing on a medium widget, when what the
    /// widget is for is the verse. Bold serif already separates it.
    @ViewBuilder
    private func content(_ v: WidgetVerse) -> some View {
        switch family {
        case .systemSmall:
            cardLayout(v, titleSize: 14, refSize: 12, verseSize: 12, packSize: 11,
                       gap1: 2, gap2: 4, verseSpacing: 1.5, titleLines: 2)
        case .systemLarge:
            largeContent(v)
        default: // systemMedium
            cardLayout(v, titleSize: 17, refSize: 14, verseSize: 15, packSize: 11,
                       gap1: 3, gap2: 6, verseSpacing: 2.5, titleLines: 2)
        }
    }

    private func cardLayout(_ v: WidgetVerse,
                            titleSize: CGFloat, refSize: CGFloat, verseSize: CGFloat, packSize: CGFloat,
                            gap1: CGFloat, gap2: CGFloat, verseSpacing: CGFloat, titleLines: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Title, reference and verse scale together — the sizes below are
            // proportions, not final values.
            FittedVerseBlock(title: v.title,
                             reference: v.fullReference,
                             verse: v.verse,
                             baseTitle: titleSize,
                             baseRef: refSize,
                             baseVerse: verseSize,
                             gap1: gap1,
                             gap2: gap2,
                             lineSpacing: verseSpacing,
                             titleLines: titleLines)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Spacer(minLength: 6)
            packLabel(v, size: packSize)
        }
    }

    /// The pack name under the verse, with a pin when the verse is pinned.
    private func packLabel(_ v: WidgetVerse, size: CGFloat) -> some View {
        HStack(spacing: 3) {
            if entry.isPinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(grey)
            }
            Text(v.packName)
                .font(.custom(AppFont.family, fixedSize: size).weight(.medium))
                .foregroundStyle(grey)
                .lineLimit(1)
        }
    }

    /// Large size: the verse takes the top half; the bottom half is a retention
    /// block — streak + a week-consistency strip + a "review due" CTA. The verse
    /// is capped (taps still open full Read mode) so the stats always have room.
    private func largeContent(_ v: WidgetVerse) -> some View {
        VStack(spacing: 0) {
            // ── Top half: the verse ───────────────────────────────────
            VStack(alignment: .leading, spacing: 0) {
                // Same block fit as the smaller families, but with a tighter
                // ceiling: the bottom half of this widget is the streak block, so
                // the verse gets the room the layout gives it, not all of it.
                FittedVerseBlock(title: v.title,
                                 reference: v.fullReference,
                                 verse: v.verse,
                                 baseTitle: 20,
                                 baseRef: 16,
                                 baseVerse: 17,
                                 gap1: 4,
                                 gap2: 8,
                                 lineSpacing: 4,
                                 titleLines: 2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                // The verse block claims all the slack above, so this minimum is
                // the whole gap: too small and the pack label sits on the rule.
                Spacer(minLength: 10)
                packLabel(v, size: 11)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            Divider().padding(.vertical, 10)

            // ── Bottom half: retention (centred to fill) ──────────────
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(flame)
                    Text("\(entry.streak)")
                        .font(.custom(AppFont.family, fixedSize: 18).weight(.heavy))
                        .foregroundStyle(.primary)
                    Text("day streak")
                        .font(.custom(AppFont.family, fixedSize: 13))
                        .foregroundStyle(grey)
                    Spacer()
                    Text("\(entry.learned) learnt")
                        .font(.custom(AppFont.family, fixedSize: 12).weight(.medium))
                        .foregroundStyle(grey)
                }
                Spacer().frame(height: 11)
                weekStrip
                Spacer().frame(height: 14)
                reviewCTA
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    /// 7-day strip: filled flame on studied days, ring on today.
    private var weekStrip: some View {
        HStack(spacing: 0) {
            ForEach(Array(entry.week.enumerated()), id: \.offset) { _, d in
                VStack(spacing: 4) {
                    Text(d.letter)
                        .font(.custom(AppFont.family, fixedSize: 9).weight(.semibold))
                        .foregroundStyle(d.today ? ink : grey)
                    ZStack {
                        Circle()
                            .fill(d.done ? ink : Color.primary.opacity(0.07))
                            .frame(width: 21, height: 21)
                        if d.done {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(onInk)
                        } else if d.today {
                            Circle().stroke(ink, lineWidth: 1.5).frame(width: 21, height: 21)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("This week: \(entry.week.filter(\.done).count) of 7 days active")
    }

    /// The conversion action — opens today's review session.
    private var reviewCTA: some View {
        let due = entry.dueToday
        return Link(destination: URL(string: "scripturememory://review")!) {
            HStack(spacing: 7) {
                Image(systemName: due > 0 ? "play.fill" : "checkmark.circle.fill")
                    .font(.system(size: 13, weight: .bold))
                Text(due == 0 ? "All caught up" : due == 1 ? "Review 1 verse" : "Review \(due) verses")
                    .font(.custom(AppFont.family, fixedSize: 14).weight(.semibold))
                Spacer(minLength: 0)
            }
            .foregroundStyle(onInk)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(ink, in: .rect(cornerRadius: 12, style: .continuous))
        }
    }
}

// MARK: - Shared stats row

/// Three stat columns (streak · due today · learned) split by thin separators.
/// Used by the progress widget.
struct StatsColumnsView: View {
    let streak:   Int
    let dueToday: Int
    let learned:  Int
    var valueSize: CGFloat = 17
    var iconSize:  CGFloat = 11
    var labelSize: CGFloat = 10
    var sepHeight: CGFloat = 26

    var body: some View {
        HStack(spacing: 0) {
            column("flame.fill", flame, "\(streak)", "day streak")
            separator
            column("rectangle.stack.fill", ink, "\(dueToday)", "due today")
            separator
            column("checkmark.seal.fill", good, "\(learned)", "learnt")
        }
    }

    private func column(_ icon: String, _ tint: Color, _ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: iconSize, weight: .bold))
                    .foregroundStyle(tint)
                Text(value)
                    .font(.custom(AppFont.family, fixedSize: valueSize).weight(.bold))
                    .foregroundStyle(.primary)
            }
            Text(label)
                .font(.custom(AppFont.family, fixedSize: labelSize).weight(.medium))
                .foregroundStyle(grey)
        }
        .frame(maxWidth: .infinity)
    }

    private var separator: some View {
        Rectangle().fill(Color.primary.opacity(0.1)).frame(width: 1, height: sepHeight)
    }
}

// MARK: - Widget

struct ScriptureVerseWidget: Widget {
    let kind = "ScriptureVerseWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: VerseProvider()) { entry in
            VerseEntryView(entry: entry)
        }
        .configurationDisplayName("Scripture verse")
        .description("Your current verse, or one you pin in the app.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

// MARK: - Progress Widget (medium)

struct ProgressEntry: TimelineEntry {
    let date:     Date
    let verse:    WidgetVerse?
    let isPinned: Bool
    let streak:   Int
    let dueToday: Int
    let learned:  Int
}

struct ProgressProvider: TimelineProvider {
    func placeholder(in context: Context) -> ProgressEntry { entry(on: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (ProgressEntry) -> Void) { completion(entry(on: Date())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<ProgressEntry>) -> Void) {
        completion(Timeline(entries: SharedStore.entryDates().map(entry), policy: .after(nextRefresh())))
    }
    private func entry(on date: Date) -> ProgressEntry {
        let snap = SharedStore.snapshot()?.on(date)
        return ProgressEntry(date: date,
                             verse: snap?.featuredVerse ?? VerseLibrary.allVerses.first,
                             isPinned: snap?.isPinned ?? false,
                             streak: snap?.streak ?? 0,
                             dueToday: snap?.dueToday ?? 0,
                             learned: snap?.learned ?? 0)
    }
}

struct ProgressEntryView: View {
    let entry: ProgressEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(entry.isPinned ? "PINNED" : "CURRENT VERSE")
                .font(.custom(AppFont.family, fixedSize: 11).weight(.semibold))
                .foregroundStyle(grey)
                .tracking(0.6)
            Spacer().frame(height: 6)
            if let v = entry.verse {
                // Same type scale as the verse widget, so the two read as one
                // family side by side.
                Text(v.title)
                    .font(.system(size: 20, weight: .bold, design: .serif))
                    .foregroundStyle(.primary)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Spacer().frame(height: 3)
                Text(v.fullReference)
                    .font(.custom(AppFont.family, fixedSize: 13).weight(.medium))
                    .foregroundStyle(grey)
                    .lineLimit(1)
            } else {
                Text("Open the app to begin")
                    .font(.system(size: 15, design: .serif))
                    .foregroundStyle(grey)
            }

            // Flexible spacers above/below the rule split the slack evenly so the
            // big stat columns anchor the bottom without a lone gap up top.
            Spacer(minLength: 9)
            Divider()
            Spacer(minLength: 9)
            StatsColumnsView(streak: entry.streak, dueToday: entry.dueToday, learned: entry.learned,
                             valueSize: 22, iconSize: 13, labelSize: 11, sepHeight: 34)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(parchment, for: .widget)
        .widgetURL(entry.verse?.deepLinkURL)
    }
}

struct ScriptureProgressWidget: Widget {
    let kind = "ScriptureProgressWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ProgressProvider()) { entry in
            ProgressEntryView(entry: entry)
        }
        .configurationDisplayName("Progress")
        .description("Your streak, today's reviews, and your current verse.")
        .supportedFamilies([.systemMedium])
    }
}
