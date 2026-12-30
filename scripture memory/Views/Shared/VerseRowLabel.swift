import SwiftUI

/// The one way a verse is named in a list: the quiz picker, the starting-point
/// picker, the pin picker and search all use it.
///
/// ```
/// Hebrews 11:6
/// E-9  Faith
/// [optional verse preview]
/// ```
///
/// Accessories (a checkmark, a pin, a favourite star, a disclosure chevron) go
/// in `trailing`; a selection control goes in `leading`.
struct VerseRowLabel<Leading: View, Trailing: View>: View {
    let verse: Verse
    var previewLines = 0
    var showsTitle = true
    var highlight: String? = nil
    @ViewBuilder var leading:  Leading
    @ViewBuilder var trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: Self.accessorySpacing) {
            leading
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(verse.book) \(verse.reference)")
                        .font(Self.referenceFont)
                        .foregroundStyle(.primary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    if let pinned = verse.pinnedVersion {
                        Text(VerseTranslation.badgeLabel(pinned))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppColour.grey)
                    }
                }
                if showsTitle {
                    VerseNumbering.subtitle(for: verse)
                        .font(Self.titleFont)
                        .foregroundStyle(AppColour.grey)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                }
                if previewLines > 0 {
                    preview
                        .font(Self.previewFont)
                        .foregroundStyle(AppColour.grey)
                        .lineLimit(previewLines)
                }
            }
            Spacer(minLength: 0)
            trailing
        }
        .multilineTextAlignment(.leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var preview: Text {
        let text = verse.verse
        guard let query = highlight?.trimmingCharacters(in: .whitespacesAndNewlines), !query.isEmpty,
              let first = text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive])
        else { return Text(text) }

        var shown = text
        if text.distance(from: text.startIndex, to: first.lowerBound) > 50 {
            var start = text.index(first.lowerBound, offsetBy: -24)
            while start > text.startIndex, !text[text.index(before: start)].isWhitespace {
                start = text.index(before: start)
            }
            shown = "\u{2026}" + text[start...]
        }

        var attributed = AttributedString(shown)
        var from = attributed.startIndex
        while from < attributed.endIndex,
              let match = attributed[from...].range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) {
            attributed[match].foregroundColor = .primary
            attributed[match].font = Self.previewFont.weight(.semibold)
            from = match.upperBound
        }
        return Text(attributed)
    }

    // MARK: Type scale, shared with `PackRowLabel` so pack and verse rows align.

    static var referenceFont: Font { .body.weight(.semibold) }
    static var titleFont:     Font { .subheadline }
    static var previewFont:   Font { .subheadline }
    static var accessorySpacing: CGFloat { 12 }
}

extension VerseRowLabel where Leading == EmptyView {
    init(verse: Verse, previewLines: Int = 0, highlight: String? = nil,
         @ViewBuilder trailing: () -> Trailing) {
        self.init(verse: verse, previewLines: previewLines, highlight: highlight,
                  leading: { EmptyView() }, trailing: trailing)
    }
}

extension VerseNumbering {
    static func subtitle(for verse: Verse) -> Text {
        guard let code = code(for: verse) else { return Text(verse.title) }
        return Text(code).fontWeight(.semibold) + Text("  \(verse.title)")
    }
}
