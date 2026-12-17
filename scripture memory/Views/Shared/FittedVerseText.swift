import SwiftUI

// MARK: - Verse Text Fitting

/// Measure-to-fit sizing for verse body text. Replaces the old word-count
/// heuristic: finds the largest font size whose *rendered* height fits the
/// space the card layout actually leaves, so short verses grow to fill the card
/// and long verses shrink just enough to never truncate.
enum VerseFit {
    /// Rendered height of `text` at `size` in `style` with `lineSpacing`, wrapped to `width`.
    @MainActor
    static func height(_ text: String, width: CGFloat, size: CGFloat,
                       style: CardFont.Style = .body, lineSpacing: CGFloat) -> CGFloat {
        guard width > 1 else { return .greatestFiniteMagnitude }
        let key = "\(style)|\(width)|\(size)|\(lineSpacing)|\(text)"
        if let cached = heights.object(forKey: key as NSString) { return CGFloat(cached.doubleValue) }
        let value = measureHeight(text, width: width, size: size, style: style, lineSpacing: lineSpacing)
        heights.setObject(NSNumber(value: Double(value)), forKey: key as NSString, cost: key.utf8.count)
        return value
    }

    private static func measureHeight(_ text: String, width: CGFloat, size: CGFloat,
                                      style: CardFont.Style = .body, lineSpacing: CGFloat) -> CGFloat {
        guard width > 1 else { return .greatestFiniteMagnitude }
        let font = CardFont.uiFont(style, size: size)
        let para = NSMutableParagraphStyle()
        para.lineSpacing = lineSpacing
        let rect = (text as NSString).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font, .paragraphStyle: para], context: nil)
        return ceil(rect.height)
    }

    /// Largest font size in [minSize, maxSize] whose text fits within `width × height`.
    /// Snaps to a 0.5pt grid. Returns `minSize` if even that overflows (so the
    /// floor governs readability; it won't go smaller).
    @MainActor
    static func fontSize(_ text: String, width: CGFloat, height: CGFloat,
                         style: CardFont.Style = .body, lineSpacing: CGFloat,
                         minSize: CGFloat, maxSize: CGFloat) -> CGFloat {
        guard width > 1, height > 1, !text.isEmpty else { return maxSize }
        let key = "\(style)|\(width)|\(height)|\(lineSpacing)|\(minSize)|\(maxSize)|\(text)"
        if let size = sizes.object(forKey: key as NSString) { return CGFloat(size.doubleValue) }
        let size = search(text, width: width, height: height, style: style,
                          lineSpacing: lineSpacing, minSize: minSize, maxSize: maxSize)
        sizes.setObject(NSNumber(value: Double(size)), forKey: key as NSString, cost: key.utf8.count)
        return size
    }

    /// Sizes already worked out: the same card at the same size always fits the
    /// same way, and a scrolling list asks again for every card it lays out.
    @MainActor private static let sizes: NSCache<NSString, NSNumber> = {
        let cache = NSCache<NSString, NSNumber>()
        cache.countLimit = 512
        cache.totalCostLimit = 512 * 1_024
        return cache
    }()

    @MainActor private static let heights: NSCache<NSString, NSNumber> = {
        let cache = NSCache<NSString, NSNumber>()
        cache.countLimit = 512
        cache.totalCostLimit = 512 * 1_024
        return cache
    }()

    private final class JustifiedFitBox: NSObject {
        let size: CGFloat
        let spacing: CGFloat
        let inline: Bool
        let bodyHeight: CGFloat
        init(size: CGFloat, spacing: CGFloat, inline: Bool, bodyHeight: CGFloat) {
            self.size = size
            self.spacing = spacing
            self.inline = inline
            self.bodyHeight = bodyHeight
        }
    }

    @MainActor private static let justifiedFits: NSCache<NSString, JustifiedFitBox> = {
        let cache = NSCache<NSString, JustifiedFitBox>()
        cache.countLimit = 512
        cache.totalCostLimit = 512 * 1_024
        return cache
    }()

    struct JustifiedMetrics {
        let height: CGFloat
        let lastLineRight: CGFloat
    }

    static func justifiedAttributes(font: UIFont, lineSpacing: CGFloat) -> [NSAttributedString.Key: Any] {
        let para = NSMutableParagraphStyle()
        para.alignment = .justified
        para.hyphenationFactor = 1.0
        para.lineSpacing = lineSpacing
        para.lineBreakMode = .byWordWrapping
        return [.font: font, .paragraphStyle: para]
    }

    static func justifiedMetrics(_ text: String, width: CGFloat, size: CGFloat,
                                 style: CardFont.Style, lineSpacing: CGFloat) -> JustifiedMetrics {
        guard width > 1 else { return JustifiedMetrics(height: .greatestFiniteMagnitude, lastLineRight: width) }
        let font = CardFont.uiFont(style, size: size)
        let storage = NSTextStorage(string: text, attributes: justifiedAttributes(font: font, lineSpacing: lineSpacing))
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        manager.ensureLayout(for: container)
        let used = manager.usedRect(for: container)
        var lastRight: CGFloat = 0
        let count = manager.numberOfGlyphs
        if count > 0 {
            manager.enumerateLineFragments(forGlyphRange: NSRange(location: 0, length: count)) { _, usedRect, _, _, _ in
                lastRight = usedRect.maxX
            }
        }
        return JustifiedMetrics(height: ceil(used.height), lastLineRight: lastRight)
    }

    static func justifiedTotalHeight(_ text: String, reference: String, width: CGFloat, size: CGFloat,
                                     style: CardFont.Style, lineSpacing: CGFloat) -> (total: CGFloat, separate: Bool, bodyHeight: CGFloat) {
        let font = CardFont.uiFont(style, size: size)
        let refHeight = ceil(font.lineHeight)
        let refWidth = (reference as NSString).size(withAttributes: [.font: font]).width
        let body = justifiedMetrics(text, width: width, size: size, style: style, lineSpacing: lineSpacing)
        let sharesLast = body.lastLineRight + refWidth + refHeight * 0.5 <= width
        let separateTotal = refHeight + body.height + lineSpacing + refHeight
        let inlineTotal = refHeight + body.height
        return (sharesLast ? inlineTotal : separateTotal, !sharesLast, body.height)
    }

    @MainActor
    static func fitJustified(_ text: String, reference: String, width: CGFloat, height: CGFloat,
                             style: CardFont.Style, lineSpacing: CGFloat,
                             minSize: CGFloat, maxSize: CGFloat) -> (size: CGFloat, spacing: CGFloat, inline: Bool, bodyHeight: CGFloat) {
        guard width > 1, height > 1, !text.isEmpty else { return (maxSize, lineSpacing, false, 0) }
        let key = "\(style)|\(width)|\(height)|\(lineSpacing)|\(minSize)|\(maxSize)|\(reference)|\(text)"
        if let cached = justifiedFits.object(forKey: key as NSString) {
            return (cached.size, cached.spacing, cached.inline, cached.bodyHeight)
        }
        func evaluate(_ size: CGFloat, _ spacing: CGFloat) -> (fits: Bool, inline: Bool, bodyHeight: CGFloat) {
            let font = CardFont.uiFont(style, size: size)
            let refHeight = ceil(font.lineHeight)
            let refWidth = (reference as NSString).size(withAttributes: [.font: font]).width
            let body = justifiedMetrics(text, width: width, size: size, style: style, lineSpacing: spacing)
            let separateTotal = refHeight + body.height + spacing + refHeight
            if separateTotal <= height { return (true, false, body.height) }
            let sharesLast = body.lastLineRight + refWidth + refHeight * 0.5 <= width
            if sharesLast && refHeight + body.height <= height { return (true, true, body.height) }
            return (false, sharesLast, body.height)
        }
        let result: (size: CGFloat, spacing: CGFloat, inline: Bool, bodyHeight: CGFloat)
        let full = evaluate(maxSize, lineSpacing)
        if full.fits {
            result = (maxSize, lineSpacing, full.inline, full.bodyHeight)
        } else {
            let tight = lineSpacing * 0.3
            let tightMax = evaluate(maxSize, tight)
            if tightMax.fits {
                result = (maxSize, tight, tightMax.inline, tightMax.bodyHeight)
            } else {
                var low = Int(floor(minSize * 2))
                var high = Int(ceil(maxSize * 2))
                while low + 1 < high {
                    let mid = (low + high) / 2
                    if evaluate(CGFloat(mid) / 2, tight).fits { low = mid } else { high = mid }
                }
                let chosen = max(minSize, CGFloat(low) / 2)
                let finalEval = evaluate(chosen, tight)
                result = (chosen, tight, finalEval.inline, finalEval.bodyHeight)
            }
        }
        justifiedFits.setObject(
            JustifiedFitBox(size: result.size, spacing: result.spacing, inline: result.inline, bodyHeight: result.bodyHeight),
            forKey: key as NSString,
            cost: key.utf8.count
        )
        return result
    }

    private static func search(_ text: String, width: CGFloat, height: CGFloat,
                               style: CardFont.Style, lineSpacing: CGFloat,
                               minSize: CGFloat, maxSize: CGFloat) -> CGFloat {
        if Self.measureHeight(text, width: width, size: maxSize, style: style, lineSpacing: lineSpacing) <= height { return maxSize }
        var low = Int(floor(minSize * 2))
        var high = Int(ceil(maxSize * 2))
        while low + 1 < high {
            let mid = (low + high) / 2
            if Self.measureHeight(text, width: width, size: CGFloat(mid) / 2, style: style, lineSpacing: lineSpacing) <= height {
                low = mid
            } else {
                high = mid
            }
        }
        return max(minSize, CGFloat(low) / 2)
    }
}

/// Fit the two references and the passage at one size, preserving the card's bounds.
struct FittedVerseText: View {
    let text: String
    let lineSpacing: CGFloat
    let minSize: CGFloat
    let maxSize: CGFloat
    var style: CardFont.Style = .body
    var reference: String?
    var version: String?
    var printedLines: [String]?

    var body: some View {
        GeometryReader { geo in
            if let printedLines, let reference {
                printed(printedLines, reference: reference, in: geo.size)
            } else if style == .printBody, let reference {
                justifiedPrinted(reference: reference, in: geo.size)
            } else {
                let tight = lineSpacing * 0.3
                let estimate = VerseFit.fontSize(text, width: geo.size.width, height: geo.size.height,
                                                 style: style, lineSpacing: tight,
                                                 minSize: minSize, maxSize: maxSize)
                ViewThatFits(in: .vertical) {
                    verse(maxSize, lineSpacing).fixedSize(horizontal: false, vertical: true)
                    ForEach(Array(stride(from: min(maxSize, estimate + 2), to: minSize, by: -0.5)), id: \.self) { size in
                        verse(size, tight).fixedSize(horizontal: false, vertical: true)
                    }
                    verse(minSize, tight).minimumScaleFactor(0.5)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }

    private func referenceRow(_ reference: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(reference)
            Spacer(minLength: minSize)
            if let version {
                Text("(\(version))")
                    .font(CardFont.font(.printBody, size: 1.6 * minSize))
                    .foregroundStyle(PouchInk.caption)
            }
        }
    }

    @ViewBuilder
    private func verse(_ size: CGFloat, _ spacing: CGFloat) -> some View {
        let font = CardFont.font(style, size: size)
        let passage = Text(text)
            .lineSpacing(spacing)
            .frame(maxWidth: .infinity, alignment: .leading)
        if let reference {
            // At each size, prefer a separate line to sharing the last line.
            VStack(alignment: .trailing, spacing: 0) {
                referenceRow(reference)
                passage
                Text(reference).padding(.top, spacing)
            }
            .font(font)
            let unbroken = reference.replacingOccurrences(of: " ", with: "\u{00a0}")
            let reservation = Text(verbatim: "\u{00a0}" + unbroken).foregroundColor(.clear)
            VStack(spacing: 0) {
                referenceRow(reference)
                Text("\(Text(verbatim: text)) \(reservation)")
                    .lineSpacing(spacing)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .bottomTrailing) { Text(reference) }
                    .accessibilityLabel(text)
            }
            .font(font)
        } else {
            passage.font(font)
        }
    }

    private func justifiedPrinted(reference: String, in area: CGSize) -> some View {
        let fit = VerseFit.fitJustified(text, reference: reference, width: area.width, height: area.height,
                                        style: style, lineSpacing: lineSpacing, minSize: minSize, maxSize: maxSize)
        let font = CardFont.font(style, size: fit.size)
        return VStack(alignment: .trailing, spacing: 0) {
            referenceRow(reference)
            JustifiedLabel(text: text, font: CardFont.uiFont(style, size: fit.size),
                           lineSpacing: fit.spacing, width: area.width)
                .frame(width: area.width, alignment: .topLeading)
                .overlay(alignment: .bottomTrailing) {
                    if fit.inline { Text(reference) }
                }
            if !fit.inline {
                Text(reference).padding(.top, fit.spacing)
            }
        }
        .font(font)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func printed(_ lines: [String], reference: String, in area: CGSize) -> some View {
        let separate = maxSize * 1.2 * CGFloat(lines.count + 2) <= area.height
        let rows = lines.count + (separate ? 2 : 1)
        let pitch = min(maxSize * 1.28, area.height / CGFloat(rows))
        let size = min(maxSize, pitch / 1.2)
        let font = CardFont.uiFont(style, size: size)
        return VStack(alignment: .leading, spacing: 0) {
            referenceRow(reference).frame(height: pitch)
            ForEach(lines.indices, id: \.self) { index in
                let line = lines[index]
                let last = index == lines.count - 1
                let natural = (line as NSString).size(withAttributes: [.font: font]).width
                let tracking = (area.width - natural) / CGFloat(max(1, line.count))
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(line).tracking(last ? min(0, tracking) : tracking)
                    if last && !separate {
                        Spacer(minLength: minSize)
                        Text(reference)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: pitch, maxHeight: pitch, alignment: .leading)
            }
            if separate {
                Text(reference).frame(maxWidth: .infinity, minHeight: pitch, maxHeight: pitch, alignment: .trailing)
            }
        }
        .lineLimit(1)
        .font(CardFont.font(style, size: size))
    }
}

private struct JustifiedLabel: UIViewRepresentable {
    let text: String
    let font: UIFont
    let lineSpacing: CGFloat
    let width: CGFloat

    func makeUIView(context: Context) -> UILabel {
        let label = UILabel()
        label.numberOfLines = 0
        label.lineBreakMode = .byWordWrapping
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.setContentHuggingPriority(.required, for: .vertical)
        return label
    }

    func updateUIView(_ label: UILabel, context: Context) {
        label.overrideUserInterfaceStyle = context.environment.colorScheme == .dark ? .dark : .light
        label.preferredMaxLayoutWidth = width
        var attrs = VerseFit.justifiedAttributes(font: font, lineSpacing: lineSpacing)
        attrs[.foregroundColor] = UIColor(PouchInk.body)
        label.attributedText = NSAttributedString(string: text, attributes: attrs)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UILabel, context: Context) -> CGSize {
        let fitted = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: ceil(fitted.height))
    }
}
