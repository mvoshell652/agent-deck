import Foundation

/// Normalizes assistant text into a short, plain, single-line snippet.
enum SnippetText {
    static let maxLength = 280

    static func clean(_ text: String) -> String {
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
