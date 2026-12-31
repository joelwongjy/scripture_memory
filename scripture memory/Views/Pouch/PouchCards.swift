import SwiftUI
import UIKit

// The printed cards that live in the pouch. Sized off the card's width so the
// same face reads right on any screen.
//
// Styled after the physical TMS cards: bold grey title, a small serif
// "NIV", the reference, the verse in Optima, and the series code along the
// bottom.

/// Paper colour and ink, shared by every card face.
enum PouchInk {
    static let paper     = adaptive(light: (0.965, 0.962, 0.950), dark: (0.180, 0.178, 0.170))
    static let paperBack = adaptive(light: (0.925, 0.921, 0.905), dark: (0.145, 0.143, 0.137))
    static let paperEdge = adaptive(light: (0.890, 0.890, 0.890), dark: (0.235, 0.233, 0.225))
    static let title     = adaptive(light: (0.33, 0.33, 0.33), dark: (0.74, 0.74, 0.72))
    static let body      = adaptive(light: (0.14, 0.14, 0.14), dark: (0.90, 0.90, 0.88))
    static let printInk  = adaptive(light: (0.21, 0.21, 0.21), dark: (0.88, 0.88, 0.86))
    static let caption   = adaptive(light: (0.30, 0.30, 0.30), dark: (0.62, 0.62, 0.60))
    private static let jade: (CGFloat, CGFloat, CGFloat) = (8 / 255, 120 / 255, 96 / 255)
    static let green     = adaptive(light: jade, dark: (0.514, 0.816, 0.725))
    static let edgeLine  = adaptive(light: (0, 0, 0), dark: (1, 1, 1)).opacity(0.10)

    private static func adaptive(light: (CGFloat, CGFloat, CGFloat), dark: (CGFloat, CGFloat, CGFloat)) -> Color {
        Color(uiColor: UIColor { tc in
            let c = tc.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }
}

/// The typefaces used on the printed cards.
enum CardFont {
    enum Style {
        case title, reference, body
        case printBody

        fileprivate var name: String? {
            switch self {
            case .title:     return "Optima-Bold"
            case .reference: return "Optima-Bold"
            case .body:      return "Optima-Regular"
            case .printBody: return nil
            }
        }
    }

    static func font(_ style: Style, size: CGFloat) -> Font {
        guard let name = style.name else { return .system(size: size) }
        return .custom(name, size: size)
    }

    static func fixed(_ style: Style, size: CGFloat) -> Font {
        guard let name = style.name else { return .system(size: size) }
        return .custom(name, fixedSize: size)
    }

    static func uiFont(_ style: Style, size: CGFloat) -> UIFont {
        style.name.flatMap { UIFont(name: $0, size: size) } ?? .systemFont(ofSize: size)
    }
}

/// How the paper cards follow the system appearance.
enum CardAppearance: String, CaseIterable {
    case alwaysLight
    case matchSystem

    static let storageKey = "cardAppearance.v1"

    var displayName: String {
        switch self {
        case .matchSystem: return "Match appearance"
        case .alwaysLight: return "Always light"
        }
    }
}

extension View {
    func paperAppearance() -> some View { modifier(PaperAppearance()) }

    func activityBadge(for verse: Verse?, isSpokenAlone: Bool = false) -> some View {
        modifier(ActivityBadge(verse: verse, isSpokenAlone: isSpokenAlone))
    }

    /// The soft drop shadow under each card in the pack's list; `amount` fades
    /// it in as the deck spreads out into that list.
    func listCardShadow(_ amount: Double = 1) -> some View {
        shadow(color: .black.opacity(0.08 * amount), radius: 10, y: 4)
    }
}

/// Two fixed shadows that trade places as a card leaves the page: tight and
/// dark while it rests, wide and soft once it's up.
struct CardHeightShadow: View, Animatable {
    var height: Double

    var animatableData: Double {
        get { height }
        set { height = newValue }
    }

    var body: some View {
        let h = min(1, max(0, height))
        let paper = RoundedRectangle(cornerRadius: 2, style: .continuous).fill(PouchInk.paper)
        ZStack {
            paper.listCardShadow().opacity(1 - min(1, h / 0.6))
            paper.shadow(color: .black.opacity(0.14), radius: 24, y: 14).opacity(h)
        }
        .paperAppearance()
        .accessibilityHidden(true)
    }
}

// A badge has no effect on the paper bounds or the spacing between cards.
private struct ActivityBadge: ViewModifier {
    let verse: Verse?
    let isSpokenAlone: Bool
    @Environment(\.colorSchemeContrast) private var contrast
    @ObservedObject private var reviews = SRSStore.shared

    func body(content: Content) -> some View {
        let key = verse?.srsKey
        let schedule = ActivityTimeline(reviewed: key.flatMap { reviews.states[$0]?.lastReviewed },
                                        practised: key.flatMap { reviews.lastPractised[$0] })
        TimelineView(schedule) { context in
            let activity = schedule.activity(at: context.date)
            Group {
                if isSpokenAlone { content } else { content.accessibilityValue(activity?.label ?? "") }
            }
                .overlay(alignment: .topTrailing) {
                    if let activity {
                        Text(activity.timestamp)
                            .font(.custom(AppFont.family, fixedSize: 12).weight(.semibold))
                            .lineLimit(1)
                            .foregroundStyle(AppColour.ink)
                            .padding(.horizontal, 10)
                            .frame(height: 24)
                            .background(AppColour.card, in: Capsule())
                            .shadow(color: .black.opacity(0.16), radius: 4, y: 1)
                            .overlay {
                                if contrast == .increased {
                                    Capsule().strokeBorder(.primary.opacity(0.6), lineWidth: 1)
                                }
                            }
                            .paperAppearance()
                            .padding(.horizontal, 10)
                            .offset(y: -12)
                            .allowsHitTesting(false)
                            .accessibilityLabel(activity.label)
                            .accessibilityHidden(!isSpokenAlone)
                    }
                }
        }
    }
}

// Only update when the displayed minute, hour or day changes.
private struct ActivityTimeline: TimelineSchedule {
    let reviewed: Date?
    let practised: Date?

    func activity(at date: Date) -> SRSCardState.Activity? {
        SRSCardState.activity(reviewed: reviewed, practised: practised, now: date)
    }

    func entries(from startDate: Date, mode: Mode) -> some Sequence<Date> {
        sequence(first: startDate) { activity(at: $0)?.nextChange }
    }
}

private struct PaperAppearance: ViewModifier {
    @AppStorage(CardAppearance.storageKey) private var appearance: CardAppearance = .alwaysLight

    @ViewBuilder
    func body(content: Content) -> some View {
        if appearance == .alwaysLight {
            content.environment(\.colorScheme, .light)
        } else {
            content
        }
    }
}

/// One verse card, front face.
struct PouchVerseCard<Accessory: View>: View {
    let verse: Verse
    let isLearnt: Bool
    let width: CGFloat
    var height: CGFloat?
    var typeScale: CGFloat = 1
    @ViewBuilder var accessory: () -> Accessory

    @Environment(\.dynamicTypeSize) private var dynamicType

    private func ceiling(share: CGFloat) -> CGFloat {
        PackListLayout.verseTextCeiling(cardWidth: width, share: share,
                                        readableSize: dynamicType.pointSize(of: .caption1)) * typeScale
    }

    var body: some View {
        let u = width / 100                       // one percent of the card's width
        let t = u * typeScale
        let footer = CardFooter.label(for: verse).components(separatedBy: " · ")

        VStack(alignment: .leading, spacing: 0) {
            if isPrintedDEP {
                printedHeading(u, t)
            } else {
                heading(u, t)
                    .dynamicTypeSize(...DynamicTypeSize.large)
            }
            HStack(spacing: 1.6 * u) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 1.6 * u) {
                        Text(footer.first ?? "").fontWeight(isPrintedDEP ? .bold : nil)
                        if footer.count > 1 { Text(footer[1]) }
                    }
                    if footer.count > 1 { Text(footer[1]) }
                    Text(footer.first ?? "").fontWeight(isPrintedDEP ? .bold : nil)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                Group {
                    if isLearnt {
                        Image(systemName: "checkmark")
                            .font(.system(size: 3.2 * t, weight: .bold))
                            .foregroundStyle(PouchInk.green)
                            .accessibilityLabel("Learnt")
                            .padding(.trailing, 1.6 * u)
                    }
                    accessory()
                }
                .fixedSize()
                .layoutPriority(1)
            }
            .font(.system(size: 2.8 * t))
            .foregroundStyle(PouchInk.caption)
            .frame(minHeight: max(16, (isPrintedDEP ? 4.8 : 6.0) * u))
            .padding(.top, (isPrintedDEP ? 1.6 : 0.6) * u)
        }
        .padding(.horizontal, (isPrintedDEP ? 6.0 : 7.5) * u)
        .padding(.top, (isPrintedDEP ? 5.0 : 3.8) * u)
        .padding(.bottom, (isPrintedDEP ? 4.8 : 4.4) * u)
        .frame(width: width, height: height ?? width / PouchMetrics.cardAspect)
        .background(PaperFace())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(verse.spokenHeading). \(verse.verse)")
        .accessibilityValue(isLearnt ? "Learnt" : "")
    }

    private var reference: String { "\(verse.book) \(verse.reference)" }

    private var isPrintedDEP: Bool { verse.isPrintedDEP }

    @ViewBuilder
    private func heading(_ u: CGFloat, _ t: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(verse.title.isEmpty ? reference : verse.title)
                .font(CardFont.font(.title, size: 4.6 * t))
                .foregroundStyle(PouchInk.title)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 2 * u)
            Text(verse.pinnedVersion.map(VerseTranslation.badgeLabel) ?? "NIV")
                .font(.custom("TimesNewRomanPSMT", size: 3.4 * t))
                .foregroundStyle(PouchInk.caption)
        }
        if !verse.title.isEmpty {
            Text(reference)
                .font(CardFont.font(.body, size: 4.6 * t))
                .foregroundStyle(PouchInk.body)
                .padding(.top, 1.4 * u)
        }
        FittedVerseText(text: verse.verse, lineSpacing: 0.8 * t, minSize: 2 * t,
                        maxSize: ceiling(share: PackListLayout.verseTextShare))
            .foregroundStyle(PouchInk.body)
            .padding(.top, 1.4 * u)
    }

    @ViewBuilder
    private func printedHeading(_ u: CGFloat, _ t: CGFloat) -> some View {
        let reference = reference.replacingOccurrences(of: ", ", with: ",")
        let referenceSize = 4.0 * t
        HStack(alignment: .firstTextBaseline) {
            Group {
                if let prefix = VerseNumbering.titlePrefix(for: verse) {
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text(prefix).fixedSize()
                        Text(verse.title)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                    }
                } else {
                    Text(verse.title)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
            }
            .font(.system(size: 4.2 * t, weight: .medium))
            .foregroundStyle(PouchInk.printInk)
            Spacer(minLength: 2 * u)
            if let number = VerseNumbering.printedNumber(for: verse) {
                Text("(\(number))")
                    .font(CardFont.font(.printBody, size: 3.1 * t))
                    .foregroundStyle(PouchInk.caption)
            }
        }
        FittedVerseText(text: verse.verse, lineSpacing: 0.38 * t, minSize: 2 * t,
                        maxSize: referenceSize, style: .printBody, reference: reference,
                        version: verse.pinnedVersion.map(VerseTranslation.badgeLabel))
            .foregroundStyle(PouchInk.printInk)
            .padding(.top, 1.8 * u)
    }
}

/// The same reference and printed answer in Packs and study sessions.
struct PackRecallCard: View {
    let verse: Verse
    let width: CGFloat
    let revealed: Bool
    var height: CGFloat?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Environment(\.dynamicTypeSize) private var dynamicType

    private var frontScale: CGFloat {
        let growth = dynamicType.studyGrowth
        guard growth > 1 else { return growth }
        let widest = VerseFit.widestWord("\(verse.book) \(verse.reference)", size: width * 0.064, style: frontStyle)
        return min(growth, max(1, width * 0.85 / max(1, widest)))
    }

    private var frontStyle: CardFont.Style { verse.isPrintedDEP ? .printBody : .body }

    var body: some View {
        let normal = width / PouchMetrics.cardAspect
        let height = height ?? normal
        // Keep the paper and gesture target still. Only the answer fades.
        return VStack(spacing: width * 0.024) {
            Text("\(verse.book) \(verse.reference)")
                .font(CardFont.fixed(frontStyle, size: width * 0.064 * (frontStyle == .printBody ? max(1, frontScale) : frontScale)))
                .foregroundStyle(PouchInk.body)
            Text("\(Desktop.tap) to reveal")
                .font(.custom(AppFont.family, fixedSize: width * 0.036 * TypeScale.small(max(1, frontScale))).weight(.medium))
                .foregroundStyle(AppColour.grey)
        }
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.6)
        .padding(.horizontal, width * 0.07)
        .frame(width: width, height: height)
        .background(PaperFace())
        .accessibilityHidden(revealed)
        .overlay {
            if revealed {
                PouchVerseCard(verse: verse, isLearnt: false, width: width, height: height,
                               typeScale: PrintedCardLayout.scale(verse: verse, width: width, height: height, growth: dynamicType.studyGrowth,
                                                                  readableSize: dynamicType.pointSize(of: .caption1))) { EmptyView() }
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.1), value: revealed)
        .id(verse.id)
        .paperAppearance()
        .contentShape(Rectangle())
    }
}

/// The last card in the pack, behind the final verse: what the pack is, and
/// how far you've come.
struct PouchBackPageCard: View {
    let packName: String
    let verseCount: Int
    let learntCount: Int
    let width: CGFloat

    var body: some View {
        let u = width / 100
        VStack(alignment: .leading, spacing: 2.4 * u) {
            Text("End of \(packName)")
                .font(CardFont.font(.title, size: 5.4 * u))
                .foregroundStyle(PouchInk.green)
            Text("You've turned every card in the pack. Turn them back to go over them again.")
                .font(CardFont.font(.body, size: 4.2 * u))
                .foregroundStyle(PouchInk.body)
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 6 * u) {
                stat("\(learntCount)", "learnt", u)
                stat("\(verseCount - learntCount)", "to go", u)
            }
        }
        .padding(.horizontal, 7 * u)
        .padding(.vertical, 6.4 * u)
        .frame(width: width, height: width / PouchMetrics.cardAspect, alignment: .topLeading)
        .background(PaperFace(tint: PouchInk.paperBack))
        .accessibilityElement(children: .combine)
    }

    private func stat(_ value: String, _ label: String, _ u: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(.system(size: 9 * u, weight: .semibold, design: .rounded))
                .foregroundStyle(PouchInk.green)
            Text(label)
                .font(.system(size: 3.2 * u))
                .foregroundStyle(PouchInk.caption)
        }
    }
}

/// Card stock: a flat paper colour with a hairline edge, nearly square
/// corners like a die-cut card.
struct PaperFace: View {
    var tint: Color = PouchInk.paper

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 2, style: .continuous)
        shape
            .fill(tint)
            .overlay(shape.strokeBorder(PouchInk.edgeLine, lineWidth: 0.5))
    }
}
