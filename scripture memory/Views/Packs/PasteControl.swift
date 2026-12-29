import SwiftUI
import UniformTypeIdentifiers

struct PasteControl: UIViewRepresentable {
    let onPaste: ([NSItemProvider]) -> Void

    func makeUIView(context: Context) -> Host { Host() }

    func updateUIView(_ host: Host, context: Context) { host.onPaste = onPaste }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Host, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? uiView.control.intrinsicContentSize.width,
               height: max(44, uiView.control.intrinsicContentSize.height))
    }

    final class Host: UIView {
        var onPaste: ([NSItemProvider]) -> Void = { _ in }
        let control: UIPasteControl = {
            let configuration = UIPasteControl.Configuration()
            configuration.displayMode = .iconAndLabel
            configuration.cornerStyle = .fixed
            configuration.cornerRadius = AppLayout.boxRadius
            configuration.baseBackgroundColor = UIColor(AppColour.quiet)
            configuration.baseForegroundColor = UIColor(AppColour.ink)
            return UIPasteControl(configuration: configuration)
        }()

        init() {
            super.init(frame: .zero)
            pasteConfiguration = UIPasteConfiguration(acceptableTypeIdentifiers: [UTType.text, .rtf, .html].map(\.identifier))
            control.target = self
            control.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            addSubview(control)
        }

        required init?(coder: NSCoder) { nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            control.frame = bounds
        }

        override func paste(itemProviders: [NSItemProvider]) { onPaste(itemProviders) }
    }
}
