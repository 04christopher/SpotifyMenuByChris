import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var menuBarPanel: MenuBarPanelController!
    private var settingsWindow: SettingsWindowController!
    private var controller: SpotifyController!
    private var miniPlayerController: MiniPlayerPanelController!
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        controller = SpotifyController()
        controller.onSpotifyTerminated = {
            NSApp.terminate(nil)
        }
        miniPlayerController = MiniPlayerPanelController(controller: controller)
        settingsWindow = SettingsWindowController(controller: controller)

        setupStatusItem()
        setupDropdownPanel()
        bindState()

        // Apply initial mini-player visibility
        miniPlayerController.setVisible(controller.isMiniPlayerVisible)
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }

        button.imagePosition = .imageLeading
        button.target = self
        button.action = #selector(handleStatusItemClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        updateStatusBarAppearance()
    }

    private func setupDropdownPanel() {
        menuBarPanel = MenuBarPanelController(
            controller: controller,
            statusButtonProvider: { [weak self] in self?.statusItem.button },
            settingsWindowRectProvider: { [weak self] in self?.settingsWindow.visibleFrameOnScreen },
            onOpenSettings: { [weak self] in
                self?.settingsWindow.show()
            },
            onQuit: { NSApp.terminate(nil) }
        )
    }

    private func bindState() {
        Publishers.CombineLatest4(
            controller.$currentTrack,
            controller.$playbackState,
            controller.$isSpotifyRunning,
            controller.$showTrackInMenuBar
        )
        .receive(on: RunLoop.main)
        .sink { [weak self] _, _, _, _ in
            self?.updateStatusBarAppearance()
        }
        .store(in: &cancellables)

        controller.$isMiniPlayerVisible
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] visible in
                self?.miniPlayerController.setVisible(visible)
            }
            .store(in: &cancellables)
    }

    private func updateStatusBarAppearance() {
        guard let button = statusItem.button else { return }

        let symbolName: String
        if controller.isSpotifyRunning && controller.isPlaying {
            symbolName = "music.note"
        } else if controller.isSpotifyRunning && controller.currentTrack != nil {
            symbolName = "pause.fill"
        } else {
            symbolName = "music.note"
        }

        button.image = fixedWidthMenuBarIcon(symbolName: symbolName)

        if controller.showTrackInMenuBar,
           controller.isSpotifyRunning,
           let track = controller.currentTrack {
            let title = truncate(track.menuBarTitle, maxLength: 32)
            button.title = " \(title)"
            button.toolTip = "\(track.name) — \(track.artist)"
        } else {
            button.title = ""
            if let track = controller.currentTrack, controller.isSpotifyRunning {
                button.toolTip = "\(track.name) — \(track.artist)"
            } else {
                button.toolTip = "Spotify Now Playing"
            }
        }
    }

    private func fixedWidthMenuBarIcon(symbolName: String) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        guard let symbol = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Spotify Now Playing")?
            .withSymbolConfiguration(config) else {
            return nil
        }

        let canvasSize = NSSize(width: 16, height: 16)
        let canvas = NSImage(size: canvasSize)
        canvas.lockFocus()
        let drawOrigin = NSPoint(
            x: ((canvasSize.width - symbol.size.width) / 2).rounded(),
            y: ((canvasSize.height - symbol.size.height) / 2).rounded()
        )
        symbol.draw(in: NSRect(origin: drawOrigin, size: symbol.size))
        canvas.unlockFocus()
        canvas.isTemplate = true
        return canvas
    }

    private func truncate(_ text: String, maxLength: Int) -> String {
        guard text.count > maxLength else { return text }
        let idx = text.index(text.startIndex, offsetBy: maxLength - 1)
        return String(text[..<idx]).trimmingCharacters(in: .whitespaces) + "…"
    }

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePopover(sender)
            return
        }

        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            showContextMenu(for: sender)
        } else {
            togglePopover(sender)
        }
    }

    private func togglePopover(_ sender: NSStatusBarButton) {
        menuBarPanel.toggle()
    }

    private func showContextMenu(for sender: NSStatusBarButton) {
        if menuBarPanel.isShown {
            menuBarPanel.close()
        }

        let menu = NSMenu()

        if let track = controller.currentTrack, controller.isSpotifyRunning {
            let header = NSMenuItem(title: truncate(track.menuBarTitle, maxLength: 42), action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
            menu.addItem(.separator())
        }

        let playPauseTitle = controller.isPlaying ? "Pause" : "Play"
        let playPauseItem = NSMenuItem(title: playPauseTitle, action: #selector(menuPlayPause), keyEquivalent: "")
        playPauseItem.target = self
        menu.addItem(playPauseItem)

        let nextItem = NSMenuItem(title: "Next Track", action: #selector(menuNext), keyEquivalent: "")
        nextItem.target = self
        menu.addItem(nextItem)

        let prevItem = NSMenuItem(title: "Previous Track", action: #selector(menuPrevious), keyEquivalent: "")
        prevItem.target = self
        menu.addItem(prevItem)

        let shuffleItem = NSMenuItem(title: "Shuffle", action: #selector(menuToggleShuffle), keyEquivalent: "")
        shuffleItem.state = controller.isShuffling ? .on : .off
        shuffleItem.isEnabled = controller.shufflingEnabled
        shuffleItem.target = self
        menu.addItem(shuffleItem)

        menu.addItem(.separator())

        let miniItem = NSMenuItem(
            title: controller.isMiniPlayerVisible ? "Hide Floating Mini-Player" : "Show Floating Mini-Player",
            action: #selector(menuToggleMiniPlayer),
            keyEquivalent: ""
        )
        miniItem.target = self
        menu.addItem(miniItem)

        let barTextItem = NSMenuItem(
            title: "Show Track in Menu Bar",
            action: #selector(menuToggleMenuBarText),
            keyEquivalent: ""
        )
        barTextItem.state = controller.showTrackInMenuBar ? .on : .off
        barTextItem.target = self
        menu.addItem(barTextItem)

        let syncItem = NSMenuItem(
            title: "Open & Close with Spotify",
            action: #selector(menuToggleSyncWithSpotify),
            keyEquivalent: ""
        )
        syncItem.state = controller.syncWithSpotify ? .on : .off
        syncItem.target = self
        menu.addItem(syncItem)

        let themeMenuItem = NSMenuItem(title: "Theme", action: nil, keyEquivalent: "")
        let themeSubmenu = NSMenu()
        for themeOption in AppTheme.allCases {
            let item = NSMenuItem(
                title: themeOption.displayName,
                action: #selector(menuSelectTheme(_:)),
                keyEquivalent: ""
            )
            item.representedObject = themeOption.rawValue
            item.state = (controller.theme == themeOption) ? .on : .off
            item.target = self
            themeSubmenu.addItem(item)
        }
        themeMenuItem.submenu = themeSubmenu
        menu.addItem(themeMenuItem)

        let openSpotifyItem = NSMenuItem(title: "Open Spotify", action: #selector(menuOpenSpotify), keyEquivalent: "")
        openSpotifyItem.target = self
        menu.addItem(openSpotifyItem)

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(menuOpenSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Spotify Now Playing", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuPlayPause() { controller.togglePlayPause() }
    @objc private func menuNext() { controller.nextTrack() }
    @objc private func menuPrevious() { controller.previousTrack() }
    @objc private func menuToggleShuffle() { controller.toggleShuffle() }
    @objc private func menuToggleMiniPlayer() { controller.isMiniPlayerVisible.toggle() }
    @objc private func menuToggleMenuBarText() { controller.showTrackInMenuBar.toggle() }
    @objc private func menuToggleSyncWithSpotify() { controller.syncWithSpotify.toggle() }
    @objc private func menuSelectTheme(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let selected = AppTheme(rawValue: raw) {
            controller.theme = selected
        }
    }
    @objc private func menuOpenSpotify() { controller.openSpotify() }
    @objc private func menuOpenSettings() { settingsWindow.show() }
    @objc private func menuQuit() { NSApp.terminate(nil) }
}
