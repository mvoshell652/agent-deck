import Foundation

/// The metadata Claude Code keeps for each running session in `~/.claude/sessions/<pid>.json`.
struct SessionFileInfo: Decodable, Sendable {
    let pid: Int32
    let sessionID: String
    let cwd: String
    let name: String?
    let status: String?
    let statusUpdatedAt: Date
    let startedAt: Date?
    /// The Remote Control session id, such as `session_016Q…`.
    let bridgeSessionID: String?
    /// Whether the session's process is still running. Set by the scanner.
    var isAlive = false

    private enum CodingKeys: String, CodingKey {
        case pid
        case sessionID = "sessionId"
        case cwd
        case name
        case status
        case statusUpdatedAt
        case startedAt
        case updatedAt
        case bridgeSessionID = "bridgeSessionId"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pid = try container.decode(Int32.self, forKey: .pid)
        sessionID = try container.decode(String.self, forKey: .sessionID)
        cwd = try container.decodeIfPresent(String.self, forKey: .cwd) ?? ""
        name = try container.decodeIfPresent(String.self, forKey: .name)
        status = try container.decodeIfPresent(String.self, forKey: .status)
        let milliseconds = try container.decodeIfPresent(Double.self, forKey: .statusUpdatedAt)
            ?? container.decodeIfPresent(Double.self, forKey: .updatedAt)
            ?? 0
        statusUpdatedAt = Date(timeIntervalSince1970: milliseconds / 1000)
        startedAt = try container.decodeIfPresent(Double.self, forKey: .startedAt)
            .map { Date(timeIntervalSince1970: $0 / 1000) }
        bridgeSessionID = try container.decodeIfPresent(String.self, forKey: .bridgeSessionID)
    }
}
