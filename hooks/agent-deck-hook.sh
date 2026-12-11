#!/bin/sh
# Agent Deck hook: append the hook payload to ~/.agentdeck/events.jsonl with a receive timestamp.
# Never blocks Claude Code: always exits 0 and prints nothing.
umask 077
dir="${AGENTDECK_DIR:-$HOME/.agentdeck}"
log="$dir/events.jsonl"
mkdir -p "$dir" 2>/dev/null
payload=$(tr -d '\n\r')
[ -z "$payload" ] && exit 0
# Rotate at 50 MB; the app re-reads from the start of a shorter file.
if [ -f "$log" ] && [ "$(stat -f %z "$log" 2>/dev/null || echo 0)" -gt 52428800 ]; then
  mv -f "$log" "$log.1"
fi
ts=$(perl -MTime::HiRes=time -e 'printf("%d", time()*1000)' 2>/dev/null || echo "$(date +%s)000")
printf '{"ts":%s,"ppid":%s,"payload":%s}\n' "$ts" "$PPID" "$payload" >> "$log"
exit 0
