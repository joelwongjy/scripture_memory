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

    @Environment(\.dynamicTypeSize) private var dynamicType

    var body: some View {
        GeometryReader { geo in
            let layout = StudyCardLayout(verse: verse, size: geo.size, growth: dynamicType.studyGrowth, hasLabel: showCardLabel)
            VStack(alignment: .leading, spacing: 0) {
                reviewContent(layout)
                Spacer(minLength: 16)
                StudyCardFooter(label: showCardLabel ? cardLabel : nil, isCurrent: isCurrentLearning, scale: layout.scale)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .flashcardStyle()
    }

    // MARK: - Review Mode

    private func reviewContent(_ layout: StudyCardLayout) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            CardReference(verse: verse, size: layout.referenceSize, scale: layout.scale)

            Spacer().frame(height: 12)

            if !verse.titleWords.isEmpty {
                sectionView(.title,
                             words: verse.titleWords,
                             revealed: titleRevealedCount,
                             layout: layout,
                             font: CardFont.fixed(.title, size: layout.titleSize))

                Spacer().frame(height: 8)
            }
            sectionView(.verse,
                         words: verse.verseWords,
                         revealed: verseRevealedCount,
                         layout: layout,
                         font: CardFont.fixed(.body, size: layout.verseSize),
                         fillsRemainingSpace: true)
        }
    }

    // MARK: - Section View

    /// - Parameter fillsRemainingSpace: give this section the card's leftover
    ///   vertical space as tap target. Set on the verse (the last section), so the
    ///   empty area beneath it — which visually reads as part of the verse — selects
    ///   the verse instead of doing nothing.
    @ViewBuilder
    private func sectionView(_ section: CardSection, words: [String], revealed: Int, layout: StudyCardLayout, font: Font,
                             fillsRemainingSpace: Bool = false) -> some View {
        let isActive   = (activeSection == section)
        let isComplete = revealed >= words.count && !words.isEmpty

        HStack(alignment: .top, spacing: 4) {
            Group {
                if isComplete {
                    completedText(words, font: font)
                } else if isActive {
                    activeText(words: words, revealed: revealed, font: font, scale: layout.scale)
                        .animation(AppMotion.control, value: revealed)
                } else {
                    inactiveText(section: section, words: words, revealed: revealed, font: font, scale: layout.scale)
                }
            }
            .lineSpacing(section == .verse ? layout.verseSpacing : layout.titleSpacing)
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

    private func activeText(words: [String], revealed: Int, font: Font, scale: CGFloat) -> Text {
        if faded == WordHints.mostFaded {
            guard revealed > 0 else { return placeholder(for: activeSection, scale: scale) }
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
                return acc + Text(Self.masked(word) + sep).foregroundStyle(hints(i) ? Color.accentColor : .clear).font(font)
            } else {
                // Semantic `.tertiary` adapts to both modes instead of the old
                // hardcoded `.gray.opacity(0.28)`, which fell below AA in dark.
                return acc + Text(Self.masked(word) + sep).foregroundStyle(hints(i) ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.clear)).font(font)
            }
        }
    }

    private func inactiveText(section: CardSection, words: [String], revealed: Int, font: Font, scale: CGFloat) -> Text {
        if faded == WordHints.mostFaded {
            guard revealed > 0 else { return placeholder(for: section, scale: scale) }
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
            return acc + Text(Self.masked(word) + sep).foregroundStyle(hints(i) ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear)).font(font)
        }
    }

    private func placeholder(for section: CardSection, scale: CGFloat) -> Text {
        Text(section == .title ? "Title" : "Verse")
            .font(CardFont.fixed(.body, size: 18 * scale))
            .foregroundStyle(.tertiary)
    }

    private func hints(_ index: Int) -> Bool { WordHints.showsBlank(word: index, faded: faded) }

    static func masked(_ word: String) -> String {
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
    var scale: CGFloat = 1

    var body: some View {
        HStack(spacing: 8) {
            Text("\(verse.book) \(verse.reference)")
                .font(CardFont.fixed(.reference, size: size))
                .fixedSize(horizontal: false, vertical: true)
            if let code = verse.pinnedVersion {
                Spacer(minLength: 0)
                Text(VerseTranslation.badgeLabel(code))
                    .font(.system(size: 11 * TypeScale.small(max(1, scale)), weight: .semibold))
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
