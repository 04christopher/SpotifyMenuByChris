#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="SpotifyNowPlaying"
WATCHER_NAME="SpotifyWatcher"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

INSTALL_APP=false
OPEN_APP=false
ENABLE_WATCHER=false
DISABLE_WATCHER=false
UNIVERSAL=false
MAKE_ZIP=false

for arg in "$@"; do
    case "$arg" in
        --install) INSTALL_APP=true ;;
        --open) OPEN_APP=true ;;
        --enable-watcher) ENABLE_WATCHER=true ;;
        --disable-watcher) DISABLE_WATCHER=true ;;
        --universal) UNIVERSAL=true ;;
        --zip) MAKE_ZIP=true ;;
        -h|--help)
            echo "Usage: $0 [--universal] [--zip] [--install] [--enable-watcher] [--disable-watcher] [--open]"
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            echo "Usage: $0 [--universal] [--zip] [--install] [--enable-watcher] [--disable-watcher] [--open]" >&2
            exit 1
            ;;
    esac
done

cd "$ROOT_DIR"

if [[ "$UNIVERSAL" == true ]]; then
    echo "Building $APP_NAME and $WATCHER_NAME (universal: arm64 + x86_64)..."
    swift build -c release --arch arm64 --arch x86_64
    BIN_DIR="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)"
else
    echo "Building $APP_NAME and $WATCHER_NAME (release)..."
    swift build -c release
    BIN_DIR="$(swift build -c release --show-bin-path)"
fi

APP_BIN="$BIN_DIR/$APP_NAME"
WATCHER_BIN="$BIN_DIR/$WATCHER_NAME"

if [[ ! -f "$APP_BIN" ]]; then
    echo "Error: compiled binary not found at $APP_BIN" >&2
    exit 1
fi
if [[ ! -f "$WATCHER_BIN" ]]; then
    echo "Error: compiled watcher binary not found at $WATCHER_BIN" >&2
    exit 1
fi

echo "Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$APP_BIN" "$MACOS_DIR/$APP_NAME"
cp "$WATCHER_BIN" "$BUILD_DIR/$WATCHER_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"

# Generate AppIcon.icns
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
rm -rf "$ICONSET_DIR"
swift "$ROOT_DIR/scripts/make_icon.swift" "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
rm -rf "$ICONSET_DIR"

# Ad-hoc sign so macOS Automation permissions persist cleanly
codesign --force --sign - "$BUILD_DIR/$WATCHER_NAME"
codesign --force --deep --sign - "$APP_BUNDLE"

echo "Built: $APP_BUNDLE"

if [[ "$MAKE_ZIP" == true ]]; then
    ZIP_PATH="$BUILD_DIR/$APP_NAME.zip"
    rm -f "$ZIP_PATH"
    ditto -c -k --keepParent "$APP_BUNDLE" "$ZIP_PATH"
    echo "Packaged: $ZIP_PATH"
fi

TARGET_APP="$APP_BUNDLE"
if [[ "$INSTALL_APP" == true ]]; then
    TARGET_APP="/Applications/$APP_NAME.app"
    echo "Installing to $TARGET_APP..."
    rm -rf "$TARGET_APP"
    cp -R "$APP_BUNDLE" "$TARGET_APP"
    echo "Installed: $TARGET_APP"
fi

if [[ "$ENABLE_WATCHER" == true ]]; then
    "$ROOT_DIR/scripts/install_watcher.sh" "$TARGET_APP"
elif [[ "$DISABLE_WATCHER" == true ]]; then
    "$ROOT_DIR/scripts/uninstall_watcher.sh"
fi

if [[ "$OPEN_APP" == true ]]; then
    echo "Launching $TARGET_APP..."
    open "$TARGET_APP"
fi
