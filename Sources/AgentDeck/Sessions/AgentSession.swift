import Foundation

/// Everything the deck knows about one Claude Code session.
struct AgentSession: Identifiable, Sendable {
    let id: String
    var cwd: String
    var name: String?
    var status: SessionStatus = .idle
    var tool: String?
    /// Recent prompts, replies and tool calls, newest first.
    var timeline: [TimelineItem] = []
    /// Why the session needs you, such as a permission request.
    var attention: String?
    var lastUpdate: Date
    /// When the session started; fixes its column position on the deck.
    var startedAt: Date
    var lastHookAt: Date?
    var transcriptPath: String?
    var bridgeSessionID: String?
    var pid: Int32?
    var isStale = false

    /// The repository name, ignoring Claude worktree folders.
    var projectName: String {
        let parts = cwd.split(separator: "/")
        if let worktrees = parts.firstIndex(of: ".claude"), worktrees > 0 {
            return String(parts[worktrees - 1])
        }
        return parts.last.map(String.init) ?? "unknown"
    }

    /// The session title if it has one, otherwise the project name.
    var title: String { name?.isEmpty == false ? name! : projectName }

    /// The link that opens this session on a phone.
    var handoffURL: URL { HandoffLink.url(bridgeSessionID: bridgeSessionID) }
}
