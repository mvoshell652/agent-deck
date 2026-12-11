import Foundation
import Observation

/// Builds live session state from hook events and Claude Code's session files.
@MainActor
@Observable
final class SessionStore {
    private(set) var sessions: [String: AgentSession] = [:]

    /// Sessions with no events for this long are marked stale.
    @ObservationIgnored let staleAfter: Duration = .seconds(10 * 60)
    /// Finished sessions stay on the deck this long.
    @ObservationIgnored let keepDoneFor: Duration = .seconds(10 * 60)
    /// Tools that block on the person at the keyboard.
    @ObservationIgnored private let blockingTools: [String: String] = [
        "AskUserQuestion": "Waiting for your answer",
        "ExitPlanMode": "Waiting for plan approval",
    ]
    /// Sessions whose stream should be re-read from the transcript.
    @ObservationIgnored private(set) var timelinesToRefresh: Set<String> = []

    /// Deck columns: sessions that need you or are active, in a fixed order by session start so columns never jump.
    /// An idle session stays until it goes stale, so a just-finished reply can still be read.
    var deckSessions: [AgentSession] {
        sessions.values
            .filter { !($0.status == .idle && $0.isStale) }
            .sorted { ($0.startedAt, $0.id) < ($1.startedAt, $1.id) }
    }

    /// Menu order: needs-you first, then most recently active.
    var orderedSessions: [AgentSession] {
        sessions.values.sorted {
            if $0.status.rank != $1.status.rank { return $0.status.rank < $1.status.rank }
            if $0.isStale != $1.isStale { return !$0.isStale }
            return $0.lastUpdate > $1.lastUpdate
        }
    }

    var needsYouCount: Int {
        sessions.values.count { $0.status == .needsYou }
    }

    // MARK: - Hook events

    func apply(_ events: [HookEvent]) {
        for event in events { apply(event) }
    }

    private func apply(_ event: HookEvent) {
        var session = sessions[event.sessionID]
            ?? AgentSession(id: event.sessionID, cwd: event.cwd, lastUpdate: event.receivedAt, startedAt: event.receivedAt)
        if !event.cwd.isEmpty { session.cwd = event.cwd }
        if let path = event.transcriptPath { session.transcriptPath = path }
        session.lastUpdate = max(session.lastUpdate, event.receivedAt)
        session.lastHookAt = event.receivedAt
        timelinesToRefresh.insert(session.id)

        switch event.name {
        case "SessionStart":
            session.status = .idle
            session.attention = nil
            timelinesToRefresh.insert(session.id)
        case "UserPromptSubmit":
            session.status = .working
            session.attention = nil
        case "PreToolUse":
            session.tool = event.toolName.map(ToolName.display)
            if let tool = event.toolName, let reason = blockingTools[tool] {
                session.status = .needsYou
                session.attention = reason
            } else if session.status != .needsYou {
                session.status = .working
            }
        case "PostToolUse":
            session.status = .working
            session.attention = nil
            timelinesToRefresh.insert(session.id)
        case "Notification":
            // idle_prompt fires 60 s after every reply; treating it as needs-you would turn every idle card red.
            if event.notificationType != "idle_prompt" {
                session.status = .needsYou
                session.attention = event.message ?? "Needs your attention"
            }
        case "Stop":
            session.status = .idle
            session.attention = nil
        case "SessionEnd":
            session.status = .done
            session.attention = nil
        default:
            break
        }
        sessions[session.id] = session
    }

    // MARK: - Session files

    /// Merges `~/.claude/sessions/*.json`: names, Remote Control ids, and running state.
    func merge(_ infos: [SessionFileInfo], now: Date) {
        let alive = infos.filter(\.isAlive)
        let aliveIDs = Set(alive.map(\.sessionID))

        for info in alive {
            var session = sessions[info.sessionID]
                ?? AgentSession(id: info.sessionID, cwd: info.cwd, lastUpdate: info.statusUpdatedAt, startedAt: info.startedAt ?? info.statusUpdatedAt)
            session.name = info.name
            session.bridgeSessionID = info.bridgeSessionID
            if let started = info.startedAt { session.startedAt = started }
            session.pid = info.pid
            if session.cwd.isEmpty { session.cwd = info.cwd }
            if session.transcriptPath == nil,
               let path = TranscriptReader.defaultPath(cwd: info.cwd, sessionID: info.sessionID) {
                session.transcriptPath = path
                timelinesToRefresh.insert(session.id)
            }
            // The file wins only when it is newer than the last hook event.
            if session.lastHookAt.map({ info.statusUpdatedAt > $0 }) ?? true {
                switch info.status {
                case "busy" where session.status != .needsYou:
                    session.status = .working
                case "idle" where session.status == .working || session.status == .done:
                    session.status = .idle
                default:
                    break
                }
                session.lastUpdate = max(session.lastUpdate, info.statusUpdatedAt)
            }
            sessions[session.id] = session
        }

        // A session whose process has exited is done.
        for (id, session) in sessions where session.pid != nil && !aliveIDs.contains(id) && session.status != .done {
            sessions[id]?.status = .done
            sessions[id]?.attention = nil
            sessions[id]?.lastUpdate = now
        }
    }

    // MARK: - Streams and timers

    func takeTimelineRequests() -> [(id: String, path: String)] {
        let requests = timelinesToRefresh.compactMap { id in
            sessions[id]?.transcriptPath.map { (id: id, path: $0) }
        }
        timelinesToRefresh.removeAll()
        return requests
    }

    func setTimeline(_ items: [TimelineItem], for id: String) {
        guard sessions[id]?.timeline != items else { return }
        sessions[id]?.timeline = items
    }

    /// Marks stale sessions and drops finished or abandoned ones.
    func refreshTimers(now: Date) {
        for (id, session) in sessions {
            let quiet = Duration.seconds(now.timeIntervalSince(session.lastUpdate))
            if session.status == .done, quiet > keepDoneFor {
                sessions[id] = nil
                continue
            }
            // Hook-only sessions (no session file) vanish after an hour of silence.
            if session.pid == nil, quiet > .seconds(60 * 60) {
                sessions[id] = nil
                continue
            }
            let stale = quiet > staleAfter && session.status != .needsYou && session.status != .done
            if session.isStale != stale { sessions[id]?.isStale = stale }
        }
    }
}
