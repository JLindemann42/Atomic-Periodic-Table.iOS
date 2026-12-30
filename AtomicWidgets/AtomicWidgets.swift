import SwiftUI
import WidgetKit

/// Android's widgets, in its order.
@main
struct AtomicWidgetBundle: WidgetBundle {
    var body: some Widget {
        ElementWidget()
        FactWidget()
        LearnWidget()
        FlashcardWidget()
        AskWidget()
        ShortcutsWidget()
    }
}
