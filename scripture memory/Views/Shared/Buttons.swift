import SwiftUI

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
    var fills = true
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(fills ? .headline : .subheadline.weight(.semibold))
            .foregroundStyle(AppColour.ink)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: fills ? 52 : 44)
            .background(AppColour.quiet, in: .rect(cornerRadius: 12, style: .continuous))
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(AppMotion.repeated, value: configuration.isPressed)
    }
}

struct RoundButtonStyle: ButtonStyle {
    var size: CGFloat = 44
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(AppColour.ink)
            .frame(width: size, height: size)
            .background(AppColour.quiet, in: Circle())
            .contentShape(Circle().inset(by: (size - 44) / 2))
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(AppMotion.repeated, value: configuration.isPressed)
    }
}

struct PillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .pillLook()
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(AppMotion.repeated, value: configuration.isPressed)
    }
}

struct BarPill<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        if Desktop.isMac {
            label.pillLook().onTapGesture(perform: action).accessibilityAddTraits(.isButton)
        } else {
            Button(action: action) { label }.buttonStyle(PillButtonStyle())
        }
    }
}

extension View {
    func pillLook() -> some View {
        font(.subheadline.weight(.semibold))
            .foregroundStyle(AppColour.ink)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 16)
            .frame(minHeight: AppLayout.barButtonSize)
            .background(AppColour.quiet, in: Capsule())
            .contentShape(Capsule().inset(by: -4))
    }
}

struct ChoicePill: View {
    let title: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isOn ? AppColour.page : AppColour.ink)
                .lineLimit(1)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(isOn ? AppColour.ink : AppColour.quiet, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(BareButtonStyle())
        .animation(AppMotion.repeated, value: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct BareButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .opacity(!isEnabled ? 0.3 : configuration.isPressed ? 0.4 : 1)
            .animation(AppMotion.repeated, value: configuration.isPressed)
    }
}

struct BarIconButton: View {
    let title: String
    let symbol: String
    let action: () -> Void

    init(_ title: String, _ symbol: String, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(AppColour.ink)
                .frame(width: 44, height: 44, alignment: .leading)
        }
        .buttonStyle(BareButtonStyle())
        .accessibilityLabel(title)
    }
}

struct BarTextButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .textAction(.callout)
                .lineLimit(1)
                .fixedSize()
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(BareButtonStyle())
    }
}

struct BarItem<Content: View>: ToolbarContent {
    let edge: HorizontalEdge
    @ViewBuilder let content: Content

    init(_ edge: HorizontalEdge, @ViewBuilder content: () -> Content) {
        self.edge = edge
        self.content = content()
    }

    private var placement: ToolbarItemPlacement { edge == .leading ? .topBarLeading : .topBarTrailing }

    var body: some ToolbarContent {
        if #available(iOS 26, *) {
            ToolbarItem(placement: placement) { content.keptWhole(edge).modifier(PageMarginAligned(edge: edge)) }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: placement) { content.keptWhole(edge) }
        }
    }
}

private struct PageMarginAligned: ViewModifier {
    let edge: HorizontalEdge
    @State private var nudge: CGFloat

    init(edge: HorizontalEdge) {
        self.edge = edge
        _nudge = State(initialValue: BarMarginProbe.latest[edge] ?? 0)
    }

    func body(content: Content) -> some View {
        content
            .offset(x: nudge)
            .background { BarMarginProbe(edge: edge, nudge: $nudge) }
    }
}

private struct BarMarginProbe: UIViewRepresentable {
    static var latest: [HorizontalEdge: CGFloat] = [:]
    let edge: HorizontalEdge
    @Binding var nudge: CGFloat

    func makeUIView(context: Context) -> Probe {
        let view = Probe()
        view.isUserInteractionEnabled = false
        view.edge = edge
        view.applied = nudge
        view.onChange = { nudge = $0 }
        return view
    }

    func updateUIView(_ view: Probe, context: Context) {
        view.applied = nudge
        view.setNeedsLayout()
    }

    final class Probe: UIView {
        var edge = HorizontalEdge.leading
        var onChange: (CGFloat) -> Void = { _ in }
        var applied: CGFloat = 0

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { setNeedsLayout() }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            if BarMarginProbe.latest[edge] == nil { measure() }
            NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(measure), object: nil)
            perform(#selector(measure), with: nil, afterDelay: 0.5)
        }

        @objc private func measure() {
            var bar: UIView? = self
            while let view = bar, !(view is UINavigationBar) { bar = view.superview }
            guard let bar, bounds.width > 0 else { return }
            let frame = convert(bounds, to: bar)
            let nudge = edge == .leading
                ? bar.safeAreaInsets.left + AppLayout.screenMargin - frame.minX
                : bar.bounds.width - bar.safeAreaInsets.right - AppLayout.screenMargin - frame.maxX
            guard abs(nudge) < 24 else { return }
            BarMarginProbe.latest[edge] = nudge
            guard abs(nudge - applied) > 0.25 else { return }
            DispatchQueue.main.async { self.onChange(nudge) }
        }
    }
}

struct CloseBarItem: ToolbarContent {
    let action: () -> Void

    var body: some ToolbarContent {
        BarItem(.leading) {
            BarIconButton("Close", "xmark", action: action)
                .keyboardShortcut(.cancelAction)
        }
    }
}

struct BottomActionBar<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
                .readableColumn()
                .padding(.horizontal, AppLayout.screenMargin)
                .padding(.top, 12)
                .padding(.bottom, 8)
        }
        .background {
            AppColour.page
                .shadow(color: .black.opacity(0.08), radius: 8, y: -2)
                .ignoresSafeArea(edges: [.bottom, .horizontal])
        }
    }
}

struct EqualButtons: Layout {
    var spacing: CGFloat = 8

    private func arrange(_ width: CGFloat?, _ subviews: Subviews) -> (size: CGSize, frames: [CGRect]) {
        guard !subviews.isEmpty else { return (.zero, []) }
        let ideal = subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let gaps = spacing * CGFloat(subviews.count - 1)
        let total = width ?? ideal * CGFloat(subviews.count) + gaps
        let share = (total - gaps) / CGFloat(subviews.count)
        let isRow = ideal <= share
        let each = isRow ? share : total
        let heights = subviews.map { $0.sizeThatFits(ProposedViewSize(width: each, height: nil)).height }
        let rowHeight = heights.max() ?? 0
        var y: CGFloat = 0
        let frames = heights.enumerated().map { i, height -> CGRect in
            if isRow { return CGRect(x: CGFloat(i) * (each + spacing), y: 0, width: each, height: rowHeight) }
            defer { y += height + spacing }
            return CGRect(x: 0, y: y, width: each, height: height)
        }
        return (CGSize(width: total, height: frames.last?.maxY ?? 0), frames)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal.width, subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, arrange(bounds.width, subviews).frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                          proposal: ProposedViewSize(frame.size))
        }
    }
}

struct PrimaryActionButton: View {
    let title: String
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
        }
        .buttonStyle(InkButtonStyle())
        .disabled(!isEnabled)
    }
}

extension View {
    func bottomAction(_ title: String, isEnabled: Bool = true, action: @escaping () -> Void) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            BottomActionBar { PrimaryActionButton(title: title, isEnabled: isEnabled, action: action) }
        }
    }

    @ViewBuilder func onScrolled(_ action: @escaping (Bool) -> Void) -> some View {
        if #available(iOS 18, *) {
            onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 1 } action: { action($1) }
        } else {
            self
        }
    }

    @ViewBuilder func solidTopEdge() -> some View {
        if #available(iOS 26, *) { modifier(SolidTopEdge()) } else { self }
    }

    func pageBar() -> some View { solidTopEdge().inlineBar().barInWindow() }

    @ViewBuilder private func inlineBar() -> some View {
        #if compiler(>=6.4)
        if #available(iOS 27, *) {
            toolbarTitleDisplayMode(.inline).toolbarMinimizationBehavior(.never, for: .navigationBar)
        } else {
            toolbarTitleDisplayMode(.inline)
        }
        #else
        toolbarTitleDisplayMode(.inline)
        #endif
    }

    func tabTitle(_ title: String) -> some View {
        navigationTitle(title)
            .pageBar()
            .toolbar {
                ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
                BarItem(.leading) {
                    Text(title)
                        .font(.title.weight(.bold))
                        .foregroundStyle(AppColour.ink)
                        .lineLimit(1)
                        .fixedSize()
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                        .accessibilityAddTraits(.isHeader)
                }
            }
    }

    func bareBackButton() -> some View { modifier(BareBackButton()) }
}

private struct BareBackButton: ViewModifier {
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden()
            .toolbar {
                BarItem(.leading) { BarIconButton("Back", "arrow.left") { dismiss() } }
            }
            .background(SwipeBack().frame(width: 0, height: 0))
    }
}

private struct SwipeBack: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        private var saved: [(gesture: UIGestureRecognizer, delegate: UIGestureRecognizerDelegate?, isEnabled: Bool)] = []

        private var gestures: [UIGestureRecognizer] {
            guard let navigation = navigationController else { return [] }
            var found = [navigation.interactivePopGestureRecognizer].compactMap { $0 }
            if #available(iOS 26, *), let content = navigation.interactiveContentPopGestureRecognizer { found.append(content) }
            return found
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard saved.isEmpty else { return }
            saved = gestures.map { ($0, $0.delegate, $0.isEnabled) }
            for gesture in gestures {
                gesture.delegate = self
                gesture.isEnabled = true
            }
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            for (gesture, delegate, isEnabled) in saved {
                gesture.delegate = delegate
                gesture.isEnabled = isEnabled || gesture.state != .possible
            }
            saved = []
        }

        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let navigation = navigationController else { return false }
            return navigation.viewControllers.count > 1 && navigation.transitionCoordinator == nil
        }
    }
}

@available(iOS 26, *)
private struct SolidTopEdge: ViewModifier {
    @State private var isScrolled = false

    func body(content: Content) -> some View {
        content
            .scrollEdgeEffectStyle(isScrolled ? .hard : .soft, for: .top)
            .onScrolled { isScrolled = $0 }
    }
}
