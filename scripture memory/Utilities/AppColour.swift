import SwiftUI

enum AppColour {
    private static func make(_ light: UInt32, _ dark: UInt32, strong: (light: UInt32, dark: UInt32)? = nil) -> Color {
        Color(UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            var v = isDark ? dark : light
            if let strong, traits.accessibilityContrast == .high { v = isDark ? strong.dark : strong.light }
            return UIColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255,
                           blue: CGFloat(v & 255) / 255, alpha: 1)
        })
    }

    static let page = make(0xFFFFFF, 0x121212)
    static let card = make(0xFFFFFF, 0x1F1F1F)
    static let panel = make(0xF7F7F7, 0x1F1F1F)
    static let quiet = make(0xF2F2F2, 0x2E2E2E)
    static let line = make(0xDDDDDD, 0x3D3D3D, strong: (0x767676, 0x9A9A9A))
    static let fieldLine = make(0x8C8C8C, 0x757575, strong: (0x484848, 0xD0D0D0))
    static let rule = make(0xEBEBEB, 0x2E2E2E, strong: (0x767676, 0x9A9A9A))
    static let ink = make(0x222222, 0xF2F2F2)
    static let onInk = make(0xFFFFFF, 0x222222)
    static let grey = make(0x6A6A6A, 0xA6A6A6, strong: (0x484848, 0xD0D0D0))

    static let accent = Color.accentColor
    static let onAccent = onInk

    static let good = make(0x1E7F4F, 0x5CC48A)
    static let wrong = make(0xC13515, 0xF2876E)
    static let flame = make(0xE8590C, 0xFF9248)
    static let hard = make(0xB4470A, 0xFF9248)
    static let star = make(0x8A6100, 0xF2C14E)
}

extension View {
    func appPage() -> some View {
        scrollContentBackground(.hidden).background(AppColour.page)
    }
}
