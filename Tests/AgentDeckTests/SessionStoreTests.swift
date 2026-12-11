import Foundation
import Testing
@testable import AgentDeck

@MainActor
struct SessionStoreTests {
    let store = SessionStore()

    @Test func toolUseMeansWorking() throws {
        store.apply([.fixture("UserPromptSubmit"), .fixture("PreToolUse", tool: "Bash")])
        let session = try #require(store.sessions["s1"])
        #expect(session.status == .working)
        #expect(session.tool == "Bash")
    }

    @Test func permissionPromptNeedsYouUntilTheToolRuns() throws {
        store.apply([
            .fixture("PreToolUse", tool: "Bash"),
            .fixture("Notification", message: "Claude needs your permission to use Bash", notificationType: "permission_prompt"),
        ])
        #expect(store.sessions["s1"]?.status == .needsYou)
        #expect(store.needsYouCount == 1)

        // A parallel subagent tool call must not clear the prompt.
        store.apply([.fixture("PreToolUse", tool: "Read")])
        #expect(store.sessions["s1"]?.status == .needsYou)

        store.apply([.fixture("PostToolUse", tool: "Bash")])
        #expect(store.sessions["s1"]?.status == .working)
        #expect(store.sessions["s1"]?.attention == nil)
    }

    @Test(arguments: ["AskUserQuestion", "ExitPlanMode"])
    func blockingToolsNeedYou(tool: String) {
        store.apply([.fixture("PreToolUse", tool: tool)])
        #expect(store.sessions["s1"]?.status == .needsYou)
    }

    @Test func idlePromptDoesNotTurnTheCardRed() {
        store.apply([.fixture("Stop"), .fixture("Notification", notificationType: "idle_prompt")])
        #expect(store.sessions["s1"]?.status == .idle)
    }

    @Test func stopKeepsTheLastReplyAsSnippet() {
        store.apply([.fixture("Stop", lastAssistantMessage: "Done.\n\nAll **tests** pass, see [PR](https://x)")])
        #expect(store.sessions["s1"]?.status == .idle)
        #expect(store.sessions["s1"]?.snippet == "Done. All tests pass, see PR")
    }

    @Test func staleAfterTenQuietMinutesButNeverWhenItNeedsYou() {
        store.apply([.fixture("Stop", session: "quiet", at: 0), .fixture("PreToolUse", session: "asking", at: 0, tool: "AskUserQuestion")])
        store.refreshTimers(now: Date(timeIntervalSince1970: 11 * 60))
        #expect(store.sessions["quiet"]?.isStale == true)
        #expect(store.sessions["asking"]?.isStale == false)
    }

    @Test func needsYouSortsFirst() {
        store.apply([
            .fixture("PreToolUse", session: "busy", at: 2_000, tool: "Bash"),
            .fixture("Notification", session: "blocked", at: 1_000, notificationType: "permission_prompt"),
        ])
        #expect(store.orderedSessions.map(\.id) == ["blocked", "busy"])
    }

    @Test func worktreeFoldersShowTheRepositoryName() {
        store.apply([.fixture("SessionStart", cwd: "/Users/me/code/mobile/.claude/worktrees/dreamy-4d93")])
        #expect(store.sessions["s1"]?.projectName == "mobile")
    }
}
