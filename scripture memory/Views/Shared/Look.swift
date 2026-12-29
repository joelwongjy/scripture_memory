import SwiftUI
import TipKit

struct ListHeading: View {
    let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.title3.weight(.semibold))
            .foregroundStyle(AppColour.ink)
            .textCase(nil)
            .padding(.bottom, 2)
            .accessibilityAddTraits(.isHeader)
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
        Section { content } header: { ListHeading(title) }
    }
}

struct EmptyMessage<Actions: View>: View {
    let title: String
    let symbol: String
    let message: String
    @ViewBuilder var actions: Actions

    var body: some View {
        ContentUnavailableView {
            VStack(spacing: 16) {
                Image(systemName: symbol)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColour.ink)
                    .padding(20)
                    .background(AppColour.quiet, in: Circle())
                    .accessibilityHidden(true)
                Text(title).font(.title2.weight(.semibold)).foregroundStyle(AppColour.ink)
            }
        } description: {
            Text(message).font(.body).foregroundStyle(AppColour.grey)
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
            .frame(maxWidth: fills ? .infinity : nil, minHeight: fills ? 52 : 40)
            .background(AppColour.ink, in: .rect(cornerRadius: fills ? 16 : 12, style: .continuous))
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
            .background(AppColour.quiet, in: .rect(cornerRadius: 16, style: .continuous))
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(AppMotion.repeated, value: configuration.isPressed)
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

struct AppList<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        List {
            Group { content }.listRowBackground(AppColour.panel)
        }
        .appPage()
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
        .background(AppColour.panel, in: .rect(cornerRadius: 24, style: .continuous))
    }
}
