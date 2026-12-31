import SwiftUI

enum Desktop {
    #if targetEnvironment(macCatalyst)
    static let isMac = true
    #else
    static let isMac = false
    #endif
}

extension View {
    @ViewBuilder func borderlessOnMac() -> some View {
        if Desktop.isMac { buttonStyle(.borderless) } else { self }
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

private struct BarInWindow: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            apply()
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            apply()
        }

        private func apply() {
            navigationController?.navigationBar.preferredBehavioralStyle = .pad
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
