/// The state of one Claude Code session as shown on the deck.
enum SessionStatus: String, Sendable, Codable, CaseIterable {
    case needsYou = "needs-you"
    case working
    case idle
    case error
    case done

    /// A short, human-readable name for the status.
    var label: String {
        switch self {
        case .needsYou: "Needs you"
        case .working: "Working"
        case .idle: "Idle"
        case .error: "Error"
        case .done: "Done"
        }
    }

    /// Sort order on the deck: sessions that need you come first.
    var rank: Int {
        switch self {
        case .needsYou: 0
        case .error: 1
        case .working: 2
        case .idle: 3
        case .done: 4
        }
    }
}
