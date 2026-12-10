# Christopher's Spotify Now Playing Menu for Mac (macOS)

Super lightweight app that doesn't use Spotify API!
## Features

**Menu Bar Display & Dropdown**: Shows the current track right in your top menu bar (collapsable to icon only). Left-click drops a control panel.
<img width="1958" height="170" alt="image" src="https://github.com/user-attachments/assets/57dbf381-461d-4297-8e78-2d2e10e10739" />

<img width="844" height="498" alt="image" src="https://github.com/user-attachments/assets/09bb2555-8a34-477d-bdfb-4638e6918867" />


**Draggable Floating Mini-Player**:

<img width="641" height="312" alt="image" src="https://github.com/user-attachments/assets/8073c042-aa12-4e7d-85d7-e71150c02e07" />

 Draggable, always-on-top menu that floats across Spaces without stealing window focus and remembers its screen position.

- **Native Liquid Glass & Themes**: Built-in **Settings** window with live-preview themes:
  - **Liquid Glass** — native macOS 26+ `NSGlassEffectView` refraction with subtle album tinting
  - **Clear Glass** — pure optical transparent glass
  - **Album Glow** — dynamic color tinting extracted from the current album cover
  - **Obsidian** — minimal high-contrast dark glass
  - **Christmas** — animated winter pastel theme with icy crystal snowflakes, twinkling fairy lights, swaying ornaments, and holly accents
- **Open & Close with Spotify**: You have the option to pair the launch/exit of the menu with the launch of Spotify app (recommended).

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

## Adding a New 

Please recommend new themes to me!

1. Add a new case to `AppTheme` in `Sources/SpotifyNowPlaying/Themes/AppTheme.swift`.
2. Add its background & border styling in `Sources/SpotifyNowPlaying/Themes/ThemeSurfaces.swift` (and any custom animated overlays as a new file under `Themes/`).
3. Add its miniature preview card in `Sources/SpotifyNowPlaying/UI/SettingsView.swift`.

## License

MIT — see [LICENSE](LICENSE).
