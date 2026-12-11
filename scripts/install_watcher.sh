#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="${1:-$ROOT_DIR/build/Spotify Menu By Chris.app}"
BUILT_WATCHER="$APP_BUNDLE/Contents/Helpers/SpotifyWatcher"
if [[ ! -x "$BUILT_WATCHER" ]]; then
    BUILT_WATCHER="$ROOT_DIR/build/SpotifyWatcher"
fi
SUPPORT_DIR="$HOME/Library/Application Support/SpotifyNowPlaying"
INSTALLED_WATCHER="$SUPPORT_DIR/SpotifyWatcher"
LABEL="com.chris.spotify-now-playing.watcher"
AGENTS_DIR="$HOME/Library/LaunchAgents"
PLIST_PATH="$AGENTS_DIR/$LABEL.plist"
UID_NUM="$(id -u)"

if [[ ! -x "$BUILT_WATCHER" ]]; then
    echo "Error: watcher executable not found at $BUILT_WATCHER. Run ./build.sh first." >&2
    exit 1
fi

mkdir -p "$SUPPORT_DIR" "$AGENTS_DIR"

# Unload any previous instance cleanly
launchctl bootout "gui/$UID_NUM/$LABEL" 2>/dev/null || true

cp "$BUILT_WATCHER" "$INSTALLED_WATCHER"
chmod +x "$INSTALLED_WATCHER"
codesign --force --sign - "$INSTALLED_WATCHER"

cat > "$PLIST_PATH" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$LABEL</string>
    <key>ProgramArguments</key>
    <array>
        <string>$INSTALLED_WATCHER</string>
        <string>$APP_BUNDLE</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>ProcessType</key>
    <string>Background</string>
    <key>StandardErrorPath</key>
    <string>/tmp/spotify-now-playing-watcher.log</string>
</dict>
</plist>
EOF

launchctl bootstrap "gui/$UID_NUM" "$PLIST_PATH"
echo "Installed and started LaunchAgent: $PLIST_PATH"
echo "Watching Spotify -> will launch $APP_BUNDLE automatically."
