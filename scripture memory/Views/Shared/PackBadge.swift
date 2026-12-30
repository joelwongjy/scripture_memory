import SwiftUI

struct PackBadge: View {
    let pack: Pack
    var width: CGFloat = 46

    var body: some View {
        PackCover(pack: pack, cornerRadius: width * 0.09, showsShadow: false)
            .frame(width: width, height: width / AppLayout.cardAspect)
            .overlay { RoundedRectangle(cornerRadius: width * 0.09, style: .continuous).strokeBorder(AppColour.line, lineWidth: 0.5) }
            .accessibilityHidden(true)
    }
}

extension Pack {
    var tint: Color { fieldIsLight ? inkColor : fieldColor }

    var shortName: String {
        for separator in [": ", " · "] where name.hasPrefix("DEP") || name.hasPrefix("TMS 180") {
            if let range = name.range(of: separator) { return String(name[range.upperBound...]) }
        }
        return name
    }

    var fullName: String { name.replacingOccurrences(of: " · ", with: ": ") }

    var seriesCode: String? {
        shortName == name ? nil : VerseNumbering.packCode(for: name)
    }
}
