import SwiftUI

/// A colored dot for a session status. The status name is always shown next to it, so color is never the only cue.
struct StatusDot: View {
    let status: SessionStatus

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .accessibilityHidden(true)
    }

    private var color: Color {
        switch status {
        case .needsYou: .red
        case .error: .orange
        case .working: .green
        case .idle: .secondary
        case .done: .gray.opacity(0.5)
        }
    }
}
