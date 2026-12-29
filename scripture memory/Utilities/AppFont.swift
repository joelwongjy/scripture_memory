import CoreText
import SwiftUI

enum AppFont {
    static let family = "Figtree"

    static func register() {
        let files = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        CTFontManagerRegisterFontURLs(files as CFArray, .process, true, nil)
        let bar = UINavigationBar.appearance()
        bar.largeTitleTextAttributes = [.font: uiFont(34, .bold, .largeTitle)]
        bar.titleTextAttributes = [.font: uiFont(17, .semibold, .headline)]
        UITabBarItem.appearance().setTitleTextAttributes([.font: uiFont(10, .semibold, .caption2)], for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: uiFont(13, .medium, .footnote)], for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: uiFont(13, .semibold, .footnote)], for: .selected)
    }

    static func uiFont(_ size: CGFloat, _ weight: UIFont.Weight, _ style: UIFont.TextStyle) -> UIFont {
        let descriptor = UIFontDescriptor(fontAttributes: [
            .family: family, .traits: [UIFontDescriptor.TraitKey.weight: weight],
        ])
        return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: size))
    }

    static func font(_ size: CGFloat, _ style: Font.TextStyle, _ weight: Font.Weight = .regular) -> Font {
        .custom(family, size: size, relativeTo: style).weight(weight)
    }
}

extension Font {
    static var largeTitle: Font { AppFont.font(34, .largeTitle) }
    static var title: Font { AppFont.font(28, .title) }
    static var title2: Font { AppFont.font(22, .title2) }
    static var title3: Font { AppFont.font(20, .title3) }
    static var headline: Font { AppFont.font(17, .headline, .semibold) }
    static var body: Font { AppFont.font(17, .body) }
    static var callout: Font { AppFont.font(16, .callout) }
    static var subheadline: Font { AppFont.font(15, .subheadline) }
    static var footnote: Font { AppFont.font(13, .footnote) }
    static var caption: Font { AppFont.font(12, .caption) }
    static var caption2: Font { AppFont.font(11, .caption2) }
}
