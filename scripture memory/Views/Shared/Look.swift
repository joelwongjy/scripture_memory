import SwiftUI
import TipKit

struct ListHeading: View {
    let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.title2.weight(.bold))
            .foregroundStyle(AppColour.ink)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }
}

struct ListNote: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(AppColour.grey)
            .textCase(nil)
            .fixedSize(horizontal: false, vertical: true)
    }
}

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

struct AppSection<Content: View>: View {
    var title: String? = nil
    var note: String? = nil
    var footer: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        Section {
            if title != nil || note != nil {
                VStack(alignment: .leading, spacing: 4) {
                    if let title { ListHeading(title) }
                    if let note { ListNote(note) }
                }
                .padding(.top, title == nil ? 4 : 8)
                .listRowSeparator(.hidden)
            }
            content
            if let footer {
                ListNote(footer).listRowSeparator(.hidden)
            }
        }
        .listSectionSeparator(.hidden)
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

struct SmallQuietLabel: View {
    let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(AppColour.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(AppColour.quiet, in: .rect(cornerRadius: 8, style: .continuous))
            .fixedSize()
    }
}

extension View {
    func outlined(radius: CGFloat = AppLayout.boxRadius) -> some View {
        background(AppColour.page, in: .rect(cornerRadius: radius, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(AppColour.line, lineWidth: 1) }
    }

    func fieldBox(isFocused: Bool, isWrong: Bool = false) -> some View {
        background(AppColour.page, in: .rect(cornerRadius: AppLayout.boxRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppLayout.boxRadius, style: .continuous)
                    .strokeBorder(isWrong ? AppColour.wrong : isFocused ? AppColour.ink : AppColour.line,
                                  lineWidth: isFocused || isWrong ? 2 : 1)
            }
            .animation(AppMotion.repeated, value: isFocused)
            .animation(AppMotion.repeated, value: isWrong)
    }

    func fieldRow() -> some View {
        listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 6, leading: AppLayout.screenMargin, bottom: 6, trailing: AppLayout.screenMargin))
    }
}

struct LabelledField<Field: Hashable>: View {
    let label: String
    let example: String
    @Binding var text: String
    var focus: FocusState<Field>.Binding
    let field: Field
    var isWrong = false
    var keepsExample = false
    var lines: ClosedRange<Int>?

    private var isFocused: Bool { focus.wrappedValue == field }
    private var floats: Bool { isFocused || keepsExample || !text.isEmpty }

    var body: some View {
        ZStack(alignment: .leading) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.caption)
                Text(" ").font(.body)
            }
            .hidden()
            VStack(alignment: .leading, spacing: 2) {
                if floats {
                    Text(label)
                        .font(.caption)
                        .foregroundStyle(isWrong ? AppColour.wrong : AppColour.grey)
                        .accessibilityHidden(true)
                        .transition(.opacity)
                }
                input
                    .font(.body)
                    .foregroundStyle(AppColour.ink)
                    .focused(focus, equals: field)
                    .accessibilityLabel(label)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fieldBox(isFocused: isFocused, isWrong: isWrong)
        .contentShape(.rect)
        .onTapGesture { focus.wrappedValue = field }
        .animation(AppMotion.repeated, value: floats)
    }

    @ViewBuilder
    private var input: some View {
        let prompt = Text(floats ? example : label).foregroundStyle(AppColour.grey)
        if let lines {
            TextField(label, text: $text, prompt: prompt, axis: .vertical).lineLimit(lines)
        } else {
            TextField(label, text: $text, prompt: prompt)
        }
    }
}

struct LabelledChoice: View {
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.caption).foregroundStyle(AppColour.grey)
                Text(value).font(.body).foregroundStyle(AppColour.ink)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.down")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppColour.ink)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .fieldBox(isFocused: false)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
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
            Group { content }
                .listRowBackground(AppColour.page)
                .listRowSeparatorTint(AppColour.rule)
        }
        .listStyle(.plain)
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
        .outlined()
    }
}
