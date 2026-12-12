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
# Sign with a stable identity when there is one. An ad-hoc signature changes on every build, so macOS
# treats each build as a new app and the firewall blocks the TV again until someone re-approves it.
identity=$(security find-identity -v -p codesigning | grep -m1 -o '"Apple Development: [^"]*"' | tr -d '"')
codesign --force --sign "${identity:--}" "$app"
echo "Built $(pwd)/$app"
