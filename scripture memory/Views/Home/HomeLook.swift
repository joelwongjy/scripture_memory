import SwiftUI

extension View {
    func floatingCard(radius: CGFloat = 24) -> some View { modifier(FloatingCard(radius: radius)) }
}

private struct FloatingCard: ViewModifier {
    let radius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let isDark = colorScheme == .dark
        content
            .background {
                shape
                    .fill(AppColour.card)
                    .shadow(color: .black.opacity(isDark ? 0 : 0.2), radius: 10, y: 6)
            }
            .overlay { shape.strokeBorder(AppColour.line.opacity(isDark ? 1 : 0), lineWidth: 1) }
    }
}

struct RoundSymbol: View {
    static let sideInset: CGFloat = -5
    let name: String
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Image(systemName: name)
            .font(.footnote.weight(.bold))
            .foregroundStyle(AppColour.ink)
            .frame(width: 34, height: 34)
            .background(AppColour.quiet, in: Circle())
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.35)
    }
}

struct PackFan: View {
    let packs: [Pack]
    var width: CGFloat = 78

    var body: some View {
        let shown = Array(packs.prefix(3))
        let middle = Double(shown.count - 1) / 2
        ZStack {
            ForEach(Array(shown.enumerated().reversed()), id: \.element.id) { i, pack in
                let offset = Double(i) - middle
                PackCover(pack: pack, cornerRadius: 7, showsShadow: false)
                    .frame(width: width, height: width / AppLayout.cardAspect)
                    .overlay { RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(.black.opacity(0.08), lineWidth: 0.5) }
                    .shadow(color: .black.opacity(0.16), radius: 5, y: 3)
                    .rotationEffect(.degrees(offset * 9))
                    .offset(x: offset * width * 0.2, y: abs(offset) * 5 + offset * 3)
            }
        }
        .frame(width: width * (shown.count < 2 ? 1 : shown.count == 2 ? 1.245 : 1.45), height: width * 0.9)
        .accessibilityHidden(true)
    }
}

struct VerseCardFan: View {
    private static let width: CGFloat = 84
    private static let lines: [CGFloat] = [66, 66, 66, 38]

    var body: some View {
        ZStack {
            card(isFront: false).rotationEffect(.degrees(9)).offset(x: 14, y: 5)
            card(isFront: false).rotationEffect(.degrees(1)).offset(x: 3, y: -2)
            card(isFront: true).rotationEffect(.degrees(-8)).offset(x: -10, y: 2)
        }
        .paperAppearance()
        .accessibilityHidden(true)
    }

    private func card(isFront: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        return VStack(alignment: .leading, spacing: 0) {
            if isFront {
                Text("John 3:16")
                    .font(CardFont.font(.reference, size: 9))
                    .foregroundStyle(PouchInk.body)
                    .fixedSize()
                    .alignmentGuide(.bottom) { $0[.firstTextBaseline] }
                    .frame(height: 6.3, alignment: .bottom)
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Self.lines.indices, id: \.self) { i in
                        Capsule().fill(PouchInk.body.opacity(0.22)).frame(width: Self.lines[i], height: 2)
                    }
                }
            }
        }
        .dynamicTypeSize(.large)
        .padding(9)
        .frame(width: Self.width, height: Self.width / AppLayout.cardAspect, alignment: .topLeading)
        .background(PouchInk.paper, in: shape)
        .overlay { shape.strokeBorder(PouchInk.edgeLine, lineWidth: 0.5) }
        .shadow(color: .black.opacity(0.14), radius: 5, y: 3)
    }
}

struct TestPaper: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            sheet(lines: false).rotationEffect(.degrees(7)).offset(x: 9, y: 2)
            sheet(lines: true).rotationEffect(.degrees(-4)).offset(x: -5)
        }
        .paperAppearance()
        .accessibilityHidden(true)
    }

    private func sheet(lines: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if lines {
                ForEach(1..<5) { n in
                    HStack(spacing: 5) {
                        Text("\(n)")
                            .font(.system(size: 8, weight: .bold, design: .rounded))
                            .foregroundStyle(AppColour.ink)
                            .frame(width: 7)
                        Capsule()
                            .fill(Color.black.opacity(0.16))
                            .frame(width: [30, 22, 33, 26][n - 1], height: 3)
                    }
                    .frame(height: 9)
                }
            }
        }
        .frame(width: 62, height: 78)
        .background(Color(white: colorScheme == .dark ? 0.9 : 0.995), in: .rect(cornerRadius: 6, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(.black.opacity(0.07), lineWidth: 0.5) }
        .shadow(color: .black.opacity(0.14), radius: 5, y: 3)
    }
}
