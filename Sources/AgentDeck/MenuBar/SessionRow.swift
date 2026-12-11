import SwiftUI

/// One session in the menu: status, title, and what it is doing.
struct SessionRow: View {
    let session: AgentSession

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            StatusDot(status: session.status)
            VStack(alignment: .leading, spacing: 2) {
                Text(session.title)
                    .lineLimit(1)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(session.status == .needsYou ? .red : .secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
        }
        .opacity(session.isStale ? 0.5 : 1)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        var parts = [session.status.label]
        if let attention = session.attention, session.status == .needsYou {
            parts.append(attention)
        } else if let tool = session.tool, session.status == .working {
            parts.append(tool)
        }
        if session.title != session.projectName { parts.append(session.projectName) }
        if session.isStale { parts.append("stale") }
        return parts.joined(separator: " · ")
    }
}
