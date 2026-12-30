import SwiftUI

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
