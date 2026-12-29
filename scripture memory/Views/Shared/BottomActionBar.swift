import SwiftUI

/// The pinned bar a setup screen ends with — Confirm, Start, Continue.
///
/// The page colour with a soft shadow above it, one padding. Attach
/// with `.safeAreaInset(edge: .bottom, spacing: 0)` so list rows scroll under
/// it rather than behind a floating button. The quiz picker, the starting-
/// point picker and onboarding each drew their own version of this with
/// different materials and paddings; this is the one they share.
struct BottomActionBar<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
                .padding(.horizontal, AppLayout.screenMargin)
                .padding(.top, 12)
                .padding(.bottom, 8)
        }
        .background {
            AppColour.page
                .shadow(color: .black.opacity(0.08), radius: 8, y: -2)
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

/// The full-width primary action used inside a `BottomActionBar`.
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

struct CountActionBar: View {
    @Binding var count: Int
    let maximum: Int
    let title: String
    var isEnabled = true
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        BottomActionBar {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 16))
            layout {
                if maximum > 1 { QuizCountPicker(count: $count, maximum: maximum) }
                PrimaryActionButton(title: title, isEnabled: isEnabled, action: action)
            }
        }
    }
}
