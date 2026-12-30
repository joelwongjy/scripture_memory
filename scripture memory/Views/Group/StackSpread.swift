import SwiftUI

struct StackSpread {
    private static let reach: CGFloat = 2

    private let extras: [CGFloat]
    private let spreadsAll: Bool
    private let drift: CGFloat
    let tail: CGFloat

    init(strips: [CGFloat], fullHeight: CGFloat, spreadsAll: Bool) {
        extras = strips.dropLast().map { max(0, fullHeight - $0) }
        self.spreadsAll = spreadsAll
        drift = spreadsAll ? 0 : extras.reduce(0, +) / 2
        tail = drift + Self.shift(strips.count - 1, focus: CGFloat(extras.count), extras, spreadsAll)
    }

    func headerOffset(_ progress: CGFloat) -> CGFloat { drift * progress }

    func offset(_ index: Int, progress: CGFloat) -> CGFloat {
        drift * progress + Self.shift(index, focus: progress * CGFloat(extras.count), extras, spreadsAll)
    }

    private static func shift(_ index: Int, focus: CGFloat, _ extras: [CGFloat], _ spreadsAll: Bool) -> CGFloat {
        extras.prefix(max(0, index)).enumerated().reduce(0) { total, item in
            let distance = abs(CGFloat(item.offset) - focus)
            let openness = spreadsAll ? 1 : distance < reach ? (1 + cos(.pi * distance / reach)) / 2 : 0
            return total + item.element * openness
        }
    }
}
