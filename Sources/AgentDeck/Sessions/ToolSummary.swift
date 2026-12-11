import Foundation

/// A one-line, readable description of a tool call for the stream.
enum ToolSummary {
    static func line(name: String, input: [String: Any]) -> String {
        let display = ToolName.display(name)
        guard let detail = detail(name: name, input: input), !detail.isEmpty else { return display }
        return "\(display) · \(SnippetText.clean(detail, maxLength: 90))"
    }

    private static func detail(name: String, input: [String: Any]) -> String? {
        func string(_ key: String) -> String? { input[key] as? String }
        func fileName(_ key: String) -> String? { string(key).map { URL(filePath: $0).lastPathComponent } }

        switch name {
        case "Bash": return string("description") ?? string("command")
        case "Read", "Write", "Edit", "MultiEdit", "NotebookEdit": return fileName("file_path") ?? fileName("notebook_path")
        case "Grep", "Glob": return string("pattern")
        case "WebFetch": return string("url")
        case "WebSearch": return string("query")
        case "Agent", "Task": return string("description")
        case "Skill": return string("skill")
        case "AskUserQuestion":
            return (input["questions"] as? [[String: Any]])?.first?["question"] as? String
        default: return string("description")
        }
    }
}
