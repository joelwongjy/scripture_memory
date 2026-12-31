import SwiftUI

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

extension View {
    func textAction(_ font: Font = .subheadline) -> some View {
        self.font(font.weight(.semibold)).underline().foregroundStyle(AppColour.ink)
    }

    func outlined(radius: CGFloat = AppLayout.boxRadius) -> some View {
        background(AppColour.page, in: .rect(cornerRadius: radius, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(AppColour.line, lineWidth: 1) }
    }

    func fieldBox(isFocused: Bool, isWrong: Bool = false) -> some View {
        background(AppColour.page, in: .rect(cornerRadius: AppLayout.boxRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppLayout.boxRadius, style: .continuous)
                    .strokeBorder(isWrong ? AppColour.wrong : isFocused ? AppColour.ink : AppColour.fieldLine,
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

struct InkSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration).toggleStyle(.switch).tint(AppColour.switchOn).padding(.trailing, Desktop.isMac ? -7 : 2)
    }
}

struct AppList<Content: View>: View {
    @State private var system = SystemMarginReader.latest
    @State private var gutter: CGFloat = 0
    @ViewBuilder var content: Content

    private var trailingGap: CGFloat { AppLayout.screenMargin - system.trailing }

    private var rowMargins: NSDirectionalEdgeInsets {
        var margins = system
        margins.trailing += max(0, trailingGap)
        return margins
    }

    var body: some View {
        List {
            Group { content }
                .modifier(TrailingRowMargin(margin: rowMargins.trailing, isNeeded: trailingGap > 0))
                .listRowBackground(AppColour.page)
                .listRowSeparatorTint(AppColour.rule)
        }
        .listStyle(.plain)
        .padding(.leading, AppLayout.screenMargin - system.leading)
        .contentMargins(.trailing, max(0, trailingGap), for: .scrollContent)
        .padding(.trailing, min(0, trailingGap))
        .contentMargins(.trailing, -gutter, for: .scrollIndicators)
        .background { SystemMarginReader(margins: $system, gutter: $gutter) }
        .toggleStyle(InkSwitchStyle())
        .environment(\.systemListMargins, rowMargins)
        .appPage()
    }
}

private struct TrailingRowMargin: ViewModifier {
    let margin: CGFloat
    let isNeeded: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.listRowInsets(.trailing, isNeeded ? margin : nil)
        } else {
            content
        }
    }
}

private struct SystemListMarginsKey: EnvironmentKey {
    static let defaultValue = NSDirectionalEdgeInsets(top: 0, leading: AppLayout.screenMargin, bottom: 0, trailing: AppLayout.screenMargin)
}

private extension EnvironmentValues {
    var systemListMargins: NSDirectionalEdgeInsets {
        get { self[SystemListMarginsKey.self] }
        set { self[SystemListMarginsKey.self] = newValue }
    }
}

private struct AppListRow: ViewModifier {
    let vertical: CGFloat
    @Environment(\.systemListMargins) private var margins

    func body(content: Content) -> some View {
        content.listRowInsets(EdgeInsets(top: vertical, leading: margins.leading, bottom: vertical, trailing: margins.trailing))
    }
}

extension View {
    func appListRow(vertical: CGFloat = 0) -> some View { modifier(AppListRow(vertical: vertical)) }
}

private struct SystemMarginReader: UIViewRepresentable {
    static var latest = NSDirectionalEdgeInsets(top: 0, leading: AppLayout.screenMargin, bottom: 0, trailing: AppLayout.screenMargin)
    @Binding var margins: NSDirectionalEdgeInsets
    @Binding var gutter: CGFloat

    func makeUIView(context: Context) -> Reader {
        let view = Reader()
        view.isUserInteractionEnabled = false
        view.onChange = { margins = $0 }
        view.onGutter = { if gutter != $0 { gutter = $0 } }
        return view
    }

    func updateUIView(_ view: Reader, context: Context) {}

    final class Reader: UIView {
        var onChange: (NSDirectionalEdgeInsets) -> Void = { _ in }
        var onGutter: (CGFloat) -> Void = { _ in }

        override func safeAreaInsetsDidChange() {
            super.safeAreaInsetsDidChange()
            setNeedsLayout()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            var responder = next
            while let current = responder, !(current is UIViewController) { responder = current.next }
            guard let controller = responder as? UIViewController else { return }
            var margins = controller.systemMinimumLayoutMargins
            guard margins.leading > 0 else { return }
            if Desktop.isMac {
                let gutter = controller.view.safeAreaInsets.right
                if gutter > 0 { margins.leading = AppLayout.screenMargin; margins.trailing = AppLayout.screenMargin }
                DispatchQueue.main.async { self.onGutter(gutter) }
            }
            SystemMarginReader.latest = margins
            DispatchQueue.main.async { self.onChange(margins) }
        }
    }
}
