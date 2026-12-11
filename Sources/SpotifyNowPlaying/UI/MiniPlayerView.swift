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
    private var sizeSpec: MiniPlayerSize { controller.miniPlayerSize }
    private var effectiveAccent: Color { theme.effectiveAccent(albumAccent: controller.accentColor) }
    private var activeControlColor: Color { theme.activeControlColor }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ThemeBackgroundSurface(
                theme: theme,
                albumAccent: controller.accentColor,
                hasTrack: controller.currentTrack != nil,
                style: .miniPlayer,
                christmasBulbCount: sizeSpec.christmasBulbCount,
                isAnimated: hoverState.isVisible
            )

            // Native drag handle covering the card background and non-interactive text areas
            WindowDragArea()

            HStack(spacing: sizeSpec == .compact ? 9 : 11) {
                // Album Art + playing badge
                ZStack(alignment: .bottomTrailing) {
                    ArtworkView(
                        image: controller.artworkImage,
                        size: sizeSpec.artworkSize,
                        cornerRadius: theme.miniPlayerArtworkCornerRadius,
                        accentColor: effectiveAccent,
                        onTap: { controller.openSpotify() }
                    )

                    AnimatedEqualizer(
                        isPlaying: hoverState.isVisible && controller.isSpotifyRunning && controller.isPlaying,
                        color: activeControlColor,
                        barWidth: sizeSpec == .compact ? 1.8 : 2.0,
                        maxHeight: sizeSpec == .compact ? 8 : 9
                    )
                    .padding(sizeSpec == .compact ? 3 : 4)
                    .background(.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .padding(3)
                    .opacity(controller.isSpotifyRunning && controller.isPlaying ? 1 : 0)
                    .animation(.easeInOut(duration: 0.18), value: controller.isPlaying)
                    .allowsHitTesting(false)
                }

                // Track info + slim scrubber
                VStack(alignment: .leading, spacing: sizeSpec == .large ? 2.5 : 2) {
                    if controller.permissionDenied {
                        Text("Allow Spotify access")
                            .font(.system(size: sizeSpec.titleFontSize, weight: .semibold))
                            .lineLimit(1)
                            .allowsHitTesting(false)
                        Button("Open Settings") {
                            controller.openAutomationSettings()
                        }
                        .buttonStyle(.link)
                        .font(.system(size: sizeSpec.artistFontSize))
                    } else if let track = controller.currentTrack, controller.isSpotifyRunning {
                        Text(track.name)
                            .font(.system(size: sizeSpec.titleFontSize, weight: .semibold))
                            .lineLimit(1)
                            .foregroundStyle(.primary)
                            .allowsHitTesting(false)

                        Text(track.artist)
                            .font(.system(size: sizeSpec.artistFontSize, weight: .medium))
                            .lineLimit(1)
                            .foregroundStyle(.secondary)
                            .allowsHitTesting(false)

                        if sizeSpec.showsAlbum && !track.album.isEmpty {
                            Text(track.album)
                                .font(.system(size: 10.5))
                                .lineLimit(1)
                                .foregroundStyle(.tertiary)
                                .allowsHitTesting(false)
                        }

                        InteractiveProgressBar(
                            position: $controller.playerPosition,
                            duration: track.duration,
                            accentColor: effectiveAccent,
                            height: sizeSpec.progressBarHeight,
                            onSeekStart: { controller.isSeeking = true },
                            onSeekEnd: { target in
                                controller.isSeeking = false
                                controller.seek(to: target)
                            }
                        )
                        .padding(.top, sizeSpec == .compact ? 1 : 2)
                    } else {
                        Text(controller.isSpotifyRunning ? "Nothing playing" : "Spotify offline")
                            .font(.system(size: sizeSpec.titleFontSize, weight: .semibold))
                            .foregroundStyle(.primary)
                            .allowsHitTesting(false)
                        Text("Click play to open Spotify")
                            .font(.system(size: sizeSpec.artistFontSize))
                            .foregroundStyle(.secondary)
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Compact playback controls
                HStack(spacing: sizeSpec == .large ? 3 : 2) {
                    ControlIconButton(
                        systemName: "shuffle",
                        iconSize: sizeSpec.shuffleIconSize,
                        buttonSize: sizeSpec.controlButtonSize,
                        isActive: controller.isShuffling,
                        activeColor: activeControlColor,
                        isDisabled: !controller.shufflingEnabled || !controller.isSpotifyRunning,
                        helpText: controller.isShuffling ? "Disable Shuffle" : "Enable Shuffle",
                        action: { controller.toggleShuffle() }
                    )
                    ControlIconButton(
                        systemName: "backward.fill",
                        iconSize: sizeSpec.controlIconSize,
                        buttonSize: sizeSpec.controlButtonSize,
                        helpText: "Previous",
                        action: { controller.previousTrack() }
                    )
                    ControlIconButton(
                        systemName: controller.isPlaying ? "pause.fill" : "play.fill",
                        iconSize: sizeSpec.playIconSize,
                        buttonSize: sizeSpec.playButtonSize,
                        prominent: true,
                        helpText: controller.isPlaying ? "Pause" : "Play",
                        action: { controller.togglePlayPause() }
                    )
                    ControlIconButton(
                        systemName: "forward.fill",
                        iconSize: sizeSpec.controlIconSize,
                        buttonSize: sizeSpec.controlButtonSize,
                        helpText: "Next",
                        action: { controller.nextTrack() }
                    )
                }
            }
            .padding(.horizontal, sizeSpec.horizontalPadding)
            .padding(.top, theme == .christmas ? sizeSpec.verticalPadding + 3 : sizeSpec.verticalPadding)
            .padding(.bottom, theme == .christmas ? max(6, sizeSpec.verticalPadding - 3) : sizeSpec.verticalPadding)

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
        .frame(width: sizeSpec.panelSize.width, height: sizeSpec.panelSize.height)
        .overlay(
            ThemeBorderOverlay(theme: theme, albumAccent: controller.accentColor)
        )
    }
}
