# Christopher's Spotify Now Playing Menu for Mac (macOS)

Super lightweight app that doesn't use Spotify API!
## Features

- **Menu Bar Display & Dropdown**: Shows the current track right in your top menu bar (or icon-only). Left-click drops a sleek control panel directly below the menu bar item with album art, interactive progress scrubbing, shuffle/repeat, volume, and one-click link copy.

<img width="1958" height="170" alt="image" src="https://github.com/user-attachments/assets/57dbf381-461d-4297-8e78-2d2e10e10739" />

<img width="1505" height="241" alt="image" src="https://github.com/user-attachments/assets/12cb397d-0c7c-4913-b994-e6ad18fe1355" />

<img width="951" height="230" alt="image" src="https://github.com/user-attachments/assets/2938c2f2-8669-4aab-8f62-29670481cab1" />


<img width="479" height="438" alt="image" src="https://github.com/user-attachments/assets/3d2912bb-707c-46c0-898d-5e4c18aef5fd" />

- **Draggable Floating Mini-Player**: Always-on-top frosted widget that floats across Spaces without stealing window focus, drags from anywhere on the card, and remembers its screen position.
- **Native Liquid Glass & Themes**: Built-in **Settings** window with 6 live-preview themes:
  - **Liquid Glass** — native macOS 26+ `NSGlassEffectView` refraction with subtle album tinting
  - **Clear Glass** — pure optical transparent glass
  - **Album Glow** — dynamic color tinting extracted from the current album cover
  - **Obsidian** — minimal high-contrast dark glass
  - **Spotify** — dark charcoal with classic Spotify green accents
  - **Christmas** — animated winter pastel theme with icy crystal snowflakes, twinkling fairy lights, swaying ornaments, and holly accents
- **Open & Close with Spotify**: Optional event-driven `LaunchAgent` watcher (`SpotifyWatcher`) that launches the app when Spotify opens (zero polling) and quits it automatically when Spotify closes.
- **Zero API Keys**: Talks directly to the Spotify desktop app over macOS AppleScript and `com.spotify.client.PlaybackStateChanged` notifications (never auto-launches Spotify if it's closed).

## Requirements

- macOS 13.0+ (macOS 26+ unlocks native `NSGlassEffectView` Liquid Glass; earlier versions gracefully use `NSVisualEffectView`)
- Spotify desktop app for macOS
- Swift 5.9+ / Xcode Command Line Tools (to build from source)

## Build & Run

```bash
chmod +x build.sh scripts/install_watcher.sh scripts/uninstall_watcher.sh

# Build and launch locally
./build.sh --open

# Build, install to /Applications, and enable auto open/close with Spotify
./build.sh --install --enable-watcher --open
```

### Build a Shareable Universal Release Archive

```bash
./build.sh --universal --zip
```

This builds an Apple Silicon + Intel universal `.app` bundle and packages `build/SpotifyNowPlaying.zip` ready for GitHub Releases.

> **Sharing unsigned builds**: Without an Apple Developer ID / notarization, macOS Gatekeeper will warn recipients on first open. They can allow it via **System Settings → Privacy & Security → Open Anyway**, or run:
> ```bash
> xattr -dr com.apple.quarantine /Applications/SpotifyNowPlaying.app
> ```

### First-Time macOS Automation Permission

The first time Spotify is running while this app is open, macOS prompts:
> *"Spotify Now Playing" wants access to control "Spotify".*

Click **Allow** so it can read track info and control playback. You can update this anytime in **System Settings → Privacy & Security → Automation**.

### Removing the Background Watcher

```bash
./scripts/uninstall_watcher.sh
```

## Project Structure

```text
├── Package.swift
├── build.sh
├── Resources/
│   └── Info.plist
├── scripts/
│   ├── make_icon.swift
│   ├── install_watcher.sh
│   └── uninstall_watcher.sh
└── Sources/
    ├── SpotifyNowPlaying/
    │   ├── main.swift
    │   ├── App/
    │   │   └── AppDelegate.swift
    │   ├── Spotify/
    │   │   ├── SpotifyController.swift
    │   │   └── SpotifyTrack.swift
    │   ├── Themes/
    │   │   ├── AppTheme.swift
    │   │   ├── ThemeSurfaces.swift
    │   │   └── ChristmasEffects.swift
    │   └── UI/
    │       ├── MenuBarPanelController.swift
    │       ├── MiniPlayerPanelController.swift
    │       ├── MiniPlayerView.swift
    │       ├── PlayerComponents.swift
    │       ├── PopoverPlayerView.swift
    │       ├── SettingsView.swift
    │       └── SettingsWindowController.swift
    └── SpotifyWatcher/
        └── main.swift
```

## Adding a New Theme

1. Add a new case to `AppTheme` in `Sources/SpotifyNowPlaying/Themes/AppTheme.swift`.
2. Add its background & border styling in `Sources/SpotifyNowPlaying/Themes/ThemeSurfaces.swift` (and any custom animated overlays as a new file under `Themes/`).
3. Add its miniature preview card in `Sources/SpotifyNowPlaying/UI/SettingsView.swift`.

## License

MIT — see [LICENSE](LICENSE).
