import AppKit
import Combine
import Foundation
import SwiftUI

@MainActor
final class SpotifyController: ObservableObject {
    nonisolated static let spotifyBundleID = "com.spotify.client"

    @Published private(set) var isSpotifyRunning: Bool = false
    @Published private(set) var playbackState: PlaybackState = .stopped
    @Published private(set) var currentTrack: SpotifyTrack?
    @Published var playerPosition: Double = 0
    @Published var volume: Double = 50
    @Published private(set) var isShuffling: Bool = false
    @Published private(set) var shufflingEnabled: Bool = true
    @Published private(set) var isRepeating: Bool = false
    @Published private(set) var repeatingEnabled: Bool = true
    @Published private(set) var artworkImage: NSImage?
    @Published private(set) var accentNSColor: NSColor = NSColor(srgbRed: 0.11, green: 0.73, blue: 0.33, alpha: 1.0)
    @Published private(set) var accentColor: Color = Color(red: 0.11, green: 0.73, blue: 0.33)
    @Published private(set) var permissionDenied: Bool = false
    @Published private(set) var copiedLinkFeedback: Bool = false

    @Published var theme: AppTheme {
        didSet {
            UserDefaults.standard.set(theme.rawValue, forKey: Keys.theme)
        }
    }

    @Published var menuBarStyle: MenuBarStyle {
        didSet {
            UserDefaults.standard.set(menuBarStyle.rawValue, forKey: Keys.menuBarStyle)
        }
    }

    @Published var showMenuBarIcon: Bool {
        didSet {
            UserDefaults.standard.set(showMenuBarIcon, forKey: Keys.showMenuBarIcon)
        }
    }

    @Published var menuBarMaxWidth: Double {
        didSet {
            UserDefaults.standard.set(menuBarMaxWidth, forKey: Keys.menuBarMaxWidth)
        }
    }

    @Published var hideMenuBarTextWhenPaused: Bool {
        didSet {
            UserDefaults.standard.set(hideMenuBarTextWhenPaused, forKey: Keys.hideMenuBarTextWhenPaused)
        }
    }

    @Published var isMiniPlayerVisible: Bool {
        didSet {
            UserDefaults.standard.set(isMiniPlayerVisible, forKey: Keys.isMiniPlayerVisible)
        }
    }

    @Published var miniPlayerSize: MiniPlayerSize {
        didSet {
            UserDefaults.standard.set(miniPlayerSize.rawValue, forKey: Keys.miniPlayerSize)
        }
    }

    @Published var syncWithSpotify: Bool {
        didSet {
            UserDefaults.standard.set(syncWithSpotify, forKey: Keys.syncWithSpotify)
            WatcherManager.sync(enabled: syncWithSpotify)
        }
    }

    var onSpotifyTerminated: (() -> Void)?

    var isSeeking: Bool = false
    var isAdjustingVolume: Bool = false

    private enum Keys {
        static let legacyShowTrackInMenuBar = "showTrackInMenuBar"
        static let menuBarStyle = "menuBarStyle"
        static let showMenuBarIcon = "showMenuBarIcon"
        static let menuBarMaxWidth = "menuBarMaxWidth"
        static let hideMenuBarTextWhenPaused = "hideMenuBarTextWhenPaused"
        static let isMiniPlayerVisible = "isMiniPlayerVisible"
        static let miniPlayerSize = "miniPlayerSize"
        static let syncWithSpotify = "syncWithSpotify"
        static let theme = "appTheme"
    }

    private let artworkCache = NSCache<NSString, NSImage>()
    private var lastArtworkURL: String = ""
    private var artworkTask: Task<Void, Never>?
    private var pollTimer: Timer?
    private var progressTimer: Timer?
    private var lastPollTime: Date = .distantPast
    private var isPolling: Bool = false
    private var mutationGeneration: UInt64 = 0
    private var pendingMutationUntil: Date = .distantPast
    private var observers: [NSObjectProtocol] = []

    var isPlaying: Bool {
        playbackState == .playing
    }

    init() {
        let defaults = UserDefaults.standard
        if let savedStyle = defaults.string(forKey: Keys.menuBarStyle),
           let parsedStyle = MenuBarStyle(rawValue: savedStyle) {
            self.menuBarStyle = parsedStyle
        } else if defaults.object(forKey: Keys.legacyShowTrackInMenuBar) != nil {
            self.menuBarStyle = defaults.bool(forKey: Keys.legacyShowTrackInMenuBar) ? .singleLine : .iconOnly
        } else {
            self.menuBarStyle = .singleLine
        }

        if defaults.object(forKey: Keys.showMenuBarIcon) == nil {
            self.showMenuBarIcon = true
        } else {
            self.showMenuBarIcon = defaults.bool(forKey: Keys.showMenuBarIcon)
        }

        if defaults.object(forKey: Keys.menuBarMaxWidth) == nil {
            self.menuBarMaxWidth = 175
        } else {
            let stored = defaults.double(forKey: Keys.menuBarMaxWidth)
            self.menuBarMaxWidth = min(320, max(100, stored))
        }

        if defaults.object(forKey: Keys.hideMenuBarTextWhenPaused) == nil {
            self.hideMenuBarTextWhenPaused = false
        } else {
            self.hideMenuBarTextWhenPaused = defaults.bool(forKey: Keys.hideMenuBarTextWhenPaused)
        }

        if defaults.object(forKey: Keys.isMiniPlayerVisible) == nil {
            self.isMiniPlayerVisible = true
        } else {
            self.isMiniPlayerVisible = defaults.bool(forKey: Keys.isMiniPlayerVisible)
        }

        if let savedSize = defaults.string(forKey: Keys.miniPlayerSize),
           let parsedSize = MiniPlayerSize(rawValue: savedSize) {
            self.miniPlayerSize = parsedSize
        } else {
            self.miniPlayerSize = .medium
        }

        if defaults.object(forKey: Keys.syncWithSpotify) == nil {
            self.syncWithSpotify = true
            defaults.set(true, forKey: Keys.syncWithSpotify)
        } else {
            self.syncWithSpotify = defaults.bool(forKey: Keys.syncWithSpotify)
        }

        if let savedTheme = defaults.string(forKey: Keys.theme),
           let parsed = AppTheme(rawValue: savedTheme) {
            self.theme = parsed
        } else {
            self.theme = .christmas
        }

        artworkCache.countLimit = 40
        setupObservers()
        startTimers()
        refreshNow()
    }

    deinit {
        pollTimer?.invalidate()
        progressTimer?.invalidate()
        let dnc = DistributedNotificationCenter.default()
        let ws = NSWorkspace.shared.notificationCenter
        for obs in observers {
            dnc.removeObserver(obs)
            ws.removeObserver(obs)
        }
    }

    // MARK: - Observers & Timers

    private func setupObservers() {
        let playbackObs = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.spotify.client.PlaybackStateChanged"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor in
                self?.handleSpotifyNotification(notification)
            }
        }
        observers.append(playbackObs)

        let launchObs = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.bundleIdentifier == Self.spotifyBundleID else { return }
            Task { @MainActor in
                self?.isSpotifyRunning = true
                // Give Spotify a moment to finish initializing its AppleScript bridge
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                self?.refreshNow()
            }
        }
        observers.append(launchObs)

        let termObs = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.bundleIdentifier == Self.spotifyBundleID else { return }
            Task { @MainActor in
                self?.clearStateBecauseNotRunning()
                if self?.syncWithSpotify == true {
                    self?.onSpotifyTerminated?()
                }
            }
        }
        observers.append(termObs)
    }

    private func startTimers() {
        // Lightweight smooth progress tick every 0.5s while playing
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isPlaying, !self.isSeeking, let track = self.currentTrack else { return }
                let next = self.playerPosition + 0.5
                self.playerPosition = min(next, track.duration)
            }
        }

        // Sync with Spotify every 2.0s while running
        pollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshNow()
            }
        }
    }

    private func handleSpotifyNotification(_ notification: Notification) {
        // Ignore stale notifications arriving while a local toggle command is still executing
        guard Date() >= pendingMutationUntil else { return }

        guard let info = notification.userInfo else {
            refreshNow()
            return
        }

        if let stateStr = info["Player State"] as? String {
            switch stateStr.lowercased() {
            case "playing":
                playbackState = .playing
            case "paused":
                playbackState = .paused
            case "stopped":
                playbackState = .stopped
            default:
                break
            }
        }

        if let pos = info["Playback Position"] as? Double, !isSeeking {
            playerPosition = max(0, pos)
        }

        // Immediately refresh full metadata (including artwork URL & volume)
        refreshNow()
    }

    // MARK: - Polling

    private func checkSpotifyRunning() -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: Self.spotifyBundleID).isEmpty
    }

    private func clearStateBecauseNotRunning() {
        isSpotifyRunning = false
        playbackState = .stopped
        currentTrack = nil
        playerPosition = 0
        isShuffling = false
        shufflingEnabled = false
        isRepeating = false
        repeatingEnabled = false
        artworkImage = nil
        lastArtworkURL = ""
        accentNSColor = NSColor(srgbRed: 0.11, green: 0.73, blue: 0.33, alpha: 1.0)
        accentColor = Color(red: 0.11, green: 0.73, blue: 0.33)
        permissionDenied = false
    }

    func refreshNow(force: Bool = false) {
        let running = checkSpotifyRunning()
        if !running {
            if isSpotifyRunning || currentTrack != nil {
                clearStateBecauseNotRunning()
            }
            return
        }

        isSpotifyRunning = true
        if !force && Date() < pendingMutationUntil {
            return
        }
        guard !isPolling else { return }
        isPolling = true
        let generation = mutationGeneration

        Task {
            defer { isPolling = false }
            let result = await runAppleScript(Self.fetchStateScript)
            // Discard stale poll results if the user mutated state while this poll was in flight
            guard generation == mutationGeneration else { return }
            switch result {
            case .success(let output):
                permissionDenied = false
                parsePollOutput(output)
            case .failure(let error):
                if error.isPermissionDenied {
                    permissionDenied = true
                }
            }
        }
    }

    private func parsePollOutput(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let parts = trimmed.components(separatedBy: "\u{1F}")
        guard parts.count >= 2 else { return }

        let stateStr = parts[0].lowercased()
        switch stateStr {
        case "playing":
            playbackState = .playing
        case "paused":
            playbackState = .paused
        case "stopped":
            playbackState = .stopped
        default:
            playbackState = .unknown
        }

        if parts.count >= 9 {
            let pos = parseLocaleDouble(parts[1])
            let vol = parseLocaleDouble(parts[2])
            let trackID = parts[3]
            let name = parts[4]
            let artist = parts[5]
            let album = parts[6]
            let artworkURL = parts[7]
            let durationMs = parseLocaleDouble(parts[8])
            let spotifyURL = parts.count >= 10 ? parts[9] : trackID
            if parts.count >= 14 {
                isShuffling = parts[10].lowercased() == "true"
                shufflingEnabled = parts[11].lowercased() != "false"
                isRepeating = parts[12].lowercased() == "true"
                repeatingEnabled = parts[13].lowercased() != "false"
            }

            if !isSeeking {
                playerPosition = max(0, pos)
            }
            if !isAdjustingVolume {
                volume = min(100, max(0, vol))
            }

            if name.isEmpty && artist.isEmpty {
                currentTrack = nil
                artworkImage = nil
                lastArtworkURL = ""
            } else {
                let track = SpotifyTrack(
                    id: trackID,
                    name: name,
                    artist: artist,
                    album: album,
                    artworkURL: artworkURL,
                    spotifyURL: spotifyURL,
                    duration: max(0, durationMs / 1000.0)
                )
                if currentTrack != track {
                    currentTrack = track
                }
                loadArtworkIfNeeded(urlString: artworkURL)
            }
        }
    }

    private func parseLocaleDouble(_ text: String) -> Double {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        return Double(normalized) ?? 0
    }

    // MARK: - Artwork

    private func loadArtworkIfNeeded(urlString: String) {
        let cleaned = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned != lastArtworkURL else { return }
        lastArtworkURL = cleaned
        artworkTask?.cancel()

        guard !cleaned.isEmpty, let url = URL(string: cleaned) else {
            artworkImage = nil
            accentNSColor = NSColor(srgbRed: 0.11, green: 0.73, blue: 0.33, alpha: 1.0)
            accentColor = Color(red: 0.11, green: 0.73, blue: 0.33)
            return
        }

        if let cached = artworkCache.object(forKey: cleaned as NSString) {
            artworkImage = cached
            let nsColor = cached.dominantAccentNSColor()
            accentNSColor = nsColor
            accentColor = Color(nsColor: nsColor)
            return
        }

        artworkTask = Task {
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                guard !Task.isCancelled else { return }
                if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    return
                }
                if let image = NSImage(data: data) {
                    artworkCache.setObject(image, forKey: cleaned as NSString)
                    artworkImage = image
                    let nsColor = image.dominantAccentNSColor()
                    accentNSColor = nsColor
                    accentColor = Color(nsColor: nsColor)
                }
            } catch {
                // Keep previous/placeholder artwork on transient network errors
            }
        }
    }

    // MARK: - Playback Actions

    func togglePlayPause() {
        guard checkSpotifyRunning() else {
            openSpotify()
            return
        }
        playbackState = (playbackState == .playing) ? .paused : .playing
        sendCommand(#"tell application "Spotify" to playpause"#)
    }

    func nextTrack() {
        guard checkSpotifyRunning() else { return }
        sendCommand(#"tell application "Spotify" to next track"#)
    }

    func previousTrack() {
        guard checkSpotifyRunning() else { return }
        // If past 4 seconds, Spotify's previous track restarts the track; double tap goes back
        sendCommand(#"tell application "Spotify" to previous track"#)
    }

    func toggleShuffle() {
        guard checkSpotifyRunning(), shufflingEnabled else { return }
        let target = !isShuffling
        isShuffling = target
        sendCommand(#"tell application "Spotify" to set shuffling to \#(target ? "true" : "false")"#)
    }

    func toggleRepeat() {
        guard checkSpotifyRunning(), repeatingEnabled else { return }
        let target = !isRepeating
        isRepeating = target
        sendCommand(#"tell application "Spotify" to set repeating to \#(target ? "true" : "false")"#)
    }

    func seek(to seconds: Double) {
        guard checkSpotifyRunning() else { return }
        let clamped = max(0, min(seconds, currentTrack?.duration ?? seconds))
        playerPosition = clamped
        let formatted = String(format: "%.2f", clamped)
        sendCommand(#"tell application "Spotify" to set player position to \#(formatted)"#)
    }

    func setSpotifyVolume(_ newVolume: Double) {
        guard checkSpotifyRunning() else { return }
        let clamped = Int(min(100, max(0, newVolume.rounded())))
        volume = Double(clamped)
        sendCommand(#"tell application "Spotify" to set sound volume to \#(clamped)"#)
    }

    func openSpotify() {
        if let spotifyURLStr = currentTrack?.spotifyURL,
           !spotifyURLStr.isEmpty,
           let url = URL(string: spotifyURLStr),
           checkSpotifyRunning() {
            NSWorkspace.shared.open(url)
            return
        }
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.spotifyBundleID) {
            let config = NSWorkspace.OpenConfiguration()
            NSWorkspace.shared.openApplication(at: appURL, configuration: config)
        }
    }

    func copyTrackLink() {
        guard let url = currentTrack?.webURL else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
        copiedLinkFeedback = true
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            copiedLinkFeedback = false
        }
    }

    func openAutomationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(url)
        }
    }

    private func sendCommand(_ script: String) {
        mutationGeneration &+= 1
        let expectedGeneration = mutationGeneration
        pendingMutationUntil = Date().addingTimeInterval(0.6)

        Task {
            let result = await runAppleScript(script)
            if case .failure(let error) = result, error.isPermissionDenied {
                permissionDenied = true
                return
            }
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard expectedGeneration == mutationGeneration else { return }
            pendingMutationUntil = .distantPast
            refreshNow(force: true)
        }
    }

    // MARK: - AppleScript Runner

    private enum ScriptError: Error {
        case failed(String)

        var isPermissionDenied: Bool {
            switch self {
            case .failed(let msg):
                return msg.contains("-1743") || msg.localizedCaseInsensitiveContains("not authorized")
            }
        }
    }

    private nonisolated func runAppleScript(_ source: String) async -> Result<String, ScriptError> {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                process.arguments = ["-e", source]

                let outPipe = Pipe()
                let errPipe = Pipe()
                process.standardOutput = outPipe
                process.standardError = errPipe

                do {
                    try process.run()
                    process.waitUntilExit()

                    let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                    let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                    let stdout = String(data: outData, encoding: .utf8) ?? ""
                    let stderr = String(data: errData, encoding: .utf8) ?? ""

                    if process.terminationStatus == 0 {
                        continuation.resume(returning: .success(stdout))
                    } else {
                        continuation.resume(returning: .failure(.failed(stderr)))
                    }
                } catch {
                    continuation.resume(returning: .failure(.failed(error.localizedDescription)))
                }
            }
        }
    }

    private static let fetchStateScript = """
    set sep to ASCII character 31
    tell application "Spotify"
        set pState to player state as string
        set pPos to player position as string
        set sVol to sound volume as string
        set sShuf to "false"
        set sShufEn to "true"
        set sRep to "false"
        set sRepEn to "true"
        try
            set sShuf to shuffling as string
            set sShufEn to shuffling enabled as string
            set sRep to repeating as string
            set sRepEn to repeating enabled as string
        end try
        try
            set tId to id of current track as string
            set tName to name of current track as string
            set tArtist to artist of current track as string
            set tAlbum to album of current track as string
            set tArt to artwork url of current track as string
            set tDur to duration of current track as string
            set tUrl to spotify url of current track as string
            return pState & sep & pPos & sep & sVol & sep & tId & sep & tName & sep & tArtist & sep & tAlbum & sep & tArt & sep & tDur & sep & tUrl & sep & sShuf & sep & sShufEn & sep & sRep & sep & sRepEn
        on error
            return pState & sep & pPos & sep & sVol & sep & "" & sep & "" & sep & "" & sep & "" & sep & "" & sep & "0" & sep & "" & sep & sShuf & sep & sShufEn & sep & sRep & sep & sRepEn
        end try
    end tell
    """
}
