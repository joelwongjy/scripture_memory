import WidgetKit
import SwiftUI

@main
struct ScriptureWidgetBundle: WidgetBundle {
    init() { AppFont.register() }

    var body: some Widget {
        ScriptureVerseWidget()
        ScriptureProgressWidget()
    }
}
