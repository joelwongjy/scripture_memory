import SwiftUI

enum Desktop {
    #if targetEnvironment(macCatalyst)
    static let isMac = true
    #else
    static let isMac = false
    #endif

    static let tap = isMac ? "Click" : "Tap"
}

extension View {
    @ViewBuilder func borderlessOnMac() -> some View {
        if Desktop.isMac { buttonStyle(.borderless) } else { self }
    }

    @ViewBuilder func roomySheetOnMac() -> some View {
        if Desktop.isMac, #available(iOS 18, *) {
            frame(minWidth: 560, minHeight: 640).presentationSizing(.fitted)
        } else {
            self
        }
    }

    @ViewBuilder func pageColumn(_ maxWidth: CGFloat) -> some View {
        if Desktop.isMac { modifier(PageColumn(maxWidth: maxWidth)) } else { self }
    }

    @ViewBuilder func keptWhole(_ edge: HorizontalEdge) -> some View {
        if Desktop.isMac, edge == .trailing { KeptWhole(content: self).fixedSize() } else { self }
    }

    @ViewBuilder func barInWindow() -> some View {
        if Desktop.isMac { background(BarInWindow().frame(width: 0, height: 0)) } else { self }
    }

    func keyCommand(_ key: KeyEquivalent, _ modifiers: EventModifiers = [], isEnabled: Bool = true,
                    action: @escaping () -> Void) -> some View {
        background {
            Button("", action: action)
                .keyboardShortcut(key, modifiers: modifiers)
                .disabled(!isEnabled)
                .buttonStyle(.plain)
                .opacity(0)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
    }
}

private struct PageColumn: ViewModifier {
    let maxWidth: CGFloat
    @State private var windowWidth: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .environment(\.pageGutter, max(AppLayout.macWindowMargin - AppLayout.screenMargin, (windowWidth - maxWidth) / 2))
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { windowWidth = $0 }
    }
}

private struct PageGutterKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

private extension EnvironmentValues {
    var pageGutter: CGFloat {
        get { self[PageGutterKey.self] }
        set { self[PageGutterKey.self] = newValue }
    }
}

private struct BarInWindow: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.gutter = context.environment.pageGutter
    }

    final class Controller: UIViewController {
        var gutter: CGFloat = 0 {
            didSet { if gutter != oldValue { apply() } }
        }

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            apply()
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            apply()
        }

        private func apply() {
            guard let navigation = navigationController else { return }
            navigation.navigationBar.preferredBehavioralStyle = .pad
            guard navigation.tabBarController != nil else { return }
            let insets = UIEdgeInsets(top: 0, left: gutter, bottom: 0, right: gutter)
            if navigation.additionalSafeAreaInsets != insets { navigation.additionalSafeAreaInsets = insets }
        }
    }
}

private struct KeptWhole<Content: View>: UIViewRepresentable {
    let content: Content

    func makeUIView(context: Context) -> Host { Host(configuration) }
    func updateUIView(_ host: Host, context: Context) { host.inner.configuration = configuration }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Host, context: Context) -> CGSize? {
        uiView.inner.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
    }

    private var configuration: UIContentConfiguration {
        UIHostingConfiguration { content }.margins(.all, 0)
    }

    final class Host: UIView {
        let inner: UIView & UIContentView

        init(_ configuration: UIContentConfiguration) {
            inner = configuration.makeContentView()
            super.init(frame: .zero)
            addSubview(inner)
        }

        required init?(coder: NSCoder) { nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            inner.frame = bounds
        }
    }
}
