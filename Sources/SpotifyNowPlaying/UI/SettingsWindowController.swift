import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private let controller: SpotifyController
    private let updateChecker: UpdateChecker
    private let hotkeyManager: GlobalHotkeyManager

    var visibleFrameOnScreen: NSRect? {
        guard let window, window.isVisible else { return nil }
        return window.frame
    }

    init(
        controller: SpotifyController,
        updateChecker: UpdateChecker,
        hotkeyManager: GlobalHotkeyManager
    ) {
        self.controller = controller
        self.updateChecker = updateChecker
        self.hotkeyManager = hotkeyManager
        super.init()
    }

    func show() {
        if let window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let hosting = NSHostingController(
            rootView: SettingsView(
                controller: controller,
                updateChecker: updateChecker,
                hotkeyManager: hotkeyManager
            )
        )
        let win = NSWindow(contentViewController: hosting)
        win.title = "Spotify Menu By Chris Settings"
        win.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        win.setContentSize(NSSize(width: 510, height: 640))
        win.contentMinSize = NSSize(width: 500, height: 420)
        win.contentMaxSize = NSSize(width: 560, height: 960)
        win.isReleasedWhenClosed = false
        win.center()
        win.delegate = self

        self.window = win
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }
}
