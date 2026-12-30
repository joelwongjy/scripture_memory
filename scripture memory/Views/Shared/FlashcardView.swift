import SwiftUI

struct FlashcardView: View, Equatable {
    let verse:               Verse
    let cardLabel:           String
    let titleRevealedCount:  Int
    let verseRevealedCount:  Int
    let activeSection:       CardSection
    var faded:               Int = 0
    var onSectionTap:        ((CardSection) -> Void)? = nil

    var showCardLabel:       Bool = true
    var isCurrentLearning:   Bool = false

    static func == (lhs: FlashcardView, rhs: FlashcardView) -> Bool {
        lhs.verse.id == rhs.verse.id
            && lhs.verse.title == rhs.verse.title
            && lhs.verse.verse == rhs.verse.verse
            && lhs.verse.pinnedVersion == rhs.verse.pinnedVersion
            && lhs.cardLabel == rhs.cardLabel
            && lhs.titleRevealedCount == rhs.titleRevealedCount
            && lhs.verseRevealedCount == rhs.verseRevealedCount
            && lhs.activeSection == rhs.activeSection
            && lhs.faded == rhs.faded
            && lhs.showCardLabel == rhs.showCardLabel
            && lhs.isCurrentLearning == rhs.isCurrentLearning
            && (lhs.onSectionTap == nil) == (rhs.onSectionTap == nil)
    }

    // MARK: - Adaptive Typography
    //
    // Word-count tiers keep long verses on-screen; `cardWidth` nudges type up on wider phones
    // (e.g. Pro Max) where the same pt sizes read small.

    /// Interpolates font size between `narrowWidth` and `wideWidth` (card inner width in pt).
    static func scaledTypeSize(base: CGFloat, extra: CGFloat, cardWidth: CGFloat, narrow: CGFloat = 322, wide: CGFloat = 398) -> CGFloat {
        let t = (cardWidth - narrow) / (wide - narrow)
        let u = min(1, max(0, t))
        return base + extra * u
    }

    private func verseLineSpacing(cardWidth: CGFloat) -> CGFloat {
        let count = verse.verseWords.count
        let base: CGFloat
        if count > 55 { base = 2.0 }
        else if count > 45 { base = 3.0 }
        else if count > 35 { base = 4.0 }
        else { base = 6.0 }
        let bonus = cardWidth >= 382 ? 1.0 : (cardWidth >= 352 ? 0.5 : 0)
        return base + bonus
    }

    var body: some View {
        GeometryReader { geo in
            VStack(alignment: .leading, spacing: 0) {
                reviewContent(cardSize: geo.size)
                Spacer(minLength: 16)
                StudyCardFooter(label: showCardLabel ? cardLabel : nil, isCurrent: isCurrentLearning)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .flashcardStyle()
    }

    // MARK: - Review Mode

    private func reviewContent(cardSize: CGSize) -> some View {
        let cardWidth = cardSize.width
        let refSize = Self.scaledTypeSize(base: 18, extra: 3.25, cardWidth: cardWidth)
        let titleSectionSize = Self.scaledTypeSize(base: 16, extra: 2.75, cardWidth: cardWidth)
        let verseGap = verseLineSpacing(cardWidth: cardWidth)

        // Size the verse to the height the layout actually leaves after the
        // reference, title row, gaps and card label — so it fills
        // the card and never truncates, instead of guessing from word count.
        let refWidth = verse.pinnedVersion == nil ? cardWidth : max(1, cardWidth - 76)
        let refH = VerseFit.height("\(verse.book) \(verse.reference)", width: refWidth, size: refSize, style: .reference, lineSpacing: 0)
        let titleH = verse.titleWords.isEmpty ? 0 :
            VerseFit.height(verse.title, width: cardWidth, size: titleSectionSize, style: .title, lineSpacing: 4) + 8
        // Count everything below the verse so the fit target matches the space
        // that's actually free: the card's own bottom spacer + label.
        // Undercounting here picks a font one step too big — which is exactly
        // what made long verses overflow and truncate.
        let reserved = refH + 12 + titleH + (showCardLabel ? 40 : 24)
        let avail = max(48, cardSize.height - reserved)
        let verseSize = VerseFit.fontSize(verse.verse, width: cardWidth, height: avail,
                                          lineSpacing: verseGap, minSize: 10,
                                          maxSize: Self.scaledTypeSize(base: 16, extra: 3, cardWidth: cardWidth))

        return VStack(alignment: .leading, spacing: 0) {
            CardReference(verse: verse, size: refSize)

            Spacer().frame(height: 12)

            if !verse.titleWords.isEmpty {
                sectionView(.title,
                             words: verse.titleWords,
                             revealed: titleRevealedCount,
                             cardWidth: cardWidth,
                             font: CardFont.font(.title, size: titleSectionSize))

                Spacer().frame(height: 8)
            }
            sectionView(.verse,
                         words: verse.verseWords,
                         revealed: verseRevealedCount,
                         cardWidth: cardWidth,
                         font: CardFont.font(.body, size: verseSize),
                         fillsRemainingSpace: true)
        }
    }

    // MARK: - Section View

    /// - Parameter fillsRemainingSpace: give this section the card's leftover
    ///   vertical space as tap target. Set on the verse (the last section), so the
    ///   empty area beneath it — which visually reads as part of the verse — selects
    ///   the verse instead of doing nothing.
    @ViewBuilder
    private func sectionView(_ section: CardSection, words: [String], revealed: Int, cardWidth: CGFloat, font: Font,
                             fillsRemainingSpace: Bool = false) -> some View {
        let isActive   = (activeSection == section)
        let isComplete = revealed >= words.count && !words.isEmpty
        let verseGap = verseLineSpacing(cardWidth: cardWidth)

        HStack(alignment: .top, spacing: 4) {
            Group {
                if isComplete {
                    completedText(words, font: font)
                } else if isActive {
                    activeText(words: words, revealed: revealed, font: font)
                        .animation(AppMotion.control, value: revealed)
                } else {
                    inactiveText(section: section, words: words, revealed: revealed, font: font)
                }
            }
            .lineSpacing(section == .verse ? verseGap : 4)
            .minimumScaleFactor(section == .verse ? 0.6 : 1)

            if isComplete {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(AppColour.good)
                    .font(.system(size: 10))
            }
        }
        .overlay(alignment: .leading) {
            if isActive && !isComplete {
                RoundedRectangle(cornerRadius: 0.5, style: .continuous)
                    .fill(Color.accentColor)
                    .frame(width: 2)
                    .offset(x: -6)
            }
        }
        // Stretch the tap target past the glyphs: full card width, and for the verse
        // all the way down through the blank space below it. Aiming at the text
        // itself was a needle-thread — with no hints a whole section is the single
        // word "Verse", leaving most of the card dead to taps. Applied *after* the
        // active-section overlay so the accent bar still hugs the text rather than
        // running the height of the card.
        .frame(maxWidth: .infinity,
               maxHeight: fillsRemainingSpace ? .infinity : nil,
               alignment: .topLeading)
        .contentShape(Rectangle())
        // A finished section (all words revealed) can't be re-focused — tapping it
        // shouldn't pull the keyboard off the section you're still working on.
        .onTapGesture { if !isComplete { onSectionTap?(section) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WordHints.spoken(section: section == .title ? "Title" : "Verse", words: words, revealed: revealed))
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    // MARK: - Text Builders
    //
    // SwiftUI's `Text` concatenation is the only way to mix per-word colours inline,
    // so these functions reduce over word arrays to build a single attributed `Text`.

    private func completedText(_ words: [String], font: Font) -> Text {
        words.enumerated().reduce(Text("")) { acc, pair in
            let (i, word) = pair
            let sep = i < words.count - 1 ? " " : ""
            return acc + Text(word + sep).foregroundStyle(Color.primary).font(font)
        }
    }

    private func activeText(words: [String], revealed: Int, font: Font) -> Text {
        if faded == WordHints.mostFaded {
            guard revealed > 0 else { return placeholder(for: activeSection) }
            return words.prefix(revealed).enumerated().reduce(Text("")) { acc, pair in
                let (i, word) = pair
                let sep = i < revealed - 1 ? " " : ""
                return acc + Text(word + sep).foregroundStyle(Color.primary).font(font)
            }
        }
        return words.enumerated().reduce(Text("")) { acc, pair in
            let (i, word) = pair
            let sep = i < words.count - 1 ? " " : ""
            if i < revealed {
                return acc + Text(word + sep).foregroundStyle(Color.primary).font(font)
            } else if i == revealed {
                return acc + Text(masked(word) + sep).foregroundStyle(hints(i) ? Color.accentColor : .clear).font(font)
            } else {
                // Semantic `.tertiary` adapts to both modes instead of the old
                // hardcoded `.gray.opacity(0.28)`, which fell below AA in dark.
                return acc + Text(masked(word) + sep).foregroundStyle(hints(i) ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.clear)).font(font)
            }
        }
    }

    private func inactiveText(section: CardSection, words: [String], revealed: Int, font: Font) -> Text {
        if faded == WordHints.mostFaded {
            guard revealed > 0 else { return placeholder(for: section) }
            return words.prefix(revealed).enumerated().reduce(Text("")) { acc, pair in
                let (i, word) = pair
                let sep = i < revealed - 1 ? " " : ""
                return acc + Text(word + sep).foregroundStyle(.secondary).font(font)
            }
        }
        // Keep already-revealed words visible (de-emphasized) even when this
        // isn't the active section. Switching sections must NOT hide the
        // progress you've made — only the still-masked words stay hidden.
        return words.enumerated().reduce(Text("")) { acc, pair in
            let (i, word) = pair
            let sep = i < words.count - 1 ? " " : ""
            if i < revealed {
                return acc + Text(word + sep).foregroundStyle(.secondary).font(font)
            }
            return acc + Text(masked(word) + sep).foregroundStyle(hints(i) ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear)).font(font)
        }
    }

    private func placeholder(for section: CardSection) -> Text {
        Text(section == .title ? "Title" : "Verse")
            .font(CardFont.font(.body, size: 18))
            .foregroundStyle(.tertiary)
    }

    private func hints(_ index: Int) -> Bool { WordHints.showsBlank(word: index, faded: faded) }

    private func masked(_ word: String) -> String {
        String(word.map { $0.isLetter ? "_" : $0 })
    }
}

#Preview {
    FlashcardView(
        verse: packsNIV84.first!.verses[0],
        cardLabel: "A-1 · TMS 60",
        titleRevealedCount: 0,
        verseRevealedCount: 0,
        activeSection: .verse
    )
    .aspectRatio(5.0 / 3.0, contentMode: .fit)
    .padding(24)
    .background(AppColour.page)
}

struct CardReference: View {
    let verse: Verse
    let size: CGFloat

    var body: some View {
        HStack(spacing: 8) {
            Text("\(verse.book) \(verse.reference)")
                .font(CardFont.font(.reference, size: size))
            if let code = verse.pinnedVersion {
                Spacer(minLength: 0)
                Text(VerseTranslation.badgeLabel(code))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color(.tertiarySystemFill)))
                    .fixedSize()
                    .accessibilityLabel(code == "KJV" ? "King James Version" : VerseTranslation.displayName(code))
            }
        }
        .accessibilityElement(children: .combine)
    }
}
