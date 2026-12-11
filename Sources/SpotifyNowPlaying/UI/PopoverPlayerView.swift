import AppKit
import SwiftUI

struct PopoverPlayerView: View {
    @ObservedObject var controller: SpotifyController
    @ObservedObject var updateChecker: UpdateChecker
    @ObservedObject var visibilityState: PanelVisibilityState
    var onOpenSettings: () -> Void
    var onQuit: () -> Void

    private var theme: AppTheme { controller.theme }
    private var effectiveAccent: Color { theme.effectiveAccent(albumAccent: controller.accentColor) }
    private var activeControlColor: Color { theme.activeControlColor }

    var body: some View {
        ZStack(alignment: .top) {
            ThemeBackgroundSurface(
                theme: theme,
                albumAccent: controller.accentColor,
                hasTrack: controller.isSpotifyRunning && controller.currentTrack != nil,
                style: .dropdown,
                isAnimated: visibilityState.isVisible
            )
            .ignoresSafeArea()

            VStack(spacing: 14) {
                headerRow
                    .frame(height: 24)
                    .padding(.top, theme == .christmas ? 8 : 0)

                if controller.permissionDenied {
                    permissionDeniedView
                } else if !controller.isSpotifyRunning {
                    offlineView(
                        icon: "music.note.house",
                        title: "Spotify isn't running",
                        subtitle: "Open Spotify to see what's playing and control playback."
                    )
                } else if let track = controller.currentTrack {
                    nowPlayingBody(track: track)
                } else {
                    offlineView(
                        icon: "music.note",
                        title: "Nothing playing right now",
                        subtitle: "Start a track in Spotify and it will appear here."
                    )
                }

                Divider()
                    .opacity(0.5)

                footerRow
            }
            .padding(16)
        }
        .frame(width: 320)
        .clipShape(RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous))
        .overlay(
            ThemeBorderOverlay(theme: theme, albumAccent: controller.accentColor)
        )
    }

    // MARK: - Header

    private var headerRow: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                ZStack {
                    if controller.isSpotifyRunning && controller.isPlaying {
                        AnimatedEqualizer(
                            isPlaying: visibilityState.isVisible,
                            color: Color(red: 0.11, green: 0.84, blue: 0.38),
                            barWidth: 2.2,
                            maxHeight: 10
                        )
                    } else if controller.isSpotifyRunning && controller.currentTrack != nil {
                        Circle()
                            .fill(.orange.opacity(0.85))
                            .frame(width: 6, height: 6)
                    } else {
                        Circle()
                            .fill(.secondary.opacity(0.45))
                            .frame(width: 6, height: 6)
                    }
                }
                .frame(width: 12, height: 12)

                Text(statusLabelText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(height: 14, alignment: .leading)
            }

            Spacer()

            if controller.currentTrack != nil {
                Button {
                    controller.copyTrackLink()
                } label: {
                    Image(systemName: controller.copiedLinkFeedback ? "checkmark" : "link")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(controller.copiedLinkFeedback ? Color(red: 0.11, green: 0.84, blue: 0.38) : .secondary)
                        .frame(width: 24, height: 24)
                        .background(.primary.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)
                .help(controller.copiedLinkFeedback ? "Copied Spotify link!" : "Copy Spotify link")
            }

            Button {
                controller.isMiniPlayerVisible.toggle()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: controller.isMiniPlayerVisible ? "pip.fill" : "pip")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Mini")
                        .font(.system(size: 11, weight: .medium))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .foregroundStyle(controller.isMiniPlayerVisible ? .white : .secondary)
                .background(
                    controller.isMiniPlayerVisible
                        ? AnyShapeStyle(Color(red: 0.11, green: 0.73, blue: 0.33))
                        : AnyShapeStyle(.primary.opacity(0.07)),
                    in: Capsule()
                )
            }
            .buttonStyle(.plain)
            .help(controller.isMiniPlayerVisible ? "Hide floating mini-player" : "Show floating mini-player")
        }
    }

    private var statusLabelText: String {
        if controller.isSpotifyRunning && controller.isPlaying {
            return "Playing on Spotify"
        } else if controller.isSpotifyRunning && controller.currentTrack != nil {
            return "Paused"
        } else {
            return "Spotify"
        }
    }

    // MARK: - Now Playing Body

    private func nowPlayingBody(track: SpotifyTrack) -> some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                ArtworkView(
                    image: controller.artworkImage,
                    size: 76,
                    cornerRadius: 12,
                    accentColor: effectiveAccent,
                    onTap: { controller.openSpotify() }
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(track.name)
                        .font(.system(size: 14.5, weight: .semibold))
                        .lineLimit(2)
                        .foregroundStyle(.primary)

                    Text(track.artist)
                        .font(.system(size: 12.5, weight: .medium))
                        .lineLimit(1)
                        .foregroundStyle(.secondary)

                    if !track.album.isEmpty {
                        Text(track.album)
                            .font(.system(size: 11))
                            .lineLimit(1)
                            .foregroundStyle(.tertiary)
                            .padding(.top, 1)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 76, maxHeight: 76, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture {
                    controller.openSpotify()
                }
            }
            .frame(height: 76)

            // Progress bar + timestamps
            VStack(spacing: 2) {
                InteractiveProgressBar(
                    position: $controller.playerPosition,
                    duration: track.duration,
                    accentColor: effectiveAccent,
                    height: 4,
                    onSeekStart: { controller.isSeeking = true },
                    onSeekEnd: { target in
                        controller.isSeeking = false
                        controller.seek(to: target)
                    }
                )

                HStack {
                    Text(formatPlaybackTime(controller.playerPosition))
                    Spacer()
                    Text(formatPlaybackTime(track.duration))
                }
                .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                .foregroundStyle(.tertiary)
                .frame(height: 14)
            }

            // Playback Controls
            HStack(spacing: 14) {
                ControlIconButton(
                    systemName: "shuffle",
                    iconSize: 13,
                    buttonSize: 30,
                    isActive: controller.isShuffling,
                    activeColor: activeControlColor,
                    isDisabled: !controller.shufflingEnabled,
                    helpText: controller.isShuffling ? "Disable Shuffle" : "Enable Shuffle",
                    action: { controller.toggleShuffle() }
                )

                ControlIconButton(
                    systemName: "backward.fill",
                    iconSize: 15,
                    buttonSize: 34,
                    helpText: "Previous track",
                    action: { controller.previousTrack() }
                )

                ControlIconButton(
                    systemName: controller.isPlaying ? "pause.fill" : "play.fill",
                    iconSize: 17,
                    buttonSize: 42,
                    prominent: true,
                    helpText: controller.isPlaying ? "Pause" : "Play",
                    action: { controller.togglePlayPause() }
                )

                ControlIconButton(
                    systemName: "forward.fill",
                    iconSize: 15,
                    buttonSize: 34,
                    helpText: "Next track",
                    action: { controller.nextTrack() }
                )

                ControlIconButton(
                    systemName: "repeat",
                    iconSize: 13,
                    buttonSize: 30,
                    isActive: controller.isRepeating,
                    activeColor: activeControlColor,
                    isDisabled: !controller.repeatingEnabled,
                    helpText: controller.isRepeating ? "Disable Repeat" : "Enable Repeat",
                    action: { controller.toggleRepeat() }
                )
            }

            // Volume Control
            HStack(spacing: 8) {
                Button {
                    controller.setSpotifyVolume(controller.volume > 0 ? 0 : 60)
                } label: {
                    Image(systemName: volumeIconName)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 16)
                }
                .buttonStyle(.plain)
                .help(controller.volume > 0 ? "Mute Spotify" : "Unmute Spotify")

                Slider(
                    value: $controller.volume,
                    in: 0...100,
                    onEditingChanged: { editing in
                        controller.isAdjustingVolume = editing
                        if !editing {
                            controller.setSpotifyVolume(controller.volume)
                        }
                    }
                )
                .controlSize(.small)
                .tint(effectiveAccent)

                Image(systemName: "speaker.wave.3.fill")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
            .padding(.top, 2)
        }
    }

    private var volumeIconName: String {
        if controller.volume <= 0.5 {
            return "speaker.slash.fill"
        } else if controller.volume < 45 {
            return "speaker.wave.1.fill"
        } else {
            return "speaker.wave.2.fill"
        }
    }

    // MARK: - Empty / Permission States

    private func offlineView(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(.secondary)
                .padding(.top, 6)

            VStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            Button {
                controller.openSpotify()
            } label: {
                Text("Open Spotify")
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .foregroundStyle(.white)
                    .background(Color(red: 0.11, green: 0.73, blue: 0.33), in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.bottom, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
    }

    private var permissionDeniedView: some View {
        VStack(spacing: 10) {
            Image(systemName: "lock.shield")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(.orange)
                .padding(.top, 4)

            VStack(spacing: 4) {
                Text("Automation Permission Needed")
                    .font(.system(size: 13.5, weight: .semibold))
                Text("Allow Spotify Menu by Chris to control Spotify under System Settings → Privacy & Security → Automation.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 8) {
                Button("Open Settings") {
                    controller.openAutomationSettings()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button("Retry") {
                    controller.refreshNow()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.bottom, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    // MARK: - Footer

    private var footerRow: some View {
        HStack(alignment: .center, spacing: 6) {
            Button {
                onOpenSettings()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 11, weight: .medium))
                    Text("Settings…")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Open Themes & Settings")

            if let version = updateChecker.availableVersion {
                Button {
                    updateChecker.openDownloadPage()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(version)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.accentColor, in: Capsule())
                }
                .buttonStyle(.plain)
                .help("Download update \(version)")
            }

            Spacer()

            Button("Quit") {
                onQuit()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
    }
}
