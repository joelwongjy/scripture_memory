import SwiftUI

/// A pack named in a list: name, then how many verses it holds. The trailing
/// slot carries whatever the list is for — a chosen verse, a pin, a toggle.
struct PackRowLabel<Trailing: View>: View {
    let pack: Pack
    var title: String? = nil
    var showsBadge = false
    /// Replaces the verse count — e.g. "3 of 12 verses" while picking.
    var detail: String? = nil
    var titleLineLimit = 2
    @ViewBuilder var trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: VerseRowLabel<EmptyView, EmptyView>.accessorySpacing) {
            if showsBadge, !typeSize.isAccessibilitySize { PackBadge(pack: pack) }
            VStack(alignment: .leading, spacing: 2) {
                Text(title ?? pack.fullName)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : titleLineLimit)
                    .truncationMode(.tail)
                Text(detail ?? Wording.verses(pack.verses.count))
                    .font(VerseRowLabel<EmptyView, EmptyView>.titleFont)
                    .foregroundStyle(AppColour.grey)
            }
            Spacer(minLength: 8)
            trailing
        }
        .contentShape(Rectangle())
    }
}

extension PackRowLabel where Trailing == EmptyView {
    init(pack: Pack, detail: String? = nil, titleLineLimit: Int = 2) {
        self.init(pack: pack, detail: detail, titleLineLimit: titleLineLimit, trailing: { EmptyView() })
    }
}
