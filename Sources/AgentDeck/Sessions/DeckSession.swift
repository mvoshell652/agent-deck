import Foundation

/// The JSON shape `GET /api/sessions` sends to the deck page.
struct DeckSession: Encodable, Sendable {
    let id: String
    let title: String
    /// The project name, or nil when it would repeat the title.
    let project: String?
    let status: String
    let statusLabel: String
    let tool: String?
    let snippet: String?
    let attention: String?
    let updatedAt: Double
    let stale: Bool
    let handoffURL: String
    let directLink: Bool

    init(_ session: AgentSession) {
        id = session.id
        title = session.title
        project = session.title == session.projectName ? nil : session.projectName
        status = session.status.rawValue
        statusLabel = session.status.label
        tool = session.tool
        snippet = session.snippet
        attention = session.attention
        updatedAt = (session.lastUpdate.timeIntervalSince1970 * 1000).rounded()
        stale = session.isStale
        handoffURL = session.handoffURL.absoluteString
        directLink = session.bridgeSessionID != nil
    }
}
