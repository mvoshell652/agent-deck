import Foundation

/// Builds the link that opens a session in the Claude app.
enum HandoffLink {
    /// Where sessions open when no Remote Control id is known.
    static let codeTab = URL(string: "https://claude.ai/code")!

    /// Claude Code builds Remote Control links as `https://claude.ai/code/<id>`, converting a `cse_` prefix to `session_`.
    static func url(bridgeSessionID: String?) -> URL {
        guard var id = bridgeSessionID, !id.isEmpty else { return codeTab }
        if id.hasPrefix("cse_") { id = "session_" + id.dropFirst(4) }
        return codeTab.appending(path: id)
    }
}
