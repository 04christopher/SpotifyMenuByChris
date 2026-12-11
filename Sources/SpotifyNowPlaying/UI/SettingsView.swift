import AppKit
import SwiftUI

struct SettingsView: View {
    @ObservedObject var controller: SpotifyController

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.08, green: 0.45, blue: 0.22),
                                        Color(red: 0.13, green: 0.80, blue: 0.37)
                                    ],
                                    startPoint: .bottomLeading,
                                    endPoint: .topTrailing
                                )
                            )
                            .frame(width: 34, height: 34)
                        Image(systemName: "music.note")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 1) {
                        Text("Spotify Menu By Chris")
                            .font(.system(size: 15, weight: .semibold))
                        Text("Customize appearance, menu bar, and mini-player")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                // Theme Gallery
                VStack(alignment: .leading, spacing: 10) {
                    Text("Appearance & Themes")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(AppTheme.allCases) { theme in
                            ThemePreviewCard(
                                theme: theme,
                                isSelected: controller.theme == theme,
                                albumAccent: controller.accentColor
                            ) {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    controller.theme = theme
                                }
                            }
                        }
                    }
                }

                Divider().opacity(0.6)

                // Menu Bar Section
                VStack(alignment: .leading, spacing: 10) {
                    Text("Menu Bar")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)

                    VStack(spacing: 0) {
                        // Style picker
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Layout")
                                    .font(.system(size: 12.5, weight: .medium))
                                Text("Choose 2-line stacked, single line, track only, or icon only")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 12)
                            Picker("", selection: $controller.menuBarStyle) {
                                ForEach(MenuBarStyle.allCases) { style in
                                    Text(style.displayName).tag(style)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 214)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)

                        if controller.menuBarStyle.showsText {
                            Divider().padding(.leading, 12).opacity(0.5)

                            // Max Width slider
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Max width")
                                        .font(.system(size: 12.5, weight: .medium))
                                    Text("Limit menu bar text width before truncating")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                HStack(spacing: 8) {
                                    Slider(value: $controller.menuBarMaxWidth, in: 100...320, step: 5)
                                        .controlSize(.small)
                                        .frame(width: 120)
                                    Text("\(Int(controller.menuBarMaxWidth)) pt")
                                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                                        .foregroundStyle(.secondary)
                                        .frame(width: 42, alignment: .trailing)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)

                            Divider().padding(.leading, 12).opacity(0.5)

                            settingsToggleRow(
                                title: "Show icon",
                                subtitle: "Display the music / pause icon beside track text",
                                isOn: $controller.showMenuBarIcon
                            )

                            Divider().padding(.leading, 12).opacity(0.5)

                            settingsToggleRow(
                                title: "Hide text when paused",
                                subtitle: "Collapse to the pause icon while playback is paused",
                                isOn: $controller.hideMenuBarTextWhenPaused
                            )
                        }
                    }
                    .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
                    )
                }

                Divider().opacity(0.6)

                // Mini-Player & General Section
                VStack(alignment: .leading, spacing: 10) {
                    Text("Mini-Player & General")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)

                    VStack(spacing: 0) {
                        settingsToggleRow(
                            title: "Floating mini-player",
                            subtitle: "Show the draggable always-on-top desktop widget",
                            isOn: $controller.isMiniPlayerVisible
                        )

                        Divider().padding(.leading, 12).opacity(0.5)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Mini-player size")
                                    .font(.system(size: 12.5, weight: .medium))
                                Text("Compact, medium, or large (includes album title)")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 12)
                            Picker("", selection: $controller.miniPlayerSize) {
                                ForEach(MiniPlayerSize.allCases) { size in
                                    Text(size.displayName).tag(size)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 196)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)

                        Divider().padding(.leading, 12).opacity(0.5)

                        settingsToggleRow(
                            title: "Open & close with Spotify",
                            subtitle: "Automatically launch and quit alongside Spotify",
                            isOn: $controller.syncWithSpotify
                        )
                    }
                    .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
                    )
                }
            }
            .padding(20)
        }
        .frame(minWidth: 500, idealWidth: 500, minHeight: 420, idealHeight: 620)
    }

    private func settingsToggleRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }
}

private struct ThemePreviewCard: View {
    let theme: AppTheme
    let isSelected: Bool
    let albumAccent: Color
    let onSelect: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 7) {
                ZStack(alignment: .topTrailing) {
                    previewCanvas
                        .frame(height: 62)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(previewBorder, lineWidth: 0.85)
                        )

                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white, Color.accentColor)
                            .padding(5)
                    }
                }

                HStack(spacing: 4) {
                    Text(theme.displayName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                    if theme == .christmas {
                        Text("NEW")
                            .font(.system(size: 8.5, weight: .bold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .foregroundStyle(.white)
                            .background(Color(red: 0.90, green: 0.26, blue: 0.38), in: Capsule())
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 2)
            }
            .padding(7)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.11) : (isHovered ? .primary.opacity(0.05) : .clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(
                        isSelected ? Color.accentColor : .primary.opacity(isHovered ? 0.16 : 0.08),
                        lineWidth: isSelected ? 1.6 : 0.8
                    )
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.12)) {
                isHovered = hovering
            }
        }
    }

    @ViewBuilder
    private var previewCanvas: some View {
        ZStack {
            if theme == .liquidGlass || theme == .clearGlass {
                LinearGradient(
                    colors: [
                        Color(red: 0.24, green: 0.45, blue: 0.88),
                        Color(red: 0.56, green: 0.34, blue: 0.84),
                        Color(red: 0.90, green: 0.48, blue: 0.46)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }

            switch theme {
            case .liquidGlass:
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.ultraThinMaterial)
                LinearGradient(
                    colors: [.white.opacity(0.28), .clear],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .clearGlass:
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.white.opacity(0.14))
                LinearGradient(
                    colors: [.white.opacity(0.32), .clear, .white.opacity(0.10)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .albumGlow:
                LinearGradient(
                    colors: [albumAccent.opacity(0.85), Color(red: 0.18, green: 0.20, blue: 0.34)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .obsidian:
                LinearGradient(
                    colors: [Color(white: 0.14), Color(white: 0.05)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .spotifyDark:
                LinearGradient(
                    colors: [Color(red: 0.08, green: 0.24, blue: 0.14), Color(white: 0.08)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .christmas:
                ChristmasBackgroundView(cornerRadius: 10)
                ChristmasDecorOverlay(flakeCount: 14, bulbCount: 7, cornerRadius: 10, compact: true)
            }

            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(mockArtworkFill)
                    .frame(width: 26, height: 26)
                    .overlay(
                        Image(systemName: theme == .christmas ? "snowflake" : "music.note")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white.opacity(0.9))
                    )

                VStack(alignment: .leading, spacing: 3.5) {
                    Capsule()
                        .fill(mockTextPrimary)
                        .frame(width: 52, height: 4.5)
                    Capsule()
                        .fill(mockTextSecondary)
                        .frame(width: 34, height: 3.5)
                    Capsule()
                        .fill(mockProgressColor)
                        .frame(width: 46, height: 2.5)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.top, theme == .christmas ? 8 : 0)
        }
    }

    private var mockArtworkFill: LinearGradient {
        switch theme {
        case .christmas:
            return LinearGradient(
                colors: [Color(red: 0.95, green: 0.38, blue: 0.50), Color(red: 0.98, green: 0.68, blue: 0.78)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .spotifyDark:
            return LinearGradient(colors: [Color(red: 0.11, green: 0.84, blue: 0.38), Color(red: 0.06, green: 0.44, blue: 0.20)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .obsidian:
            return LinearGradient(colors: [Color(white: 0.34), Color(white: 0.18)], startPoint: .topLeading, endPoint: .bottomTrailing)
        default:
            return LinearGradient(colors: [albumAccent, albumAccent.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    private var mockTextPrimary: Color {
        theme == .christmas ? Color(red: 0.24, green: 0.18, blue: 0.24).opacity(0.85) : .white.opacity(0.92)
    }

    private var mockTextSecondary: Color {
        theme == .christmas ? Color(red: 0.36, green: 0.28, blue: 0.36).opacity(0.55) : .white.opacity(0.55)
    }

    private var mockProgressColor: Color {
        switch theme {
        case .christmas: return Color(red: 0.90, green: 0.26, blue: 0.38)
        case .spotifyDark: return Color(red: 0.11, green: 0.84, blue: 0.38)
        default: return .white.opacity(0.75)
        }
    }

    private var previewBorder: Color {
        switch theme {
        case .christmas: return Color(red: 1.0, green: 0.72, blue: 0.80).opacity(0.65)
        case .spotifyDark: return Color(red: 0.11, green: 0.84, blue: 0.38).opacity(0.4)
        default: return .white.opacity(0.28)
        }
    }
}
