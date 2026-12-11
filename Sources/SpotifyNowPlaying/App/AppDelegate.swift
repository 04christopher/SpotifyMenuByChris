import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var menuBarPanel: MenuBarPanelController!
    private var settingsWindow: SettingsWindowController!
    private var controller: SpotifyController!
    private var updateChecker: UpdateChecker!
    private var hotkeyManager: GlobalHotkeyManager!
    private var miniPlayerController: MiniPlayerPanelController!
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        controller = SpotifyController()
        controller.onSpotifyTerminated = {
            NSApp.terminate(nil)
        }
        updateChecker = UpdateChecker()
        hotkeyManager = GlobalHotkeyManager()
        hotkeyManager.onTrigger = { [weak self] in
            self?.controller.isMiniPlayerVisible.toggle()
        }

        miniPlayerController = MiniPlayerPanelController(controller: controller)
        settingsWindow = SettingsWindowController(
            controller: controller,
            updateChecker: updateChecker,
            hotkeyManager: hotkeyManager
        )

        setupStatusItem()
        setupDropdownPanel()
        bindState()

        // Apply initial mini-player visibility, sync watcher, and quietly check for updates
        miniPlayerController.setVisible(controller.isMiniPlayerVisible)
        WatcherManager.sync(enabled: controller.syncWithSpotify)
        updateChecker.checkQuietlyOnLaunch()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }

        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(handleStatusItemClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        updateStatusBarAppearance()
    }

    private func setupDropdownPanel() {
        menuBarPanel = MenuBarPanelController(
            controller: controller,
            updateChecker: updateChecker,
            statusButtonProvider: { [weak self] in self?.statusItem.button },
            settingsWindowRectProvider: { [weak self] in self?.settingsWindow.visibleFrameOnScreen },
            onOpenSettings: { [weak self] in
                self?.settingsWindow.show()
            },
            onQuit: { NSApp.terminate(nil) }
        )
    }

    private func bindState() {
        let playbackStream = Publishers.CombineLatest3(
            controller.$currentTrack,
            controller.$playbackState,
            controller.$isSpotifyRunning
        )

        let menuBarPrefsStream = Publishers.CombineLatest4(
            controller.$menuBarStyle,
            controller.$showMenuBarIcon,
            controller.$menuBarMaxWidth,
            controller.$hideMenuBarTextWhenPaused
        )

        Publishers.CombineLatest(playbackStream, menuBarPrefsStream)
            .receive(on: RunLoop.main)
            .sink { [weak self] _, _ in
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

        let canShowText: Bool = {
            guard controller.menuBarStyle.showsText,
                  controller.isSpotifyRunning,
                  controller.currentTrack != nil else { return false }
            if controller.hideMenuBarTextWhenPaused && !controller.isPlaying {
                return false
            }
            return true
        }()

        button.title = ""

        if canShowText, let track = controller.currentTrack {
            let includeIcon = controller.showMenuBarIcon
            let maxWidth = CGFloat(controller.menuBarMaxWidth)

            switch controller.menuBarStyle {
            case .twoLine:
                if track.artist.isEmpty {
                    button.image = renderSingleLineMenuBarImage(
                        symbolName: includeIcon ? symbolName : nil,
                        text: track.name,
                        maxTextWidth: maxWidth
                    )
                } else {
                    button.image = renderTwoLineMenuBarImage(
                        symbolName: includeIcon ? symbolName : nil,
                        topLine: track.name,
                        bottomLine: track.artist,
                        maxTextWidth: maxWidth
                    )
                }
            case .singleLine:
                button.image = renderSingleLineMenuBarImage(
                    symbolName: includeIcon ? symbolName : nil,
                    text: track.menuBarTitle,
                    maxTextWidth: maxWidth
                )
            case .trackOnly:
                button.image = renderSingleLineMenuBarImage(
                    symbolName: includeIcon ? symbolName : nil,
                    text: track.name,
                    maxTextWidth: maxWidth
                )
            case .iconOnly:
                button.image = renderIconOnlyImage(symbolName: symbolName)
            }

            button.toolTip = track.menuBarTitle
        } else {
            button.image = renderIconOnlyImage(symbolName: symbolName)
            if let track = controller.currentTrack, controller.isSpotifyRunning {
                button.toolTip = track.menuBarTitle
            } else {
                button.toolTip = "Spotify Menu by Chris"
            }
        }
    }

    // MARK: - Resolution-Independent Retina Template Renderers

    private func symbolImage(named symbolName: String) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        return NSImage(systemSymbolName: symbolName, accessibilityDescription: "Spotify Menu by Chris")?
            .withSymbolConfiguration(config)
    }

    private func renderIconOnlyImage(symbolName: String) -> NSImage? {
        guard let symbol = symbolImage(named: symbolName) else { return nil }
        let canvasSize = NSSize(width: 18, height: 22)
        let image = NSImage(size: canvasSize, flipped: false) { _ in
            let drawOrigin = NSPoint(
                x: ((canvasSize.width - symbol.size.width) / 2).rounded(),
                y: ((canvasSize.height - symbol.size.height) / 2).rounded()
            )
            symbol.draw(in: NSRect(origin: drawOrigin, size: symbol.size))
            return true
        }
        image.isTemplate = true
        return image
    }

    private func renderSingleLineMenuBarImage(
        symbolName: String?,
        text: String,
        maxTextWidth: CGFloat
    ) -> NSImage {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail

        let font = NSFont.systemFont(ofSize: 12.5, weight: .regular)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.black.withAlphaComponent(0.95),
            .paragraphStyle: paragraph
        ]
        let attrStr = NSAttributedString(string: text, attributes: attrs)
        let measured = attrStr.size()
        let textWidth = min(ceil(measured.width), maxTextWidth)

        let iconSlotWidth: CGFloat = (symbolName != nil) ? 16 : 0
        let gap: CGFloat = (symbolName != nil) ? 5 : 0
        let totalWidth = max(18, iconSlotWidth + gap + textWidth + 2)
        let height: CGFloat = 22
        let symbol = symbolName.flatMap { symbolImage(named: $0) }

        let image = NSImage(size: NSSize(width: totalWidth, height: height), flipped: false) { _ in
            if let symbol {
                let iconOrigin = NSPoint(
                    x: ((iconSlotWidth - symbol.size.width) / 2).rounded(),
                    y: ((height - symbol.size.height) / 2).rounded()
                )
                symbol.draw(in: NSRect(origin: iconOrigin, size: symbol.size))
            }

            let textHeight = ceil(measured.height)
            let textRect = NSRect(
                x: iconSlotWidth + gap,
                y: ((height - textHeight) / 2).rounded(),
                width: textWidth,
                height: textHeight
            )
            attrStr.draw(with: textRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
            return true
        }
        image.isTemplate = true
        return image
    }

    private func renderTwoLineMenuBarImage(
        symbolName: String?,
        topLine: String,
        bottomLine: String,
        maxTextWidth: CGFloat
    ) -> NSImage {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail

        let topFont = NSFont.systemFont(ofSize: 9.5, weight: .semibold)
        let bottomFont = NSFont.systemFont(ofSize: 8.5, weight: .regular)

        let topAttr = NSAttributedString(
            string: topLine,
            attributes: [
                .font: topFont,
                .foregroundColor: NSColor.black.withAlphaComponent(0.96),
                .paragraphStyle: paragraph
            ]
        )
        let bottomAttr = NSAttributedString(
            string: bottomLine,
            attributes: [
                .font: bottomFont,
                .foregroundColor: NSColor.black.withAlphaComponent(0.62),
                .paragraphStyle: paragraph
            ]
        )

        let measuredW = max(ceil(topAttr.size().width), ceil(bottomAttr.size().width))
        let textWidth = min(measuredW, maxTextWidth)

        let iconSlotWidth: CGFloat = (symbolName != nil) ? 16 : 0
        let gap: CGFloat = (symbolName != nil) ? 5 : 0
        let totalWidth = max(18, iconSlotWidth + gap + textWidth + 2)
        let height: CGFloat = 22
        let symbol = symbolName.flatMap { symbolImage(named: $0) }

        let image = NSImage(size: NSSize(width: totalWidth, height: height), flipped: false) { _ in
            if let symbol {
                let iconOrigin = NSPoint(
                    x: ((iconSlotWidth - symbol.size.width) / 2).rounded(),
                    y: ((height - symbol.size.height) / 2).rounded()
                )
                symbol.draw(in: NSRect(origin: iconOrigin, size: symbol.size))
            }

            let textX = iconSlotWidth + gap
            let topRect = NSRect(x: textX, y: 10.5, width: textWidth, height: 11.0)
            let bottomRect = NSRect(x: textX, y: 0.5, width: textWidth, height: 10.5)
            topAttr.draw(with: topRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
            bottomAttr.draw(with: bottomRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
            return true
        }
        image.isTemplate = true
        return image
    }

    private func truncate(_ text: String, maxLength: Int) -> String {
        guard text.count > maxLength else { return text }
        let idx = text.index(text.startIndex, offsetBy: maxLength - 1)
        return String(text[..<idx]).trimmingCharacters(in: .whitespaces) + "…"
    }

    // MARK: - Click & Context Menu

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

        let playPauseItem = NSMenuItem(
            title: controller.isPlaying ? "Pause" : "Play",
            action: #selector(menuPlayPause),
            keyEquivalent: ""
        )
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

        let miniSizeMenuItem = NSMenuItem(title: "Mini-Player Size", action: nil, keyEquivalent: "")
        let miniSizeSubmenu = NSMenu()
        for sizeOption in MiniPlayerSize.allCases {
            let item = NSMenuItem(
                title: sizeOption.displayName,
                action: #selector(menuSelectMiniPlayerSize(_:)),
                keyEquivalent: ""
            )
            item.representedObject = sizeOption.rawValue
            item.state = (controller.miniPlayerSize == sizeOption) ? .on : .off
            item.target = self
            miniSizeSubmenu.addItem(item)
        }
        miniSizeMenuItem.submenu = miniSizeSubmenu
        menu.addItem(miniSizeMenuItem)

        let styleMenuItem = NSMenuItem(title: "Menu Bar Style", action: nil, keyEquivalent: "")
        let styleSubmenu = NSMenu()
        for styleOption in MenuBarStyle.allCases {
            let item = NSMenuItem(
                title: styleOption.displayName,
                action: #selector(menuSelectMenuBarStyle(_:)),
                keyEquivalent: ""
            )
            item.representedObject = styleOption.rawValue
            item.state = (controller.menuBarStyle == styleOption) ? .on : .off
            item.target = self
            styleSubmenu.addItem(item)
        }
        styleMenuItem.submenu = styleSubmenu
        menu.addItem(styleMenuItem)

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

        let syncItem = NSMenuItem(
            title: "Open & Close with Spotify",
            action: #selector(menuToggleSyncWithSpotify),
            keyEquivalent: ""
        )
        syncItem.state = controller.syncWithSpotify ? .on : .off
        syncItem.target = self
        menu.addItem(syncItem)

        menu.addItem(.separator())

        let openSpotifyItem = NSMenuItem(title: "Open Spotify", action: #selector(menuOpenSpotify), keyEquivalent: "")
        openSpotifyItem.target = self
        menu.addItem(openSpotifyItem)

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(menuOpenSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let updateItem = NSMenuItem(title: "Check for Updates…", action: #selector(menuCheckForUpdates), keyEquivalent: "")
        updateItem.target = self
        menu.addItem(updateItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Spotify Menu by Chris", action: #selector(menuQuit), keyEquivalent: "q")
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
    @objc private func menuToggleSyncWithSpotify() { controller.syncWithSpotify.toggle() }
    @objc private func menuSelectTheme(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let selected = AppTheme(rawValue: raw) {
            controller.theme = selected
        }
    }
    @objc private func menuSelectMenuBarStyle(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let selected = MenuBarStyle(rawValue: raw) {
            controller.menuBarStyle = selected
        }
    }
    @objc private func menuSelectMiniPlayerSize(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let selected = MiniPlayerSize(rawValue: raw) {
            controller.miniPlayerSize = selected
        }
    }
    @objc private func menuOpenSpotify() { controller.openSpotify() }
    @objc private func menuOpenSettings() { settingsWindow.show() }
    @objc private func menuCheckForUpdates() {
        settingsWindow.show()
        updateChecker.checkForUpdates(userInitiated: true)
    }
    @objc private func menuQuit() { NSApp.terminate(nil) }
}
