import Testing
@testable import AgentDeck

struct ToolNameTests {
    @Test(arguments: [
        ("Bash", "Bash"),
        ("mcp__claude-in-chrome__computer", "claude-in-chrome · computer"),
        ("mcp__f42e8daf-e07d-4f10-a071-6d2bb55cd8ba__get_screenshot", "get_screenshot"),
    ])
    func displayNames(raw: String, expected: String) {
        #expect(ToolName.display(raw) == expected)
    }
}
