import Foundation

/// Reads a session's recent prompts, replies and tool calls from its transcript (`*.jsonl`).
enum TranscriptReader {
    private static let chunkBytes: UInt64 = 1_000_000
    private static let maxBytes: UInt64 = 8_000_000
    private static let timestampStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private static let toolResultMarker = Data(#""tool_use_id""#.utf8)

    /// The transcript path Claude Code uses for a session, if the file exists.
    static func defaultPath(cwd: String, sessionID: String) -> String? {
        let folder = String(cwd.map { $0.isLetter || $0.isNumber ? $0 : "-" })
        let url = URL.homeDirectory.appending(path: ".claude/projects/\(folder)/\(sessionID).jsonl")
        return FileManager.default.fileExists(atPath: url.path) ? url.path : nil
    }

    /// The most recent stream items, newest first. Reads backwards in chunks until it has enough.
    @concurrent
    static func recentTimeline(at path: String, limit: Int = 25) async -> [TimelineItem]? {
        guard let handle = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? handle.close() }
        guard let end = try? handle.seekToEnd() else { return nil }

        var items: [TimelineItem] = []
        var cursor = end
        var carry = Data()          // the partial first line of the previous chunk
        while cursor > 0, end - cursor < maxBytes, items.count < limit {
            let start = cursor > chunkBytes ? cursor - chunkBytes : 0
            try? handle.seek(toOffset: start)
            guard let chunk = try? handle.read(upToCount: Int(cursor - start)) else { break }
            cursor = start

            var lines = (chunk + carry).split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
            // Unless this chunk reaches the file start, its first line may be cut; finish it next time.
            carry = cursor > 0 ? Data(lines.removeFirst()) : Data()
            for line in lines.reversed() where !line.isEmpty {
                // Tool results are the bulk of a transcript and never shown; skip them without parsing.
                if line.range(of: toolResultMarker) != nil { continue }
                guard let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
                items.append(contentsOf: Self.items(in: object).reversed())
                if items.count >= limit { break }
            }
        }
        return Array(items.prefix(limit))
    }

    /// Tools that only manage the session itself (task lists, tool loading), never worth showing.
    static func isPlumbing(_ toolName: String) -> Bool {
        toolName == "ToolSearch" || toolName.hasPrefix("Task") || toolName == "TodoWrite"
            || toolName.hasPrefix("mcp__ccd_turn__")
    }

    /// Stream items in one transcript line, in reading order.
    static func items(in object: [String: Any]) -> [TimelineItem] {
        guard let type = object["type"] as? String, type == "user" || type == "assistant",
              object["isSidechain"] as? Bool != true, object["isMeta"] as? Bool != true,
              let uuid = object["uuid"] as? String,
              let message = object["message"] as? [String: Any] else { return [] }
        let time = (object["timestamp"] as? String)
            .flatMap { try? Date($0, strategy: timestampStyle) }
            .map { ($0.timeIntervalSince1970 * 1000).rounded() } ?? 0

        if type == "user" {
            // Typed prompts are plain strings; tool results and system wrappers are skipped.
            guard let prompt = message["content"] as? String, !prompt.hasPrefix("<") else { return [] }
            let text = SnippetText.clean(prompt, maxLength: 300)
            return text.isEmpty ? [] : [TimelineItem(id: uuid, kind: .prompt, text: text, time: time)]
        }

        let blocks = message["content"] as? [[String: Any]] ?? []
        return blocks.enumerated().compactMap { index, block in
            let id = "\(uuid)-\(index)"
            switch block["type"] as? String {
            case "text":
                let text = SnippetText.clean(block["text"] as? String ?? "")
                return text.isEmpty ? nil : TimelineItem(id: id, kind: .reply, text: text, time: time)
            case "tool_use":
                guard let name = block["name"] as? String, !isPlumbing(name) else { return nil }
                let line = ToolSummary.line(name: name, input: block["input"] as? [String: Any] ?? [:])
                return TimelineItem(id: id, kind: .tool, text: line, time: time)
            default:
                return nil
            }
        }
    }
}
