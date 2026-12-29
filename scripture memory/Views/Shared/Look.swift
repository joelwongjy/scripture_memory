import SwiftUI
import TipKit

struct ScreenIntro: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: symbol)
                .font(.title2.weight(.semibold))
                .foregroundStyle(AppColour.ink)
                .padding(20)
                .background(AppColour.quiet, in: Circle())
                .accessibilityHidden(true)
            VStack(spacing: 6) {
                Text(title).font(.title2.weight(.bold)).foregroundStyle(AppColour.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(message).font(.body).foregroundStyle(AppColour.grey)
            }
        }
        .multilineTextAlignment(.center)
    }
}

struct TitledSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        AppSection(title: title) { content }
    }
}

struct Radio: View {
    let isOn: Bool

    var body: some View {
        ZStack {
            Circle().strokeBorder(isOn ? AppColour.ink : AppColour.grey, lineWidth: isOn ? 2 : 1)
            if isOn { Circle().fill(AppColour.ink).padding(5) }
        }
        .frame(width: 24, height: 24)
        .accessibilityHidden(true)
    }
}

struct EmptyMessage<Actions: View>: View {
    let title: String
    let symbol: String
    let message: String
    @ViewBuilder var actions: Actions

    var body: some View {
        ContentUnavailableView {
            ScreenIntro(symbol: symbol, title: title, message: message)
        } actions: {
            actions
        }
    }
}

extension EmptyMessage where Actions == EmptyView {
    init(title: String, symbol: String, message: String) {
        self.init(title: title, symbol: symbol, message: message) { EmptyView() }
    }
}

struct InkButtonStyle: ButtonStyle {
    var fills = true
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(fills ? .headline : .subheadline.weight(.semibold))
            .foregroundStyle(AppColour.onInk)
            .multilineTextAlignment(.center)
            .padding(.horizontal, fills ? 20 : 16)
            .frame(maxWidth: fills ? .infinity : nil, minHeight: fills ? 52 : 44)
            .background(AppColour.ink, in: .rect(cornerRadius: fills ? 12 : 8, style: .continuous))
            .opacity(isEnabled ? 1 : 0.3)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(AppMotion.repeated, value: configuration.isPressed)
    }
}

struct QuietButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(AppColour.ink)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(AppColour.quiet, in: .rect(cornerRadius: 12, style: .continuous))
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(AppMotion.repeated, value: configuration.isPressed)
    }
}

struct CountStepper: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        HStack(spacing: 0) {
            Button { step(-1) } label: { RoundSymbol(name: "minus") }
                .disabled(value <= range.lowerBound)
            Text("\(value)")
                .monospacedDigit()
                .foregroundStyle(AppColour.ink)
                .frame(minWidth: 32)
            Button { step(1) } label: { RoundSymbol(name: "plus") }
                .disabled(value >= range.upperBound)
        }
        .buttonStyle(.borderless)
        .buttonRepeatBehavior(.enabled)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(value)")
        .accessibilityAdjustableAction { step($0 == .increment ? 1 : -1) }
    }

    private func step(_ change: Int) {
        let next = min(max(value + change, range.lowerBound), range.upperBound)
        guard next != value else { return }
        value = next
        HapticEngine.light()
    }
}

struct TitleTabs<Value: Hashable>: View {
    let options: [(title: String, value: Value)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 16) {
            ForEach(options, id: \.value) { option in
                let isSelected = option.value == selection
                Button {
                    withAnimation(AppMotion.repeated) { selection = option.value }
                } label: {
                    Text(option.title)
                        .font(.title.weight(.bold))
                        .foregroundStyle(isSelected ? AppColour.ink : AppColour.fieldLine)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(minHeight: AppLayout.minimumTapSize)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .contain)
    }
}

struct StatRow: View {
    let stats: [(label: String, value: String)]
    @Environment(\.dynamicTypeSize) private var dynamicType

    var body: some View {
        let layout = dynamicType.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ForEach(Array(stats.enumerated()), id: \.offset) { i, stat in
                if i > 0, !dynamicType.isAccessibilitySize {
                    Rectangle().fill(AppColour.line).frame(width: 1, height: 36)
                }
                VStack(spacing: 2) {
                    Text(stat.value)
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(AppColour.ink)
                    Text(stat.label)
                        .font(.footnote)
                        .foregroundStyle(AppColour.grey)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

struct PanelTipStyle: TipViewStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                configuration.title?.font(.headline).foregroundStyle(AppColour.ink)
                configuration.message?.font(.subheadline).foregroundStyle(AppColour.grey)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button { configuration.tip.invalidate(reason: .tipClosed) } label: { RoundSymbol(name: "xmark") }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss tip")
                .padding(.top, -8)
                .padding(.trailing, -10)
        }
        .padding(AppLayout.panelPadding)
        .outlined()
    }
}
