#!/bin/sh
# Builds AgentDeck.app (menu bar agent, no Dock icon) and ad-hoc signs it.
set -eu
cd "$(dirname "$0")/.."
swift build -c release
app="AgentDeck.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp .build/release/AgentDeck "$app/Contents/MacOS/AgentDeck"
cp scripts/Info.plist "$app/Contents/Info.plist"
cp Sources/AgentDeck/Web/deck.html "$app/Contents/Resources/deck.html"
codesign --force --sign - "$app"
echo "Built $(pwd)/$app"
