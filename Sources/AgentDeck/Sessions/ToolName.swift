/// Turns raw hook tool names into something readable on a TV.
enum ToolName {
    /// `mcp__claude-in-chrome__computer` → `claude-in-chrome · computer`; server names that are UUIDs are dropped.
    static func display(_ raw: String) -> String {
        guard raw.hasPrefix("mcp__") else { return raw }
        let parts = raw.dropFirst(5).components(separatedBy: "__")
        guard parts.count >= 2, let tool = parts.last else { return raw }
        let server = parts.dropLast().joined(separator: "__")
        let looksLikeID = server.count >= 32 && server.allSatisfy { $0.isHexDigit || $0 == "-" }
        return looksLikeID ? tool : "\(server) · \(tool)"
    }
}
