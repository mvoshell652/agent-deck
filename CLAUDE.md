# Agent Deck — macOS menu bar prototype

## What we're testing
A TweetDeck-style "mission control" for Claude Code agents:
- A **macOS menu bar app** watches every local Claude Code session.
- It serves a **multi-column web page on the LAN**, with one column per agent. The page can be cast to a TV (Chrome tab cast to Chromecast, or AirPlay mirroring to an Apple TV).
- When an agent **needs attention**, its card shows a **QR code / link** that opens that session in the **Claude iOS app** (via Claude Code Remote Control), so action happens on the phone.

This is a throwaway prototype for testing the idea. Aim for something working in a day, not polish.

## Scope (v0)
1. **Event capture (hooks).** A small shell script, `hooks/agent-deck-hook.sh`, reads the hook JSON from stdin, adds a timestamp, and appends one line to `~/.agentdeck/events.jsonl`. Register it in `~/.claude/settings.json` for these events: SessionStart, UserPromptSubmit, PreToolUse, PostToolUse, Notification, Stop, SubagentStop, SessionEnd.
   - Check the current Claude Code hooks docs (code.claude.com/docs) for exact event names and payload fields before writing this: session_id, transcript_path, cwd, hook_event_name, tool_name, message.
   - **Don't overwrite existing settings.** Merge the new hooks into `~/.claude/settings.json` and show Matthew the diff before writing it.
2. **Session model.** The app tails `events.jsonl` and builds one `AgentSession` per session_id with these fields:
   - project name (from cwd)
   - status: working / needs-you / idle / done / error
   - current or last tool
   - last assistant text snippet (read from the tail of transcript_path)
   - last update time
   - Status rules: Notification or a permission prompt → **needs-you**. Stop → **idle/done**. PreToolUse → **working**. Mark a session stale after N minutes with no events.
3. **Menu bar UI (SwiftUI `MenuBarExtra`).**
   - The icon shows a count badge for sessions that need you.
   - The dropdown lists sessions with status dots.
   - Actions: "Open Deck in Browser", "Copy Deck URL", and Quit.
4. **Deck server.** A local HTTP server built on the **Network framework** (`NWListener`; no third-party packages). It serves:
   - `GET /`: a single self-contained HTML page. Dark theme, TV-legible from across a room: large type, horizontal columns, and "needs-you" cards that pulse or turn red.
   - `GET /api/sessions`: JSON for the page.
   - `GET /events`: Server-Sent Events for live updates. If SSE is a pain, polling every 2 seconds is fine.
   - Bind to the LAN IP and show the URL in the menu so a TV or another device can open it.
5. **Phone handoff.**
   - Each card shows a QR code generated with CoreImage `CIQRCodeGenerator`.
   - **Open question to investigate first:** can we get a session's Remote Control URL from code? Look in the transcript, hook payloads, and `~/.claude` session files. If we can, encode it. If not, encode `https://claude.ai/code` and display the session name large so Matthew can find it in the Code tab of the Claude app.
   - Write up what you find in `FINDINGS.md`.

## Out of scope for v0
- Regular claude.ai chats and cloud Code sessions. There's no public live-read API for these; local Claude Code only.
- A native Chromecast receiver or tvOS app. Tab casting and AirPlay mirroring are enough to test the idea.
- Auth on the LAN server. Note this as a risk in FINDINGS.md and bind to the LAN only.

## Tech constraints
- Swift 6.2+, strict concurrency, deployment target macOS 26.
- SwiftUI only (AppKit only where MenuBarExtra truly can't do something).
- No third-party dependencies without asking.
- Use `@Observable` for the session store.
- One type per file, with folders by feature: `App/`, `Sessions/`, `Server/`, `MenuBar/`, `Handoff/`, `Web/`.
- Build as an Xcode project (or an SPM executable plus an app bundle script, whichever is faster to get running), and set it as an agent app (LSUIElement) so there's no Dock icon.

## Definition of done
1. With 2 or more Claude Code sessions running in different repos, the menu bar shows them with correct live status.
2. The deck URL opens on another device on the network and updates within about 2 seconds.
3. Triggering a permission prompt in one session turns its card red/needs-you on the deck, and the menu bar badge increments.
4. Scanning the card's QR code with an iPhone lands in the Claude app, either on that session or on the Code tab.
5. Casting the Chrome tab to a TV is readable from about 3 m away.

## Working style
- Start by confirming the hooks payload format with a quick test session, then build.
- Keep a short running log in FINDINGS.md: what worked, what's blocked, and ideas for v1 (for example, a native tvOS app, a Chromecast receiver, or sending actions back from the deck).
