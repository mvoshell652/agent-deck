import Foundation

/// One line of `~/.agentdeck/events.jsonl`: a Claude Code hook payload plus the time the hook received it.
struct HookEvent: Decodable, Sendable {
    let receivedAt: Date
    let name: String
    let sessionID: String
    let cwd: String
    let transcriptPath: String?
    let toolName: String?
    let message: String?
    let notificationType: String?
    let lastAssistantMessage: String?

    private enum EnvelopeKeys: String, CodingKey {
        case receivedAt = "ts"
        case payload
    }

    private enum PayloadKeys: String, CodingKey {
        case name = "hook_event_name"
        case sessionID = "session_id"
        case cwd
        case transcriptPath = "transcript_path"
        case toolName = "tool_name"
        case message
        case notificationType = "notification_type"
        case lastAssistantMessage = "last_assistant_message"
    }

    init(from decoder: any Decoder) throws {
        let envelope = try decoder.container(keyedBy: EnvelopeKeys.self)
        let milliseconds = try envelope.decode(Double.self, forKey: .receivedAt)
        receivedAt = Date(timeIntervalSince1970: milliseconds / 1000)
        let payload = try envelope.nestedContainer(keyedBy: PayloadKeys.self, forKey: .payload)
        name = try payload.decode(String.self, forKey: .name)
        sessionID = try payload.decode(String.self, forKey: .sessionID)
        cwd = try payload.decodeIfPresent(String.self, forKey: .cwd) ?? ""
        transcriptPath = try payload.decodeIfPresent(String.self, forKey: .transcriptPath)
        toolName = try payload.decodeIfPresent(String.self, forKey: .toolName)
        message = try payload.decodeIfPresent(String.self, forKey: .message)
        notificationType = try payload.decodeIfPresent(String.self, forKey: .notificationType)
        lastAssistantMessage = try payload.decodeIfPresent(String.self, forKey: .lastAssistantMessage)
    }
}
