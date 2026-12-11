#if DEBUG
import Foundation

extension HookEvent {
    /// Builds an event the same way the app reads one: by decoding a hook log line.
    static func fixture(
        _ name: String,
        session: String = "s1",
        cwd: String = "/Users/me/code/app",
        at seconds: Double = 1_000,
        tool: String? = nil,
        message: String? = nil,
        notificationType: String? = nil,
        lastAssistantMessage: String? = nil
    ) -> HookEvent {
        var payload: [String: Any] = ["hook_event_name": name, "session_id": session, "cwd": cwd]
        payload["tool_name"] = tool
        payload["message"] = message
        payload["notification_type"] = notificationType
        payload["last_assistant_message"] = lastAssistantMessage
        let line: [String: Any] = ["ts": seconds * 1000, "ppid": 1, "payload": payload]
        let data = try! JSONSerialization.data(withJSONObject: line)
        return try! JSONDecoder().decode(HookEvent.self, from: data)
    }
}
#endif
