import Foundation

/// Normalizes assistant and prompt text into plain, single-line text.
enum SnippetText {
    static func clean(_ text: String, maxLength: Int = 600) -> String {
        var plain = text
        // [label](target) → label
        plain = plain.replacing(/\[([^\]]+)\]\([^)]*\)/) { String($0.output.1) }
        // Emphasis, code and heading markers.
        plain = plain.replacing(/\*\*|__|`|^#+\s/.anchorsMatchLineEndings(), with: "")
        let collapsed = plain.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard collapsed.count > maxLength else { return collapsed }
        return String(collapsed.prefix(maxLength - 1)) + "…"
    }
}
