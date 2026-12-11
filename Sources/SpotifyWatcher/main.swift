import AppKit
import Foundation

@MainActor
final class WatcherDelegate: NSObject, NSApplicationDelegate {
    private nonisolated static let spotifyBundleID = "com.spotify.client"
    private nonisolated static let helperBundleID = "com.chris.spotify-now-playing"
    private nonisolated static let syncKey = "syncWithSpotify"

    private var launchObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        launchObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.bundleIdentifier == Self.spotifyBundleID else { return }
            Task { @MainActor in
                self?.launchCompanionIfNeeded()
            }
        }

        if !NSRunningApplication.runningApplications(withBundleIdentifier: Self.spotifyBundleID).isEmpty {
            launchCompanionIfNeeded()
        }
    }

    private func isSyncEnabled() -> Bool {
        guard let defaults = UserDefaults(suiteName: Self.helperBundleID) else {
            return true
        }
        if defaults.object(forKey: Self.syncKey) == nil {
            return true
        }
        return defaults.bool(forKey: Self.syncKey)
    }

    private func resolveAppURL() -> URL? {
        let fm = FileManager.default

        if CommandLine.arguments.count >= 2 {
            let argPath = CommandLine.arguments[1]
            if fm.fileExists(atPath: argPath) {
                return URL(fileURLWithPath: argPath)
            }
        }

        let appsURL = URL(fileURLWithPath: "/Applications/Spotify Menu By Chris.app")
        if fm.fileExists(atPath: appsURL.path) {
            return appsURL
        }

        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.helperBundleID)
    }

    private func launchCompanionIfNeeded() {
        guard isSyncEnabled() else { return }

        let myPID = ProcessInfo.processInfo.processIdentifier
        let companionRunning = NSRunningApplication
            .runningApplications(withBundleIdentifier: Self.helperBundleID)
            .contains { $0.processIdentifier != myPID }
        guard !companionRunning else { return }

        guard let appURL = resolveAppURL() else { return }

        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        config.hides = false
        NSWorkspace.shared.openApplication(at: appURL, configuration: config) { _, error in
            if error != nil {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
                proc.arguments = ["-g", appURL.path]
                try? proc.run()
            }
        }
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)
    let delegate = WatcherDelegate()
    app.delegate = delegate
    app.run()
}
