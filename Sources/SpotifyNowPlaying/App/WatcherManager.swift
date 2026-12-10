import Foundation

/// Manages the lightweight background `SpotifyWatcher` LaunchAgent so "Open & close with Spotify"
/// works automatically out of the box when users drag `SpotifyNowPlaying.app` into `/Applications`.
enum WatcherManager {
    private static let label = "com.chris.spotify-now-playing.watcher"

    private static var supportDirectoryURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/SpotifyNowPlaying", isDirectory: true)
    }

    private static var installedWatcherURL: URL {
        supportDirectoryURL.appendingPathComponent("SpotifyWatcher")
    }

    private static var launchAgentsDirectoryURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
    }

    private static var plistURL: URL {
        launchAgentsDirectoryURL.appendingPathComponent("\(label).plist")
    }

    private static var bundledWatcherURL: URL {
        Bundle.main.bundleURL
            .appendingPathComponent("Contents/Helpers/SpotifyWatcher")
    }

    static func sync(enabled: Bool) {
        let appBundlePath = Bundle.main.bundlePath
        let sourceWatcher = bundledWatcherURL
        DispatchQueue.global(qos: .utility).async {
            if enabled {
                installOrUpdate(appBundlePath: appBundlePath, bundledWatcher: sourceWatcher)
            } else {
                uninstall()
            }
        }
    }

    private static func installOrUpdate(appBundlePath: String, bundledWatcher: URL) {
        let fm = FileManager.default
        guard appBundlePath.hasSuffix(".app"),
              fm.isExecutableFile(atPath: bundledWatcher.path) else {
            return
        }

        let desiredPlist = makePlistContents(
            watcherPath: installedWatcherURL.path,
            appBundlePath: appBundlePath
        )

        // Skip re-bootstrapping if the plist and watcher binary are already up to date
        if let existingPlist = try? String(contentsOf: plistURL, encoding: .utf8),
           existingPlist == desiredPlist,
           filesMatch(bundledWatcher, installedWatcherURL),
           isLaunchAgentLoaded() {
            return
        }

        do {
            try fm.createDirectory(at: supportDirectoryURL, withIntermediateDirectories: true)
            try fm.createDirectory(at: launchAgentsDirectoryURL, withIntermediateDirectories: true)

            let uid = getuid()
            _ = run("/bin/launchctl", args: ["bootout", "gui/\(uid)/\(label)"])

            if fm.fileExists(atPath: installedWatcherURL.path) {
                try fm.removeItem(at: installedWatcherURL)
            }
            try fm.copyItem(at: bundledWatcher, to: installedWatcherURL)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: installedWatcherURL.path)

            // Re-sign copied helper ad-hoc so macOS accepts it cleanly
            _ = run("/usr/bin/codesign", args: ["--force", "--sign", "-", installedWatcherURL.path])

            try desiredPlist.write(to: plistURL, atomically: true, encoding: .utf8)
            _ = run("/bin/launchctl", args: ["bootstrap", "gui/\(uid)", plistURL.path])
        } catch {
            // Non-fatal: app continues working even if LaunchAgent registration is restricted
        }
    }

    private static func uninstall() {
        let fm = FileManager.default
        let uid = getuid()
        _ = run("/bin/launchctl", args: ["bootout", "gui/\(uid)/\(label)"])
        try? fm.removeItem(at: plistURL)
    }

    private static func isLaunchAgentLoaded() -> Bool {
        let uid = getuid()
        return run("/bin/launchctl", args: ["print", "gui/\(uid)/\(label)"]) == 0
    }

    private static func filesMatch(_ a: URL, _ b: URL) -> Bool {
        guard let dataA = try? Data(contentsOf: a),
              let dataB = try? Data(contentsOf: b) else {
            return false
        }
        return dataA == dataB
    }

    private static func makePlistContents(watcherPath: String, appBundlePath: String) -> String {
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>Label</key>
            <string>\(label)</string>
            <key>ProgramArguments</key>
            <array>
                <string>\(xmlEscape(watcherPath))</string>
                <string>\(xmlEscape(appBundlePath))</string>
            </array>
            <key>RunAtLoad</key>
            <true/>
            <key>KeepAlive</key>
            <true/>
            <key>ProcessType</key>
            <string>Background</string>
        </dict>
        </plist>
        """
    }

    private static func xmlEscape(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }

    @discardableResult
    private static func run(_ path: String, args: [String]) -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = args
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus
        } catch {
            return -1
        }
    }
}
