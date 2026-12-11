import SwiftUI

/// The menu bar icon, with a count of sessions that need you.
struct MenuBarLabel: View {
    let needsYouCount: Int

    var body: some View {
        if needsYouCount > 0 {
            Label("\(needsYouCount)", systemImage: "rectangle.split.3x1.fill")
                .labelStyle(.titleAndIcon)
                .accessibilityLabel("Agent Deck, \(needsYouCount) need you")
        } else {
            Image(systemName: "rectangle.split.3x1")
                .accessibilityLabel("Agent Deck")
        }
    }
}
