import SwiftUI

extension View {
    func floatingCard(radius: CGFloat = 28) -> some View { modifier(FloatingCard(radius: radius)) }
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
                    .fill(Color(isDark ? .secondarySystemBackground : .systemBackground))
                    .shadow(color: .black.opacity(isDark ? 0 : 0.05), radius: 2, y: 1)
                    .shadow(color: .black.opacity(isDark ? 0 : 0.09), radius: 16, y: 6)
            }
            .overlay { shape.strokeBorder(Color.primary.opacity(isDark ? 0 : 0.05), lineWidth: 0.5) }
    }
}

struct RoundSymbol: View {
    let name: String

    var body: some View {
        Image(systemName: name)
            .font(.footnote.weight(.bold))
            .foregroundStyle(Color.primary)
            .frame(width: 34, height: 34)
            .background(Color(.secondarySystemFill), in: Circle())
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}

struct InkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color(.systemBackground))
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Color.primary, in: .rect(cornerRadius: 16, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(AppMotion.repeated, value: configuration.isPressed)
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
                    .overlay { RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(.white.opacity(0.7), lineWidth: 1) }
                    .shadow(color: .black.opacity(0.16), radius: 5, y: 3)
                    .rotationEffect(.degrees(offset * 9))
                    .offset(x: offset * width * 0.2, y: abs(offset) * 5 + offset * 3)
            }
        }
        .frame(width: width * 1.45, height: width * 0.9)
        .accessibilityHidden(true)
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
                            .foregroundStyle(Color.accentColor)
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
