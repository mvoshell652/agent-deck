import Foundation

/// Reads the latest assistant text from a session transcript (`*.jsonl`).
enum TranscriptReader {
    private static let tailBytes: UInt64 = 256_000

    /// The transcript path Claude Code uses for a session, if the file exists.
    static func defaultPath(cwd: String, sessionID: String) -> String? {
        let folder = String(cwd.map { $0.isLetter || $0.isNumber ? $0 : "-" })
        let url = URL.homeDirectory.appending(path: ".claude/projects/\(folder)/\(sessionID).jsonl")
        return FileManager.default.fileExists(atPath: url.path) ? url.path : nil
    }

    /// Returns the last assistant text block in the transcript, collapsed to one line.
    @concurrent
    static func lastAssistantText(at path: String) async -> String? {
        guard let handle = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? handle.close() }
        guard let end = try? handle.seekToEnd() else { return nil }
        try? handle.seek(toOffset: end > tailBytes ? end - tailBytes : 0)
        guard let data = try? handle.readToEnd() else { return nil }

        for line in data.split(separator: UInt8(ascii: "\n")).reversed() {
            guard let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                  object["type"] as? String == "assistant",
                  let message = object["message"] as? [String: Any],
                  let content = message["content"] as? [[String: Any]] else { continue }
            let text = content
                .filter { $0["type"] as? String == "text" }
                .compactMap { $0["text"] as? String }
                .joined(separator: " ")
            let cleaned = SnippetText.clean(text)
            if !cleaned.isEmpty { return cleaned }
        }
        return nil
    }
}
