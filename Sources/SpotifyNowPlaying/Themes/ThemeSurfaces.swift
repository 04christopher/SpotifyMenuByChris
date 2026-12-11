import SwiftUI

enum ThemeSurfaceStyle {
    case miniPlayer
    case dropdown
}

/// Shared background wash & optional animated decorations for any AppTheme.
struct ThemeBackgroundSurface: View {
    let theme: AppTheme
    let albumAccent: Color
    let hasTrack: Bool
    let style: ThemeSurfaceStyle
    var christmasBulbCount: Int = 11
    var isAnimated: Bool = true

    private var radius: CGFloat { theme.cornerRadius }
    private var isCompact: Bool { style == .miniPlayer }

    var body: some View {
        ZStack {
            baseLayer
            if theme == .christmas {
                ChristmasDecorOverlay(
                    flakeCount: isCompact ? 14 : 18,
                    bulbCount: christmasBulbCount,
                    cornerRadius: radius,
                    compact: isCompact,
                    isAnimated: isAnimated
                )
                .equatable()
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private var baseLayer: some View {
        switch theme {
        case .liquidGlass:
            if isCompact {
                LinearGradient(
                    colors: [
                        .white.opacity(0.10),
                        .clear,
                        albumAccent.opacity(hasTrack ? 0.08 : 0.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            } else {
                RadialGradient(
                    colors: [albumAccent.opacity(hasTrack ? 0.14 : 0.04), .clear],
                    center: .topLeading,
                    startRadius: 8,
                    endRadius: 240
                )
                .animation(.easeInOut(duration: 0.45), value: albumAccent)
            }

        case .clearGlass:
            if isCompact {
                LinearGradient(
                    colors: [.white.opacity(0.08), .clear],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            } else {
                Color.clear
            }

        case .albumGlow:
            if isCompact {
                LinearGradient(
                    colors: [
                        albumAccent.opacity(hasTrack ? 0.30 : 0.12),
                        albumAccent.opacity(0.06)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                .animation(.easeInOut(duration: 0.45), value: albumAccent)
            } else {
                RadialGradient(
                    colors: [albumAccent.opacity(hasTrack ? 0.34 : 0.10), .clear],
                    center: .topLeading,
                    startRadius: 10,
                    endRadius: 300
                )
                .animation(.easeInOut(duration: 0.45), value: albumAccent)
            }

        case .obsidian:
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Color(white: isCompact ? 0.06 : 0.07, opacity: isCompact ? 0.55 : 0.72))

        case .spotifyDark:
            LinearGradient(
                colors: [
                    Color(red: 0.11, green: 0.73, blue: 0.33).opacity(isCompact ? 0.14 : 0.18),
                    Color(white: isCompact ? 0.07 : 0.08, opacity: isCompact ? 0.62 : 0.75)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))

        case .christmas:
            ChristmasBackgroundView(cornerRadius: radius)
        }
    }
}

/// Shared specular border treatment for any AppTheme.
struct ThemeBorderOverlay: View {
    let theme: AppTheme
    let albumAccent: Color

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
        Group {
            switch theme {
            case .liquidGlass, .clearGlass:
                shape.strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.38), .white.opacity(0.10), .white.opacity(0.22)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.85
                )
            case .albumGlow:
                shape.strokeBorder(
                    LinearGradient(
                        colors: [albumAccent.opacity(0.55), .white.opacity(0.14)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
            case .obsidian:
                shape.strokeBorder(.white.opacity(0.14), lineWidth: 0.75)
            case .spotifyDark:
                shape.strokeBorder(
                    LinearGradient(
                        colors: [Color(red: 0.11, green: 0.84, blue: 0.38).opacity(0.45), .white.opacity(0.10)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.85
                )
            case .christmas:
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            .white.opacity(0.85),
                            Color(red: 1.0, green: 0.72, blue: 0.80).opacity(0.60),
                            Color(red: 0.68, green: 0.86, blue: 1.0).opacity(0.55)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
            }
        }
        .allowsHitTesting(false)
    }
}
