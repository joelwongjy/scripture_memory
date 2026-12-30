import SwiftUI

extension View {
    func closeHaptic() -> some View {
        background(CloseHaptic().frame(width: 0, height: 0).accessibilityHidden(true))
    }
}

private struct CloseHaptic: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        private var isClosing: Bool {
            sequence(first: self as UIViewController, next: \.parent).contains(where: \.isBeingDismissed)
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            guard animated, isClosing else { return }
            guard let transition = transitionCoordinator, transition.isInteractive else { return HapticEngine.closed() }
            transition.notifyWhenInteractionChanges { context in
                if !context.isCancelled { HapticEngine.closed() }
            }
        }
    }
}
