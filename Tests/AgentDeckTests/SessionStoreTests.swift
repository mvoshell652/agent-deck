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

    @Test func stopMeansIdle() {
        store.apply([.fixture("UserPromptSubmit"), .fixture("Stop")])
        #expect(store.sessions["s1"]?.status == .idle)
    }

    @Test func staleIdleSessionsLeaveTheDeckButStayInTheMenu() {
        store.apply([
            .fixture("Stop", session: "parked", at: 1_000),
            .fixture("PreToolUse", session: "busy", at: 1_000, tool: "Bash"),
        ])
        store.refreshTimers(now: Date(timeIntervalSince1970: 1_000 + 11 * 60))
        #expect(store.deckSessions.map(\.id) == ["busy"])
        #expect(Set(store.orderedSessions.map(\.id)) == ["parked", "busy"])
    }

    @Test func deckColumnsKeepTheirOrderWhenStatusChanges() {
        store.apply([
            .fixture("SessionStart", session: "first", at: 1_000),
            .fixture("SessionStart", session: "second", at: 2_000),
            .fixture("Notification", session: "second", at: 3_000, notificationType: "permission_prompt"),
            .fixture("PreToolUse", session: "first", at: 4_000, tool: "Bash"),
        ])
        #expect(store.deckSessions.map(\.id) == ["first", "second"])
        #expect(store.orderedSessions.map(\.id) == ["second", "first"])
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
