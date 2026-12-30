import SwiftUI

// MARK: - Pack Cover

/// Renders at a fixed 340pt design canvas and scales uniformly to any actual width.
/// Font sizes and layout are written once — no compact/full variants needed.
struct PackCover: View {
    let pack: Pack
    var isCurrentPack: Bool = false
    /// The pack grid's rounded tile by default; the pouch shows the same cover
    /// as a square-cornered printed card with no shadow of its own.
    var cornerRadius: CGFloat = AppLayout.cardRadius
    var showsShadow: Bool = true

    private static let designWidth:  CGFloat = 340
    private static let designHeight: CGFloat = designWidth * 3 / 5  // 5:3

    /// The one horizontal inset every element on a cover measures from, left and
    /// right alike.
    ///
    /// The printed pack doesn't work this way — its 242 runs nearly to the card
    /// edge while the title and Navigators mark sit well inside, which is fine on
    /// a physical card you hold one at a time. Reproduced in a two-column grid it
    /// just reads as bad centring, so fidelity loses to symmetry here.
    private static let contentInset: CGFloat = 28

    private var isDEP:        Bool  { pack.name.hasPrefix("DEP") }
    private var isTMS180:     Bool  { pack.name.hasPrefix("TMS 180") }
    private var isFavorites:  Bool  { pack.name == FavoritesStore.packName }

    private var fieldColor:   Color { pack.fieldColor }
    private var fieldIsLight: Bool  { pack.fieldIsLight }
    private var inkColor:     Color { pack.inkColor }
    private var baseColor:    Color { (Color(hex: pack.color) ?? .gray).muted }
    private var displayTitle: String {
        isDEP ? pack.name
                    .replacingOccurrences(of: "DEP ", with: "")
                    .replacingOccurrences(of: ": ",  with: ". ")
              : pack.name
    }

    private var borderColor: Color {
        // The white-stock DEP pack needs a real edge or it dissolves into the
        // grouped background behind it.
        if isDEP { return fieldIsLight ? Color(.separator).opacity(0.5) : .white.opacity(0.08) }
        if pack.name == "TMS 60" { return Color(.separator).opacity(0.3) }
        return .clear
    }

    private var shadowOpacity: Double { pack.name == "TMS 60" ? 0.08 : 0.12 }

    var body: some View {
        Color.clear
            .aspectRatio(5.0 / 3.0, contentMode: .fit)
            .overlay(
                GeometryReader { geo in
                    let scale = geo.size.width / Self.designWidth
                    cardContent
                        .frame(width: Self.designWidth, height: Self.designHeight)
                        .clipped()
                        .scaleEffect(scale, anchor: .topLeading)
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).stroke(borderColor, lineWidth: 0.5))
            .shadow(color: .black.opacity(showsShadow ? shadowOpacity : 0), radius: 8, x: 0, y: 4)
            .overlay(alignment: .topTrailing) {
                if isCurrentPack { currentPackBadge.padding(8) }
            }
    }

    /// "Current" chip marking the pack that holds the learning cursor. White
    /// capsule so it reads on any cover colour.
    private var currentPackBadge: some View {
        HStack(spacing: 3) {
            Image(systemName: "bookmark.fill").font(.system(size: 9, weight: .bold))
            Text("Current").font(.system(size: 10, weight: .bold))
        }
        .foregroundStyle(Color(white: 0.13))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(.white))
        .shadow(color: .black.opacity(0.18), radius: 3, x: 0, y: 1)
        .accessibilityLabel("Current pack")
    }

    @ViewBuilder
    private var cardContent: some View {
        if pack.isUserMade                   { oyoCover          }
        else if isFavorites                  { favoritesCover    }
        else if isDEP                        { depCover          }
        else if isTMS180                     { tms180Cover       }
        else if pack.name == "TMS 60"        { tmsCover          }
        else if pack.name == "5 Assurances"  { assurancesCover   }
        else                                 { genericCover      }
    }

    // MARK: 5 Assurances Style
    //
    // After the cover of *Lessons on Assurance*, the book these five verses are
    // drawn from: olive field, a leaf-and-tendril line drawing, the title set in
    // serif with the second word carrying the weight, and the "Growing in Christ
    // Series" block in a darker band along the bottom.

    private var assurancesCover: some View {
        let band = fieldColor.darkened(by: 0.34)
        return ZStack {
            fieldColor

            LeafBranch()
                .stroke(Color.white.opacity(0.42), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                .frame(width: 168, height: 132)
                .offset(x: 78, y: -4)

            // One line at the same weight as every other cover's title.
            //
            // This started as the book's own treatment — a small "Lessons on"
            // over a large "ASSURANCE" — which looked right in isolation and
            // wrong in the grid: a 37pt word beside DEP's 23pt titles made this
            // pack shout, and the tiny "5" above it read as a stray number
            // rather than part of the name. The serif, the leaf and the series
            // band carry the book's character; the title doesn't have to.
            VStack(alignment: .leading, spacing: 0) {
                Text("5 Assurances")
                    .font(.system(size: 24, design: .serif))
                    .foregroundStyle(.white)
                    .tracking(0.3)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.leading, 26).padding(.top, 18).padding(.trailing, 110)

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                HStack(alignment: .bottom) {
                    Text("\(pack.verses.count) cards")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                    Spacer(minLength: 8)
                    VStack(alignment: .trailing, spacing: -1) {
                        Text("Growing in")
                            .font(.system(size: 9, design: .serif))
                            .foregroundStyle(.white.opacity(0.75))
                        Text("CHRIST")
                            .font(.system(size: 16, weight: .semibold, design: .serif))
                            .foregroundStyle(.white)
                            .tracking(1.5)
                        Text("Series")
                            .font(.system(size: 9, design: .serif))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity)
                .background(band)
            }
        }
    }

    // MARK: Favourites Style

    /// Deliberately unlike the published covers around it: this one is the user's
    /// own collection, not a booklet, and it shouldn't read as another product.
    private var favoritesCover: some View {
        ZStack {
            baseColor

            Image(systemName: "star.fill")
                .font(.system(size: 150))
                .foregroundStyle(.white.opacity(0.1))
                .offset(x: 95, y: 10)

            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(.white.opacity(0.9))
                    Text(pack.name)
                        .font(.system(size: 20, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    Spacer()
                    Text("\(pack.verses.count) starred")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.65))
                }
                Spacer()
            }
            .padding(18)
        }
    }

    // MARK: DEP 242 Style
    //
    // Faithful to the printed pack: numbered title top-left in plain sans, the
    // gold DEP wordmark with an outlined 242 tucked under it bottom-right, and
    // the Navigators mark bottom-left. Pack 1 is white stock with red type; the
    // rest are white on a solid field.

    /// Ink for the DEP/242 lockup.
    ///
    /// Two inks, split by hue, plus a watermark on the white-stock pack.
    ///
    /// The warm half (red, orange, yellow, green) all carry the *same* pale
    /// cream-gold — pack 5's green field has a yellow wordmark, not a green one,
    /// so this is a second ink rather than a tint of the field. It is much paler
    /// than a saturated gold: against the yellow pack it's barely a shade lighter
    /// than the field, which is exactly how that one prints.
    ///
    /// The cool half (sky, royal, violet) is *not* white, which is what this
    /// assumed and what read wrong on packs 6–8. Each carries a lightened version
    /// of its own field colour: the violet pack's wordmark is periwinkle, the
    /// royal pack's a pale steel blue, the sky pack's a near-white ice blue.
    /// Deriving it from the field reproduces all three from one rule.
    ///
    /// Decided by hue rather than by pack name, so a colour edited later in
    /// Supabase picks the right ink on its own.
    private var depGold: Color {
        if fieldIsLight { return Color(red: 0.91, green: 0.83, blue: 0.78) }

        let ui = UIColor(fieldColor)
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let degrees = h * 360
        let isCool = degrees >= 185 && degrees <= 300      // sky through violet
        // 0.62 toward white, not 1.0: enough separation from the field to read at
        // a glance while keeping the hue that's plainly there on the printed card.
        return isCool ? fieldColor.lightened(by: 0.62)
                      : Color(red: 0.94, green: 0.86, blue: 0.55)
    }

    private var depCover: some View {
        ZStack {
            fieldColor

            VStack {
                HStack {
                    // The cover renders on a fixed canvas and scales uniformly, so
                    // whether a title wraps depends on this size alone. Sized so the
                    // longest titles ("7. The Lordship of Christ") stay on one line.
                    Text(displayTitle)
                        .font(.system(size: 25, weight: .medium))
                        .foregroundStyle(inkColor)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                // Top padding is tuned by eye: the line box carries ascender space
                // above the cap, so equal numbers don't give equal-looking gaps.
                .padding(.leading, Self.contentInset)
                .padding(.trailing, Self.contentInset)
                .padding(.top, 18)
                Spacer(minLength: 0)
            }

            // DEP / NIV / 242 lockup, positioned from measurements off the
            // printed pack: 242 runs almost to the edge, DEP sits well inside it,
            // and NIV is tucked into the gap between them.
            ZStack(alignment: .bottomTrailing) {
                OutlinedText(text: "242",
                             font: .system(size: 64, weight: .black).italic(),
                             stroke: depGold,
                             fill: fieldColor,
                             width: 1.5)
                    .padding(.trailing, Self.contentInset)
                    .padding(.bottom, 6)

                // Lifted clear of the 242's cap height so the glyphs don't touch.
                Text("DEP")
                    .font(.system(size: 42, weight: .black))
                    .italic()
                    .tracking(-0.5)
                    .foregroundStyle(depGold)
                    .padding(.trailing, Self.contentInset + 59)
                    .padding(.bottom, 62)

                // Clear above the 242, not tucked into it.
                //
                // On the printed pack this sits right in the notch above the
                // numeral, and copying that measurement literally reads as a
                // collision on screen: the italic slant throws the last "2"'s
                // top-right corner out underneath it, and the outlined numeral is
                // drawn with a stroke that widens its bounds further. Given the
                // choice between matching a tight print detail and looking
                // deliberate, this takes the clearance.
                // Serif, unlike everything else in the lockup. DEP, 242 and the
                // Navigators wordmark are all sans on the printed pack — a heavy
                // geometric italic and a condensed grotesque — but the translation
                // mark is set in a roman italic with visible serifs.
                Text("NIV")
                    .font(.system(size: 13, weight: .semibold, design: .serif))
                    .italic()
                    .foregroundStyle(depGold)
                    .padding(.trailing, Self.contentInset + 3)
                    .padding(.bottom, 72)
            }
            // Fill the card. Without this the ZStack shrinks to fit the lockup and
            // the enclosing ZStack centres that block in the middle of the cover —
            // the `bottomTrailing` alignment then only positions the three pieces
            // relative to each other, not against the card. The paddings above are
            // all measured from the card's own edges, so they only mean anything
            // once this stack actually spans it.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)

            VStack {
                Spacer(minLength: 0)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Image(systemName: "moon.fill")
                                .font(.system(size: 11))
                            Text("THE NAVIGATORS")
                                .font(.system(size: 12, weight: .medium))
                                .tracking(0.2)
                        }
                        // The printed card carries the price here. A price means
                        // nothing in the app, so the slot keeps its shape and
                        // says something worth knowing instead.
                        Text("\(pack.verses.count) cards")
                            .font(.system(size: 10))
                            .opacity(0.8)
                    }
                    .foregroundStyle(inkColor)
                    Spacer(minLength: 0)
                }
                // The 10pt line has little descender slack, so it needs more
                // padding to sit the same optical distance from the edge.
                .padding(.leading, Self.contentInset).padding(.bottom, 15)
            }
        }
    }

    // MARK: TMS 180 Style
    //
    // "series N" small at top-right, the title right-aligned and bold beneath it,
    // and the Korean publisher line bottom-left.

    private var tms180Cover: some View {
        ZStack {
            fieldColor

            VStack(alignment: .trailing, spacing: 4) {
                Text(seriesLabel)
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.95))
                Text(seriesTitle)
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.trailing)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.trailing, 20).padding(.top, 16).padding(.leading, 20)

            VStack {
                Spacer(minLength: 0)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text("네비게이토")
                                .font(.system(size: 13, weight: .semibold))
                            Image(systemName: "moon.fill")
                                .font(.system(size: 10))
                            Text("출판사")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        Text("TO KNOW CHRIST AND TO MAKE HIM KNOWN")
                            .font(.system(size: 7, weight: .medium))
                            .tracking(0.2)
                    }
                    .foregroundStyle(.white.opacity(0.92))
                    Spacer(minLength: 0)
                    Text("\(pack.verses.count) cards")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.7))
                }
                .padding(.horizontal, 20).padding(.bottom, 12)
            }
        }
    }

    /// `TMS 180 · Growing in Faith` -> `series 3`, from the pack's own position
    /// in the series rather than anything in its name.
    private var seriesLabel: String {
        let code = VerseNumbering.packCode(for: pack.name)   // "TMS 180 S3"
        let number = code.split(separator: "S").last.map(String.init) ?? ""
        return number.isEmpty ? "" : "series \(number)"
    }

    /// The part after the separator — the title as printed on the pack.
    private var seriesTitle: String {
        pack.name.components(separatedBy: " · ").last ?? pack.name
    }

    // MARK: TMS 60 Style
    //
    // Same 340×204 canvas. One cream field; title + “60” row are one leading-aligned stack, centered
    // as a whole (horizontal + vertical) so the hero isn’t left-weighted inside a wide column.

    private var tmsCover: some View {
        // Slightly shorter footer band so title + hero can use more of the 204pt-tall canvas.
        let footerReserve = CGFloat(36)
        let panel = Color(red: 0.98, green: 0.97, blue: 0.95)

        return ZStack(alignment: .bottom) {
            panel

            VStack(spacing: 0) {
                Spacer(minLength: 0)

                HStack {
                    Spacer(minLength: 0)
                    VStack(alignment: .leading, spacing: 10) {
                        Spacer()
                        Text("주제별 성경암송")
                            .font(.system(size: 20, weight: .medium, design: .serif))
                            .foregroundStyle(.black)
                            .tracking(0.4)
                            .lineLimit(2)
                            .minimumScaleFactor(0.68)
                            .multilineTextAlignment(.leading)

                        HStack(alignment: .center, spacing: 8) {
                            Text("60")
                                .font(.system(size: 108, weight: .black, design: .monospaced))
                                .foregroundStyle(baseColor)
                                .lineLimit(1)
                                .minimumScaleFactor(0.34)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("개역한글판")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 9).padding(.vertical, 5)
                                    .background(Capsule().fill(baseColor))
                                Text("구절")
                                    .font(.system(size: 62, weight: .bold, design: .monospaced))
                                    .foregroundStyle(baseColor)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.38)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, footerReserve)

            HStack(alignment: .center, spacing: 5) {
                Text("TO KNOW CHRIST AND TO MAKE HIM KNOWN")
                    .font(.system(size: 8.5, weight: .medium, design: .serif))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Spacer(minLength: 2)
                HStack(spacing: 4) {
                    Text("네비게이토").tracking(0.25)
                    Image(systemName: "moon.fill")
                        .font(.system(size: 9))
                    Text("출판사").tracking(0.25)
                }
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .fixedSize(horizontal: true, vertical: false)
            }
            .foregroundStyle(.black.opacity(0.78))
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(Color.green.opacity(0.15))
        }
    }

    // MARK: OYO Style

    private static let kadeuTracking: CGFloat = 10

    private static let oyoTitleFont = Font.system(size: 58, weight: .regular, design: .serif)

    private var oyoCover: some View {
        ZStack {
            fieldColor

            VStack(spacing: 0) {
                Text("자신만의 성경암송을 위한 빈카드")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .tracking(0.6)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("(\(UserPack.subtitle) Card)")
                    .font(.system(size: 11, weight: .regular, design: .serif))
                    .padding(.top, 2)
                Text(" ")
                    .font(Self.oyoTitleFont)
                    .frame(maxWidth: .infinity)
                    .hidden()
                    .overlay {
                        Text(pack.name)
                            .font(Self.oyoTitleFont)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(0.32)
                    }
                    .padding(.top, 4)
                Text("카드")
                    .font(.system(size: 34, weight: .semibold))
                    .tracking(Self.kadeuTracking)
                    .padding(.leading, Self.kadeuTracking)
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("네비게이토")
                    Image(systemName: "moon.fill").font(.system(size: 9))
                    Text("출판사")
                    Spacer(minLength: 0)
                    Text(pack.verses.count == 1 ? "1 card" : "\(pack.verses.count) cards")
                        .font(.system(size: 11, weight: .medium))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .overlay(RoundedRectangle(cornerRadius: 2).stroke(inkColor.opacity(0.8), lineWidth: 0.8))
                }
                .font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(inkColor.opacity(0.94))
            .padding(.horizontal, Self.contentInset)
            .padding(.top, 16)
            .padding(.bottom, 14)
        }
    }

    // MARK: Generic Style

    private var genericCover: some View {
        ZStack {
            baseColor

            if !pack.accentText.isEmpty {
                Text(pack.accentText)
                    .font(.system(size: 64, weight: .black, design: .rounded))
                    .foregroundStyle(.white.opacity(0.1))
                    .offset(x: 80)
            }

            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text(pack.name)
                        .font(.system(size: 20, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    Spacer()
                    Text("\(pack.verses.count) cards")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                }
                Spacer()
                VStack {
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.35))
                }
            }
            .padding(18)
        }
    }
}

// MARK: - Pack Inks

extension Pack {
    /// The printed field colour, used as authored.
    ///
    /// Not `.muted`. That knocked 45% off the saturation and 30% off the
    /// brightness of every cover — a reasonable hedge when the colours came from
    /// a website where anyone could pick neon green, but these are read off the
    /// physical packs and are already flat print inks. Muting them just made
    /// every pack look like a washed-out version of itself.
    var fieldColor: Color { Color(hex: color) ?? .gray }

    /// Perceived lightness of the field, so type can pick its own colour.
    ///
    /// DEP 1 is printed on white stock with red type while the rest are white on
    /// solid colour — driving that off luminance rather than the pack's name
    /// means a colour changed later in Supabase stays legible on its own.
    /// Only near-white stock counts. The threshold has to sit high: the yellow
    /// pack is 0.74 and the orange 0.66 on this scale, yet both are printed white
    /// on colour like the rest of the set — it's pack 1's white card, at 0.94,
    /// that's the exception. A more intuitive-looking 0.65 flipped three packs to
    /// red type and a ghosted watermark.
    var fieldIsLight: Bool {
        let ui = UIColor(fieldColor)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (0.299 * r + 0.587 * g + 0.114 * b) > 0.85
    }

    /// Type colour for a coloured field: white, or the Navigators red on the
    /// white-stock pack.
    var inkColor: Color {
        fieldIsLight ? Color(red: 0.72, green: 0.16, blue: 0.11) : .white
    }
}
