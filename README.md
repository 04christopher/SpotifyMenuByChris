# Spotify Menu by Chris (macOS)

Super lightweight menu bar & floating mini-player for Spotify!

There is no virus in this app, I just don't have $99/y to pay apple for the license.

**[Download & Interactive Demo](https://04christopher.github.io/SpotifyMenuByChris/)**

<img width="1515" height="972" alt="image" src="https://github.com/user-attachments/assets/ed1cd25b-2db1-4a62-9719-881056d728df" />

## Features

**Menu Bar Display & Dropdown**: Shows the current track right in your top menu bar (collapsable to icon only). Left-click drops a control panel.

<img width="636" height="125" alt="image" src="https://github.com/user-attachments/assets/d31c960a-417f-43b2-8ff7-2fc73d7c29a0" />


<img width="844" height="498" alt="image" src="https://github.com/user-attachments/assets/09bb2555-8a34-477d-bdfb-4638e6918867" />


**Draggable Floating Mini-Player**:

<img width="641" height="312" alt="image" src="https://github.com/user-attachments/assets/8073c042-aa12-4e7d-85d7-e71150c02e07" />

 Draggable, always-on-top menu that floats across Spaces without stealing window focus and remembers its screen position.

**Settings Window**: themes and options!

<img width="525" height="580" alt="image" src="https://github.com/user-attachments/assets/8d978abc-3d07-4329-a839-0ddb4d30be82" />

**Open & Close with Spotify**: You have the option to pair the launch/exit of the menu with the launch of Spotify app (recommended).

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

### First-Time Opening (macOS Gatekeeper)

Because this is a free indie app without a paid Apple Developer certificate, macOS will show *"Apple could not verify 'Spotify Menu by Chris.app'..."* on first launch:

1. Drag **Spotify Menu by Chris.app** into **Applications**, open it, and click **Done** on the popup.
2. Open **System Settings → Privacy & Security**, scroll down to **Security**, and click **Open Anyway**.

Or allow it in one line via Terminal:
```bash
xattr -dr com.apple.quarantine "/Applications/Spotify Menu by Chris.app"
```

### First-Time macOS Automation Permission

The first time Spotify is running while this app is open, macOS prompts:
> *"Spotify Menu by Chris" wants access to control "Spotify".*

Click **Allow** so it can read track info and control playback. You can update this anytime in **System Settings → Privacy & Security → Automation**.

### Feedback & Theme Requests

Theme suggestions, feature ideas, or bug reports are always welcome — send them directly through the **[Feedback and Requests form](https://04christopher.github.io/SpotifyMenuByChris/#feedback)** or open an issue on GitHub.

### Uninstalling

If you enabled **Open & close with Spotify**, toggle it off in **Settings…** first (to remove the background LaunchAgent), then drag **Spotify Menu by Chris.app** to the Trash.

## License

MIT — see [LICENSE](LICENSE).
