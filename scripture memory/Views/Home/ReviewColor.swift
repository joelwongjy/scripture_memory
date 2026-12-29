import SwiftUI

/// Anki's colours for new, learning and due cards.
enum ReviewColor {
    static let new   = adaptive(light: (0.20, 0.42, 0.72), dark: (0.50, 0.69, 0.92))
    static let learn = adaptive(light: (0.76, 0.21, 0.08), dark: (0.95, 0.53, 0.43))
    static let due   = adaptive(light: (0.00, 0.54, 0.02), dark: (0.45, 0.78, 0.48))

    private static func adaptive(light: (Double, Double, Double), dark: (Double, Double, Double)) -> Color {
        Color(UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }
}
