#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_BIN_NAME="SpotifyNowPlaying"
APP_DISPLAY_NAME="Spotify Menu By Chris"
ARTIFACT_NAME="SpotifyMenuByChris"
WATCHER_NAME="SpotifyWatcher"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_DISPLAY_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
HELPERS_DIR="$CONTENTS_DIR/Helpers"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT_DIR/Resources/Info.plist" 2>/dev/null || echo "1.0.0")"

INSTALL_APP=false
OPEN_APP=false
ENABLE_WATCHER=false
DISABLE_WATCHER=false
UNIVERSAL=false
MAKE_ZIP=false
MAKE_DMG=false

for arg in "$@"; do
    case "$arg" in
        --install) INSTALL_APP=true ;;
        --open) OPEN_APP=true ;;
        --enable-watcher) ENABLE_WATCHER=true ;;
        --disable-watcher) DISABLE_WATCHER=true ;;
        --universal) UNIVERSAL=true ;;
        --zip) MAKE_ZIP=true ;;
        --dmg) MAKE_DMG=true ;;
        --release)
            UNIVERSAL=true
            MAKE_ZIP=true
            MAKE_DMG=true
            ;;
        -h|--help)
            echo "Usage: $0 [--release] [--universal] [--dmg] [--zip] [--install] [--enable-watcher] [--disable-watcher] [--open]"
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            echo "Usage: $0 [--release] [--universal] [--dmg] [--zip] [--install] [--enable-watcher] [--disable-watcher] [--open]" >&2
            exit 1
            ;;
    esac
done

cd "$ROOT_DIR"

if [[ "$UNIVERSAL" == true ]]; then
    echo "Building $APP_DISPLAY_NAME and $WATCHER_NAME v$VERSION (universal: arm64 + x86_64)..."
    swift build -c release --arch arm64
    ARM_DIR="$(swift build -c release --arch arm64 --show-bin-path)"
    swift build -c release --arch x86_64
    X86_DIR="$(swift build -c release --arch x86_64 --show-bin-path)"

    mkdir -p "$BUILD_DIR/universal-bin"
    APP_BIN="$BUILD_DIR/universal-bin/$APP_BIN_NAME"
    WATCHER_BIN="$BUILD_DIR/universal-bin/$WATCHER_NAME"
    lipo -create "$ARM_DIR/$APP_BIN_NAME" "$X86_DIR/$APP_BIN_NAME" -output "$APP_BIN"
    lipo -create "$ARM_DIR/$WATCHER_NAME" "$X86_DIR/$WATCHER_NAME" -output "$WATCHER_BIN"
    ARCH_SUFFIX="universal"
else
    echo "Building $APP_DISPLAY_NAME and $WATCHER_NAME v$VERSION (release)..."
    swift build -c release
    BIN_DIR="$(swift build -c release --show-bin-path)"
    APP_BIN="$BIN_DIR/$APP_BIN_NAME"
    WATCHER_BIN="$BIN_DIR/$WATCHER_NAME"
    ARCH_SUFFIX="$(uname -m)"
fi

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
mkdir -p "$MACOS_DIR" "$HELPERS_DIR" "$RESOURCES_DIR"

cp "$APP_BIN" "$MACOS_DIR/$APP_BIN_NAME"
cp "$WATCHER_BIN" "$HELPERS_DIR/$WATCHER_NAME"
cp "$WATCHER_BIN" "$BUILD_DIR/$WATCHER_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"

chmod +x "$MACOS_DIR/$APP_BIN_NAME" "$HELPERS_DIR/$WATCHER_NAME" "$BUILD_DIR/$WATCHER_NAME"

# Generate AppIcon.icns
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
rm -rf "$ICONSET_DIR"
swift "$ROOT_DIR/scripts/make_icon.swift" "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
rm -rf "$ICONSET_DIR"

# Ad-hoc sign embedded helper first, then the outer bundle
codesign --force --sign - "$HELPERS_DIR/$WATCHER_NAME"
codesign --force --sign - "$BUILD_DIR/$WATCHER_NAME"
codesign --force --deep --sign - "$APP_BUNDLE"

echo "Built: $APP_BUNDLE"

ARTIFACT_BASE="$BUILD_DIR/${ARTIFACT_NAME}-v${VERSION}-${ARCH_SUFFIX}"

if [[ "$MAKE_ZIP" == true ]]; then
    ZIP_PATH="${ARTIFACT_BASE}.zip"
    rm -f "$ZIP_PATH"
    ditto -c -k --keepParent "$APP_BUNDLE" "$ZIP_PATH"
    echo "Packaged ZIP: $ZIP_PATH"
fi

if [[ "$MAKE_DMG" == true ]]; then
    DMG_PATH="${ARTIFACT_BASE}.dmg"
    STAGING_DIR="$BUILD_DIR/dmg-staging"
    rm -rf "$STAGING_DIR" "$DMG_PATH"
    mkdir -p "$STAGING_DIR"

    cp -R "$APP_BUNDLE" "$STAGING_DIR/$APP_DISPLAY_NAME.app"
    ln -s /Applications "$STAGING_DIR/Applications"

    hdiutil create \
        -volname "$APP_DISPLAY_NAME" \
        -srcfolder "$STAGING_DIR" \
        -ov \
        -format UDZO \
        -imagekey zlib-level=9 \
        "$DMG_PATH" >/dev/null

    rm -rf "$STAGING_DIR"
    echo "Packaged DMG: $DMG_PATH"
fi

TARGET_APP="$APP_BUNDLE"
if [[ "$INSTALL_APP" == true ]]; then
    TARGET_APP="/Applications/$APP_DISPLAY_NAME.app"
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
