# Agent Deck findings

Running log for the v0 prototype. Started 2026-12-10.

## How it works

1. `hooks/agent-deck-hook.sh` is registered in `~/.claude/settings.json` for SessionStart, UserPromptSubmit, PreToolUse, PostToolUse, Notification, Stop, SubagentStop and SessionEnd. It appends `{"ts":…,"ppid":…,"payload":<hook JSON>}` to `~/.agentdeck/events.jsonl` and always exits 0.
2. The menu bar app tails that log once a second. It also reads `~/.claude/sessions/<pid>.json`, the file Claude Code keeps for each running session.
3. It serves the deck on the LAN at `http://<mac-ip>:7878/`: the page at `/`, JSON at `/api/sessions`, Server-Sent Events at `/events`, and QR PNGs at `/qr/<session>.png`.

## What worked

- **Hook payloads (confirmed live, Claude Code 2.1.3xx).** Every event carries `session_id`, `transcript_path`, `cwd`, `hook_event_name`, `permission_mode` and `prompt_id`. PreToolUse and PostToolUse add `tool_name`, `tool_input` and `tool_use_id`, and PostToolUse adds `tool_response`. Stop and SubagentStop carry `last_assistant_message`, which makes the snippet free. SessionEnd has `reason`. Settings changes apply to sessions that are already running, with no restart.
- **Session files are a second, richer source.** `~/.claude/sessions/<pid>.json` holds `sessionId`, `cwd`, the session `name` (the title shown in the Claude app), a live `status` (`busy` or `idle`), `statusUpdatedAt`, and `bridgeSessionId`. Merging them shows every running session at launch, before any hook fires. A session whose process has exited is marked done.
- **Remote Control link (the open question): solved.** Every running session file has `bridgeSessionId: session_…`. The Claude Code CLI builds Remote Control links as `https://claude.ai/code/<id>`, converting a `cse_` prefix to `session_` (CLI 2.1.323, functions `nc()` and `$at()` in the binary). Each card's QR code points there. Sessions without a bridge id fall back to `https://claude.ai/code`, and the card says to find the session in Code.
- **Needs-you signals.** Desktop sessions send `Notification` with `notification_type: permission_prompt` ("Claude needs your permission to use AskUserQuestion") when they ask a question. `PreToolUse` for `AskUserQuestion` or `ExitPlanMode` is a second signal. Either turns the card red, and the next PostToolUse, prompt, Stop or SessionEnd clears it.
- **Status rules,** covered by Swift Testing in `Tests/`: tool use means working; a permission prompt means needs you until the tool runs, and a parallel subagent's tool call doesn't clear it; Stop means idle; SessionEnd or an exited process means done; no events for 10 minutes means stale, except when the session needs you.

- **Cast to TV (native, no Chrome tab): works.** Tested 2026-12-10 on a Google TV Streamer. The menu bar app finds receivers with Bonjour (`_googlecast._tcp`, name from the TXT record's `fn`). It opens TLS to port 8009 and speaks Cast v2 itself: hand-encoded `CastMessage` protobuf frames with no dependency, CONNECT, PING/PONG every 5 s, then LAUNCH of the community **DashCast** receiver (`84912283`). Once RECEIVER_STATUS reports its `transportId` and a namespace ending in `.dashcast`, it sends `{"url": <deck>, "force": true}` on that namespace. **2026-12-11 fix:** DashCast now registers `urn:x-cast:com.madmod.dashcast`. The hard-coded `es.offd.dashcast` left the TV on "waiting for address", so the client now uses whichever namespace the receiver reports (checked live on the Google TV Streamer); Matthew confirmed the deck on the TV from the menu's Cast to TV on 2026-12-11). `force` makes the TV navigate straight to the deck, which avoids the HTTPS receiver blocking a plain-HTTP iframe. The page keeps its own SSE connection to the Mac.

- **TweetDeck-style streams (2026-12-10, after Matthew's first look).** Each column is a stream of the session's last 25 items, newest at top: your prompts, Claude's replies, and one-line tool calls (`Bash · Build the package`). They come from the transcript, read backwards in 1 MB chunks up to 8 MB, skipping tool-result lines without parsing. Columns keep a **fixed order by session start**, so they never reshuffle. New items slide in. The deck **carousels** slowly (about 36 px/s) and loops seamlessly, pausing for 15 s when touched. With Reduce Motion, it steps one column every 8 s instead. Sessions that need you are listed by name in the header, because the fixed order means their column can be off-screen. The menu bar list still puts needs-you first. **Idle sessions leave the deck once they go stale** (10 quiet minutes), so the TV shows only sessions that need you or are working. A session that just finished stays long enough to read its last reply. The menu bar still lists every session.

- **The deck stays on the TV across app restarts (2026-12-11).** Two causes made Matthew recast after every rebuild. (1) Restarting the app dropped the Cast session; the app now remembers the TV and recasts within about 30 s. Before launching, it checks the TV: it reuses DashCast if it's running, launches it on the home screen, and backs off (and forgets the TV) if another app is in use. Stop clears it. (2) `bundle.sh` signed ad-hoc, so every build looked like a new app to the macOS firewall, which blocked the TV until someone approved it again. It now signs with the Apple Development identity when one exists. The page also reloads itself whenever its live connection comes back, so a new page version appears without recasting.

## Judgment calls

- `idle_prompt` notifications ("waiting for your input", sent about 60 s after every reply) do **not** count as needs-you, or every idle card would turn red.
- The `error` status exists, but no hook signals it yet.
- MCP tool names are shortened for the TV: `mcp__<server>__<tool>` becomes `server · tool`, and the server is dropped when it is a UUID.
- Worktree folders (`…/repo/.claude/worktrees/<name>`) show the repository name.

## Risks

- **No auth on the LAN server.** Anyone on the network can read session titles, your recent prompts, Claude's replies and tool-call summaries such as Bash command descriptions. The server binds only to the LAN address, and requests with an unexpected `Host` header get 403, which blocks DNS-rebinding pages. Don't run it on untrusted Wi-Fi.
- **The event log holds prompts and tool output.** The hook runs with `umask 077`, so `~/.agentdeck` is readable only by you. The log rotates at 50 MB to `events.jsonl.1`. That's about 1.5 MB per 10 minutes with around 15 busy sessions.
- **Undocumented sources.** The session files and the Remote Control URL format are internal to Claude Code and could change in any release.
- **Cast TLS accepts any certificate.** Chromecasts present self-signed certificates, so the client doesn't validate them. That's normal for Cast senders, but a spoofed device on the LAN could receive the deck URL.
- **DashCast is a community receiver,** not supported by Google, and could disappear. The fallback is a registered Custom Web Receiver ($5 developer account).
- **Unsigned app.** It's ad-hoc signed, so macOS asks once whether to accept incoming connections. That's expected: the TV and phone load the deck from the Mac.

## Definition of done (checked 2026-12-10)

| # | Criterion | Result |
|---|---|---|
| 1 | Two or more sessions in different repos show with correct live status | Pass. Live sessions across several repos, working, idle and done |
| 2 | Deck opens on another device and updates within about 2 s | Pass on iPhone/iPad over Wi-Fi |
| 3 | A permission prompt turns the card red and the badge counts it | Pass. An AskUserQuestion prompt turned the card red with a count in the menu bar |
| 4 | Scanning the QR code lands in the Claude app | Not tried yet. Whether `claude.ai/code/session_…` opens the app or Safari is still open |
| 5 | Chrome tab cast to a TV is readable from about 3 m | Pass, on a Google TV Streamer |

## Decisions

- 2026-12-10: separate product from Broom, named **Agent Deck**, with its own public repo.
- 2026-12-10: the deck is served from the Mac on the LAN (not localhost-only, not a cloud relay), so Chromecasts and phones can load it.
- 2026-12-10: native casting, built and working the same day. A "Cast to TV" menu item, using **our own small Cast v2 client** (mDNS `_googlecast._tcp`, TLS on 8009, heartbeat, receiver launch) with insidegui/ChromeCastCore as a reference. **Try the community DashCast URL receiver first**; if it fails, register a Custom Web Receiver. The Google Cast SDK is iOS-only, and OpenCastSwift and ChromeCastCore are 2019-era Carthage projects.

## Ideas for v1

- Send actions back from the deck, such as approving a prompt, through Remote Control.
- A tvOS app, or a Chromecast receiver page that holds its own SSE connection.
- Group a session's subagents under it instead of counting their tool calls as the parent's.
