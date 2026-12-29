import SwiftUI

enum AppColour {
    private static func make(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { traits in
            let v = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255,
                           blue: CGFloat(v & 255) / 255, alpha: 1)
        })
    }

    static let page = make(0xFFFFFF, 0x121212)
    static let card = make(0xFFFFFF, 0x1F1F1F)
    static let panel = make(0xF7F7F7, 0x1F1F1F)
    static let quiet = make(0xF2F2F2, 0x2E2E2E)
    static let line = make(0xDDDDDD, 0x3D3D3D)
    static let ink = make(0x222222, 0xF2F2F2)
    static let onInk = make(0xFFFFFF, 0x222222)
    static let grey = make(0x6A6A6A, 0xA6A6A6)

    static let accent = Color.accentColor
    static let onAccent = onInk

    static let good = make(0x1E7F4F, 0x5CC48A)
    static let wrong = make(0xC13515, 0xF2876E)
    static let flame = make(0xE8590C, 0xFF9248)
}

extension View {
    func appPage() -> some View {
        scrollContentBackground(.hidden).background(AppColour.page)
    }
}
