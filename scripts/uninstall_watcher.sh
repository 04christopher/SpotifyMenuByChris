#!/usr/bin/env bash
set -euo pipefail

LABEL="com.chris.spotify-now-playing.watcher"
PLIST_PATH="$HOME/Library/LaunchAgents/$LABEL.plist"
SUPPORT_DIR="$HOME/Library/Application Support/SpotifyNowPlaying"
UID_NUM="$(id -u)"

launchctl bootout "gui/$UID_NUM/$LABEL" 2>/dev/null || true
rm -f "$PLIST_PATH"
rm -f "$SUPPORT_DIR/SpotifyWatcher"
echo "Removed LaunchAgent: $PLIST_PATH"
