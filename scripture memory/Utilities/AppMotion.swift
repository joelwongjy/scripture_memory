import SwiftUI
import UIKit

// MARK: - Motion

/// The app's animation curves: Apple's built-in springs at their default
/// timings, in three tiers by what's moving.
///
/// - `control`: a control answering a tap (press states, toggles, a symbol
///   swapping). Shorter than the default, as Apple suggests for small, direct
///   feedback, and without bounce.
/// - `content`: content changing in place (a card revealing, a row expanding,
///   chrome showing or hiding). `.smooth`, SwiftUI's default spring.
/// - `movement`: something crossing the screen (paging, scrubbing, a toast
///   arriving). `.snappy`, the default spring with a little more energy.
///
/// With Reduce Motion on, every tier becomes a short ease with no spring, and
/// motion-only flourishes (the wrong-answer shake) are skipped.
enum AppMotion {
    static var reduceMotion: Bool { UIAccessibility.isReduceMotionEnabled }

    static var control: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .snappy(duration: 0.3)
    }

    static var content: Animation {
        reduceMotion ? .easeInOut(duration: 0.25) : .smooth
    }

    static var movement: Animation {
        reduceMotion ? .easeInOut(duration: 0.25) : .snappy
    }

    static var repeated: Animation {
        reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.24)
    }

    static func release(initialVelocity: Double) -> Animation {
        reduceMotion ? .easeOut(duration: 0.15)
                     : .interpolatingSpring(duration: 0.42, bounce: initialVelocity > 0 ? 0.18 : 0,
                                            initialVelocity: initialVelocity)
    }

    /// When a card moved by `repeated` or `release` is as good as in its place,
    /// so the tap is felt as it lands and not while it's still flying.
    static var repeatedLanding: TimeInterval {
        reduceMotion ? 0 : landing(Spring(duration: 0.24, bounce: 0), initialVelocity: 0)
    }

    static func releaseLanding(initialVelocity: Double) -> TimeInterval {
        reduceMotion ? 0 : landing(Spring(duration: 0.42, bounce: initialVelocity > 0 ? 0.18 : 0),
                                   initialVelocity: initialVelocity)
    }

    private static func landing(_ spring: Spring, initialVelocity: Double) -> TimeInterval {
        let frame = 1.0 / 120
        return stride(from: 0, to: 0.6, by: frame).first {
            spring.value(target: 1.0, initialVelocity: initialVelocity, time: $0) >= 0.95
        } ?? 0.6
    }

    static func settle(initialVelocity: Double) -> Animation {
        reduceMotion ? .easeOut(duration: 0.15)
                     : .interpolatingSpring(duration: 0.35, bounce: 0.12, initialVelocity: initialVelocity)
    }

    /// How long to wait before treating `movement` as finished: the guards that
    /// re-enable input after an animated jump. Matches the springs' 0.5s.
    static let settle: TimeInterval = 0.5

    /// The same, for `control`-length changes.
    static let settleShort: TimeInterval = 0.3
}
