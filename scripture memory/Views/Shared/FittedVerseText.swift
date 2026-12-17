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
        let referenceGap: CGFloat
        let inline: Bool
        let bodyHeight: CGFloat
        init(size: CGFloat, spacing: CGFloat, referenceGap: CGFloat, inline: Bool, bodyHeight: CGFloat) {
            self.size = size
            self.spacing = spacing
            self.referenceGap = referenceGap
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

    @MainActor private static let measureLabel: UILabel = {
        let label = UILabel()
        label.numberOfLines = 0
        label.lineBreakMode = .byWordWrapping
        return label
    }()

    static func justifiedAttributes(font: UIFont, lineSpacing: CGFloat) -> [NSAttributedString.Key: Any] {
        let para = NSMutableParagraphStyle()
        para.alignment = .justified
        para.hyphenationFactor = 1.0
        para.lineSpacing = lineSpacing
        para.lineBreakMode = .byWordWrapping
        return [.font: font, .paragraphStyle: para]
    }

    @MainActor
    private static func measureJustifiedHeight(_ text: String, width: CGFloat, font: UIFont, lineSpacing: CGFloat) -> CGFloat {
        guard width > 1 else { return .greatestFiniteMagnitude }
        measureLabel.preferredMaxLayoutWidth = width
        measureLabel.attributedText = NSAttributedString(
            string: text,
            attributes: justifiedAttributes(font: font, lineSpacing: lineSpacing)
        )
        return ceil(measureLabel.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height)
    }

    @MainActor
    static func fitJustified(_ text: String, reference: String, width: CGFloat, height: CGFloat,
                             style: CardFont.Style, lineSpacing: CGFloat,
                             minSize: CGFloat, maxSize: CGFloat) -> (size: CGFloat, spacing: CGFloat, referenceGap: CGFloat, inline: Bool, bodyHeight: CGFloat) {
        guard width > 1, height > 1, !text.isEmpty else { return (maxSize, lineSpacing, lineSpacing, false, 0) }
        let key = "\(style)|\(width)|\(height)|\(lineSpacing)|\(minSize)|\(maxSize)|\(reference)|\(text)"
        if let cached = justifiedFits.object(forKey: key as NSString) {
            return (cached.size, cached.spacing, cached.referenceGap, cached.inline, cached.bodyHeight)
        }
        let unbrokenRef = reference
            .replacingOccurrences(of: " ", with: "\u{00a0}")
            .replacingOccurrences(of: "-", with: "\u{2011}")
        let withRef = "\(text) \u{00a0}\(unbrokenRef)"
        let fullRefGap = lineSpacing + 0.18 * minSize
        let tightRefGap = lineSpacing * 0.3 + 0.10 * minSize

        func evaluate(_ size: CGFloat, _ spacing: CGFloat, _ refGap: CGFloat) -> (fits: Bool, inline: Bool, bodyHeight: CGFloat) {
            let font = CardFont.uiFont(style, size: size)
            let refHeight = ceil(font.lineHeight)
            let bodyHeight = measureJustifiedHeight(text, width: width, font: font, lineSpacing: spacing)
            let separateTotal = refHeight + refGap + bodyHeight + spacing + refHeight
            if separateTotal <= height { return (true, false, bodyHeight) }
            // Measure with the exact same UILabel + non-breaking reference suffix so
            // TextKit 2 confirms the closing reference shares the last line without overlap.
            let reservedHeight = measureJustifiedHeight(withRef, width: width, font: font, lineSpacing: spacing)
            let sharesLast = reservedHeight <= bodyHeight + 1
            if sharesLast && refHeight + refGap + bodyHeight <= height { return (true, true, bodyHeight) }
            return (false, false, bodyHeight)
        }
        let result: (size: CGFloat, spacing: CGFloat, referenceGap: CGFloat, inline: Bool, bodyHeight: CGFloat)
        let full = evaluate(maxSize, lineSpacing, fullRefGap)
        if full.fits {
            result = (maxSize, lineSpacing, fullRefGap, full.inline, full.bodyHeight)
        } else {
            let tight = lineSpacing * 0.3
            let tightMax = evaluate(maxSize, tight, tightRefGap)
            if tightMax.fits {
                result = (maxSize, tight, tightRefGap, tightMax.inline, tightMax.bodyHeight)
            } else {
                var low = Int(floor(minSize * 2))
                var high = Int(ceil(maxSize * 2))
                while low + 1 < high {
                    let mid = (low + high) / 2
                    if evaluate(CGFloat(mid) / 2, tight, tightRefGap).fits { low = mid } else { high = mid }
                }
                let chosen = max(minSize, CGFloat(low) / 2)
                let finalEval = evaluate(chosen, tight, tightRefGap)
                result = (chosen, tight, tightRefGap, finalEval.inline, finalEval.bodyHeight)
            }
        }
        justifiedFits.setObject(
            JustifiedFitBox(size: result.size, spacing: result.spacing, referenceGap: result.referenceGap,
                            inline: result.inline, bodyHeight: result.bodyHeight),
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
                .padding(.top, fit.referenceGap)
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
        attrs[.foregroundColor] = UIColor(PouchInk.printInk)
        label.attributedText = NSAttributedString(string: text, attributes: attrs)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UILabel, context: Context) -> CGSize {
        let fitted = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: ceil(fitted.height))
    }
}
