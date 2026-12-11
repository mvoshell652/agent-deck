import Foundation

/// One entry in a session's stream: your prompt, Claude's reply, or a tool call.
struct TimelineItem: Sendable, Encodable, Equatable, Identifiable {
    enum Kind: String, Sendable, Encodable {
        case prompt
        case reply
        case tool
    }

    /// Stable across reads (transcript line uuid plus block index), so the deck can animate only new items.
    let id: String
    let kind: Kind
    let text: String
    /// Milliseconds since 1970.
    let time: Double
}
