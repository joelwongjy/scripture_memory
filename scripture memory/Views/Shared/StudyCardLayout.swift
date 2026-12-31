import SwiftUI

extension DynamicTypeSize {
    var studyGrowth: CGFloat {
        min(pointSize(of: .body) / DynamicTypeSize.large.pointSize(of: .body), StudyWindow.largestGrowth)
    }
}

@MainActor
struct StudyCardLayout {
    let verse: Verse
    let size: CGSize
    let hasLabel: Bool
    let scale: CGFloat
    let verseSize: CGFloat

    init(verse: Verse, size: CGSize, growth: CGFloat, hasLabel: Bool) {
        self.verse = verse
        self.size = size
        self.hasLabel = hasLabel
        let width = size.width
        let normal = (width + 2 * AppLayout.cardPadding) / AppLayout.cardAspect - 2 * AppLayout.cardPadding
        func room(_ scale: CGFloat, in height: CGFloat) -> CGFloat {
            max(48, height - Self.reserved(verse, width: width, scale: scale, hasLabel: hasLabel))
        }
        let largest = FlashcardView.scaledTypeSize(base: 16, extra: 3, cardWidth: width)
        let spacing = Self.verseSpacing(verse, width: width)
        let fitted = VerseFit.fontSize(verse.verse, width: width, height: room(1, in: growth > 1 ? min(size.height, normal) : size.height),
                                       lineSpacing: spacing, minSize: 10, maxSize: largest)
        guard growth > 1 else {
            scale = growth
            verseSize = fitted * growth
            return
        }
        let hidden = verse.verseWords.map(FlashcardView.masked).joined(separator: " ")
        func fits(_ type: CGFloat, _ scale: CGFloat) -> Bool {
            let room = room(scale, in: size.height)
            return [verse.verse, hidden].allSatisfy {
                VerseFit.height($0, width: width - 14, size: type, lineSpacing: spacing * scale) <= room
            }
        }
        let chosen = TypeScale.largest(upTo: growth) { scale in
            fits(fitted * scale, scale)
                && VerseFit.widestWord(verse.book, size: Self.referenceSize(width) * scale, style: .reference)
                    <= Self.referenceWidth(verse, width: width, scale: scale)
                && VerseFit.widestWord(verse.title, size: Self.titleSize(width) * scale, style: .title) <= width - 14
                && VerseFit.widestWord(verse.verse, size: fitted * scale) <= width - 14
        }
        scale = chosen
        let widest = VerseFit.widestWord(verse.verse, size: 1)
        var type = fitted * chosen
        while type + 0.5 <= largest * chosen, widest * (type + 0.5) <= width - 14, fits(type + 0.5, chosen) { type += 0.5 }
        verseSize = type
    }

    var referenceSize: CGFloat { Self.referenceSize(size.width) * scale }
    var titleSize: CGFloat { Self.titleSize(size.width) * scale }
    var titleSpacing: CGFloat { 4 * scale }
    var verseSpacing: CGFloat { Self.verseSpacing(verse, width: size.width) * scale }

    func line(in section: CardSection, revealed: Int) -> ClosedRange<CGFloat> {
        let words = section == .title ? verse.titleWords : verse.verseWords
        let typed = words.prefix(revealed) + words.dropFirst(revealed).prefix(1).map(FlashcardView.masked)
        let style: CardFont.Style = section == .title ? .title : .body
        let type = section == .title ? titleSize : verseSize
        let spacing = section == .title ? titleSpacing : verseSpacing
        var top = AppLayout.cardPadding + Self.referenceHeight(verse, width: size.width, scale: scale) + 12
        if section == .verse { top += Self.titleHeight(verse, width: size.width, scale: scale) }
        let bottom = top + VerseFit.height(typed.joined(separator: " "), width: size.width, size: type, style: style, lineSpacing: spacing)
        return max(top, bottom - VerseFit.height("A", width: size.width, size: type, style: style, lineSpacing: 0))...bottom
    }

    private static func referenceSize(_ width: CGFloat) -> CGFloat {
        FlashcardView.scaledTypeSize(base: 18, extra: 3.25, cardWidth: width)
    }

    private static func titleSize(_ width: CGFloat) -> CGFloat {
        FlashcardView.scaledTypeSize(base: 16, extra: 2.75, cardWidth: width)
    }

    private static func verseSpacing(_ verse: Verse, width: CGFloat) -> CGFloat {
        let count = verse.verseWords.count
        let base: CGFloat = count > 55 ? 2 : count > 45 ? 3 : count > 35 ? 4 : 6
        return base + (width >= 382 ? 1 : width >= 352 ? 0.5 : 0)
    }

    private static func referenceWidth(_ verse: Verse, width: CGFloat, scale: CGFloat) -> CGFloat {
        verse.pinnedVersion == nil ? width : max(1, width - 76 * TypeScale.small(scale))
    }

    private static func referenceHeight(_ verse: Verse, width: CGFloat, scale: CGFloat) -> CGFloat {
        VerseFit.height("\(verse.book) \(verse.reference)", width: referenceWidth(verse, width: width, scale: scale),
                        size: referenceSize(width) * scale, style: .reference, lineSpacing: 0)
    }

    private static func titleHeight(_ verse: Verse, width: CGFloat, scale: CGFloat) -> CGFloat {
        guard !verse.titleWords.isEmpty else { return 0 }
        let texts = scale > 1 ? [verse.title, verse.titleWords.map(FlashcardView.masked).joined(separator: " ")] : [verse.title]
        return texts.map {
            VerseFit.height($0, width: scale > 1 ? width - 14 : width, size: titleSize(width) * scale, style: .title, lineSpacing: 4 * scale)
        }.max()! + 8
    }

    private static func reserved(_ verse: Verse, width: CGFloat, scale: CGFloat, hasLabel: Bool) -> CGFloat {
        referenceHeight(verse, width: width, scale: scale) + 12 + titleHeight(verse, width: width, scale: scale)
            + 24 + (hasLabel ? 16 : 0) * TypeScale.small(scale)
    }
}

@MainActor
struct SubmitCardLayout {
    let verse: Verse
    let size: CGSize
    let scale: CGFloat

    init(verse: Verse, size: CGSize, growth: CGFloat, result: SubmitResult? = nil) {
        self.verse = verse
        self.size = size
        guard growth > 1 else {
            scale = growth
            return
        }
        scale = TypeScale.largest(upTo: growth) { scale in
            let body: CGFloat
            if let result {
                let title = result.titleDiffs.isEmpty ? 0 :
                    VerseFit.height(result.titleDiffs.map(Self.shown).joined(separator: " "), width: size.width,
                                    size: 16 * scale, style: .title, lineSpacing: 5) + 8
                body = title + VerseFit.height(result.verseDiffs.map(Self.shown).joined(separator: " "), width: size.width,
                                               size: 15 * scale, lineSpacing: 5)
            } else {
                body = Self.titleField(verse, width: size.width, scale: scale) + 8 + 3 * Self.line(scale)
            }
            return Self.referenceHeight(verse, width: size.width, scale: scale) + 10 + body
                + 8 + 16 * TypeScale.small(scale) <= size.height
                && VerseFit.widestWord(verse.book, size: 18 * scale, style: .reference) <= size.width
        }
    }

    func line(in field: SubmitField, typed: String) -> ClosedRange<CGFloat> {
        let top = AppLayout.cardPadding + Self.referenceHeight(verse, width: size.width, scale: scale) + 10
        let title = Self.titleField(verse, width: size.width, scale: scale)
        guard field == .verse else { return top...(top + title) }
        let start = top + title + 8
        let footer = AppLayout.cardPadding + 6 + 16 * TypeScale.small(scale)
        let end = min(start + VerseFit.height(typed.isEmpty ? "A" : typed, width: size.width, size: 15 * scale, lineSpacing: 5),
                      size.height + 2 * AppLayout.cardPadding - footer)
        return max(top, end - Self.line(scale))...max(top, end)
    }

    private static func shown(_ diff: DiffWord) -> String {
        [diff.text, diff.correction].compactMap { $0 }.joined(separator: " ")
    }

    private static func line(_ scale: CGFloat) -> CGFloat {
        VerseFit.height("A", width: 100, size: 15 * scale, lineSpacing: 5) + 5
    }

    private static func referenceHeight(_ verse: Verse, width: CGFloat, scale: CGFloat) -> CGFloat {
        VerseFit.height("\(verse.book) \(verse.reference)",
                        width: verse.pinnedVersion == nil ? width : max(1, width - 76 * TypeScale.small(scale)),
                        size: 18 * scale, style: .reference, lineSpacing: 0)
    }

    private static func titleField(_ verse: Verse, width: CGFloat, scale: CGFloat) -> CGFloat {
        verse.titleWords.isEmpty ? 0 : VerseFit.height("A", width: width, size: 16 * scale, style: .title, lineSpacing: 0) + 13
    }
}

enum TypeScale {
    static func small(_ scale: CGFloat) -> CGFloat { min(scale, 1.5) }

    static func largest(upTo growth: CGFloat, where fits: (CGFloat) -> Bool) -> CGFloat {
        stride(from: growth, to: 1, by: -0.05).first(where: fits) ?? 1
    }
}

@MainActor
enum PrintedCardLayout {
    static func scale(verse: Verse, width: CGFloat, height: CGFloat, growth: CGFloat, readableSize: CGFloat) -> CGFloat {
        let least = StudyWindow.printScale(height: height, normal: width / AppLayout.cardAspect, growth: growth)
        guard growth > least else { return least }
        let u = width / 100
        let printed = verse.isPrintedDEP
        let inner = (printed ? 88 : 85) * u
        let title = verse.title.isEmpty ? "\(verse.book) \(verse.reference)" : verse.title
        let titleStyle: CardFont.Style = printed ? .printBody : .title
        let titleSize = (printed ? 4.2 : 4.6) * u
        let body = printed ? 4 * u : PackListLayout.verseTextCeiling(cardWidth: width, share: PackListLayout.verseTextShare,
                                                                     readableSize: readableSize)
        let fitting = TypeScale.largest(upTo: growth) { s in
            guard s > least else { return true }
            let heading = VerseFit.height(title, width: inner - 14 * u * s, size: titleSize * s, style: titleStyle, lineSpacing: 0)
            let twoLines = VerseFit.height("A\nA", width: inner, size: titleSize * s, style: titleStyle, lineSpacing: 0)
            let line = VerseFit.height("A", width: inner, size: (printed ? 4 : 4.6) * u * s, style: printed ? .printBody : .body, lineSpacing: 0)
            let verseHeight = VerseFit.height(verse.verse, width: inner, size: body * s, style: printed ? .printBody : .body,
                                              lineSpacing: (printed ? 0.38 : 0.8) * u * s)
            return heading <= twoLines
                && heading + line * (printed ? 2 : 1) + verseHeight + 20 * u <= height
        }
        return max(least, fitting)
    }
}
