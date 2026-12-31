import Foundation

enum StudyWindow {
    static let shortHeight: CGFloat = 320
    static let largestGrowth: CGFloat = 2
    static let accessibilityGrowth: CGFloat = 1.5

    static func dropsTitle(height: CGFloat, topInset: CGFloat) -> Bool {
        height + topInset < shortHeight
    }

    static func pannedHeight(normal: CGFloat, growth: CGFloat) -> CGFloat {
        grownHeight(normal: normal, growth: growth, room: 2 * normal)
    }

    static func pans(normal: CGFloat, growth: CGFloat, room: CGFloat, isShort: Bool) -> Bool {
        (isShort && room < normal) || (growth >= accessibilityGrowth && room < pannedHeight(normal: normal, growth: growth))
    }

    static func grownHeight(normal: CGFloat, growth: CGFloat, room: CGFloat) -> CGFloat {
        min(normal * max(1, growth * growth), room)
    }

    static func printScale(height: CGFloat, normal: CGFloat, growth: CGFloat) -> CGFloat {
        guard growth > 1, normal > 0 else { return 1 }
        return min(growth, max(1, (height / normal).squareRoot()))
    }

    static func pan(lineTop: CGFloat, lineBottom: CGFloat, cardHeight: CGFloat, room: CGFloat) -> CGFloat {
        let wanted = min(2 * lineBottom - lineTop - room, lineTop)
        return min(max(0, max(wanted, lineBottom - room)), max(0, cardHeight - room))
    }
}
