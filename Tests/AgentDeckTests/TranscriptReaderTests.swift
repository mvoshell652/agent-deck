import Foundation
import Testing
@testable import AgentDeck

struct TranscriptReaderTests {
    private func line(_ json: String) -> [String: Any] {
        try! JSONSerialization.jsonObject(with: Data(json.utf8)) as! [String: Any]
    }

    @Test func typedPromptsBecomePromptItems() {
        let items = TranscriptReader.items(in: line(#"""
        {"type":"user","uuid":"u1","timestamp":"2026-12-11T05:24:44.569Z","message":{"content":"Ship **it**"}}
        """#))
        #expect(items == [TimelineItem(id: "u1", kind: .prompt, text: "Ship it", time: 1_796_966_684_569)])
    }

    @Test func metaAndWrappedUserLinesAreSkipped() {
        #expect(TranscriptReader.items(in: line(#"{"type":"user","uuid":"u2","isMeta":true,"message":{"content":"skill text"}}"#)).isEmpty)
        #expect(TranscriptReader.items(in: line(#"{"type":"user","uuid":"u3","message":{"content":"<system-reminder>x</system-reminder>"}}"#)).isEmpty)
    }

    @Test func assistantTextAndToolCallsKeepTheirOrder() {
        let items = TranscriptReader.items(in: line(#"""
        {"type":"assistant","uuid":"a1","timestamp":"2026-12-11T05:24:44.569Z","message":{"content":[
          {"type":"thinking","thinking":"hmm"},
          {"type":"text","text":"Building now."},
          {"type":"tool_use","name":"Bash","input":{"command":"swift build","description":"Build the package"}}
        ]}}
        """#))
        #expect(items.map(\.kind) == [.reply, .tool])
        #expect(items.map(\.text) == ["Building now.", "Bash · Build the package"])
        #expect(items.map(\.id) == ["a1-1", "a1-2"])
    }

    @Test func subagentLinesAreSkipped() {
        #expect(TranscriptReader.items(in: line(#"{"type":"assistant","uuid":"a2","isSidechain":true,"message":{"content":[{"type":"text","text":"x"}]}}"#)).isEmpty)
    }

    @Test(arguments: ["ToolSearch", "TaskUpdate", "TodoWrite", "mcp__ccd_turn__wrap_up"])
    func sessionPlumbingToolsAreHidden(name: String) {
        let items = TranscriptReader.items(in: line(#"{"type":"assistant","uuid":"a3","message":{"content":[{"type":"tool_use","name":"\#(name)","input":{}}]}}"#))
        #expect(items.isEmpty)
    }
}
