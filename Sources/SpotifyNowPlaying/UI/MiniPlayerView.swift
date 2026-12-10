import AppKit
import SwiftUI

private struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> WindowDragNSView {
        let view = WindowDragNSView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.001).cgColor
        return view
    }

    func updateNSView(_ nsView: WindowDragNSView, context: Context) {}
}

private final class WindowDragNSView: NSView {
    override var mouseDownCanMoveWindow: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }
}

struct MiniPlayerView: View {
    @ObservedObject var controller: SpotifyController
    @ObservedObject var hoverState: MiniPlayerHoverState
    var onClose: () -> Void

    private var theme: AppTheme { controller.theme }
    private var effectiveAccent: Color { theme.effectiveAccent(albumAccent: controller.accentColor) }
    private var activeControlColor: Color { theme.activeControlColor }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ThemeBackgroundSurface(
                theme: theme,
                albumAccent: controller.accentColor,
                hasTrack: controller.currentTrack != nil,
                style: .miniPlayer
            )

            // Native drag handle covering the card background and non-interactive text areas
            WindowDragArea()

            HStack(spacing: 11) {
                // Album Art + playing badge
                ZStack(alignment: .bottomTrailing) {
                    ArtworkView(
                        image: controller.artworkImage,
                        size: 56,
                        cornerRadius: theme.miniPlayerArtworkCornerRadius,
                        accentColor: effectiveAccent,
                        onTap: { controller.openSpotify() }
                    )

                    AnimatedEqualizer(
                        isPlaying: controller.isSpotifyRunning && controller.isPlaying,
                        color: activeControlColor,
                        barWidth: 2,
                        maxHeight: 9
                    )
                    .padding(4)
                    .background(.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .padding(3)
                    .opacity(controller.isSpotifyRunning && controller.isPlaying ? 1 : 0)
                    .animation(.easeInOut(duration: 0.18), value: controller.isPlaying)
                    .allowsHitTesting(false)
                }

                // Track info + slim scrubber
                VStack(alignment: .leading, spacing: 2) {
                    if controller.permissionDenied {
                        Text("Allow Spotify access")
                            .font(.system(size: 12.5, weight: .semibold))
                            .lineLimit(1)
                            .allowsHitTesting(false)
                        Button("Open Settings") {
                            controller.openAutomationSettings()
                        }
                        .buttonStyle(.link)
                        .font(.system(size: 11))
                    } else if let track = controller.currentTrack, controller.isSpotifyRunning {
                        Text(track.name)
                            .font(.system(size: 12.5, weight: .semibold))
                            .lineLimit(1)
                            .foregroundStyle(.primary)
                            .allowsHitTesting(false)

                        Text(track.artist)
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                            .foregroundStyle(.secondary)
                            .allowsHitTesting(false)

                        InteractiveProgressBar(
                            position: $controller.playerPosition,
                            duration: track.duration,
                            accentColor: effectiveAccent,
                            height: 3,
                            onSeekStart: { controller.isSeeking = true },
                            onSeekEnd: { target in
                                controller.isSeeking = false
                                controller.seek(to: target)
                            }
                        )
                        .padding(.top, 2)
                    } else {
                        Text(controller.isSpotifyRunning ? "Nothing playing" : "Spotify offline")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            .allowsHitTesting(false)
                        Text("Click play to open Spotify")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Compact playback controls
                HStack(spacing: 2) {
                    ControlIconButton(
                        systemName: "shuffle",
                        iconSize: 10.5,
                        buttonSize: 24,
                        isActive: controller.isShuffling,
                        activeColor: activeControlColor,
                        isDisabled: !controller.shufflingEnabled || !controller.isSpotifyRunning,
                        helpText: controller.isShuffling ? "Disable Shuffle" : "Enable Shuffle",
                        action: { controller.toggleShuffle() }
                    )
                    ControlIconButton(
                        systemName: "backward.fill",
                        iconSize: 11,
                        buttonSize: 24,
                        helpText: "Previous",
                        action: { controller.previousTrack() }
                    )
                    ControlIconButton(
                        systemName: controller.isPlaying ? "pause.fill" : "play.fill",
                        iconSize: 12,
                        buttonSize: 28,
                        prominent: true,
                        helpText: controller.isPlaying ? "Pause" : "Play",
                        action: { controller.togglePlayPause() }
                    )
                    ControlIconButton(
                        systemName: "forward.fill",
                        iconSize: 11,
                        buttonSize: 24,
                        helpText: "Next",
                        action: { controller.nextTrack() }
                    )
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, theme == .christmas ? 15 : 12)
            .padding(.bottom, theme == .christmas ? 9 : 12)

            // Hover close button
            if hoverState.isHovered {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 17, height: 17)
                        .background(.ultraThickMaterial, in: Circle())
                        .overlay(Circle().strokeBorder(.primary.opacity(0.15), lineWidth: 0.5))
                }
                .buttonStyle(.plain)
                .padding(7)
                .help("Hide mini-player")
                .transition(.opacity.animation(.easeInOut(duration: 0.14)))
            }
        }
        .frame(width: 344, height: 80)
        .overlay(
            ThemeBorderOverlay(theme: theme, albumAccent: controller.accentColor)
        )
    }
}
