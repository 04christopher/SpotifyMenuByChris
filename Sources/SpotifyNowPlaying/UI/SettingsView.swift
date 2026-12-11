import AppKit
import Carbon.HIToolbox
import SwiftUI

struct SettingsView: View {
    @ObservedObject var controller: SpotifyController
    @ObservedObject var updateChecker: UpdateChecker
    @ObservedObject var hotkeyManager: GlobalHotkeyManager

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
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Layout")
                                    .font(.system(size: 12.5, weight: .medium))
                                Text("Choose 1-line, 2-line stacked, track only, or icon only")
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

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Toggle mini-player shortcut")
                                    .font(.system(size: 12.5, weight: .medium))
                                Text("Optional global hotkey (works from any app)")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 12)
                            HotkeyRecorderView(hotkeyManager: hotkeyManager)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)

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

                Divider().opacity(0.6)

                // Updates Section
                VStack(alignment: .leading, spacing: 10) {
                    Text("Updates")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Version \(updateChecker.currentVersion)")
                                .font(.system(size: 12.5, weight: .medium))
                            Text(updateStatusText)
                                .font(.system(size: 11))
                                .foregroundStyle(updateStatusColor)
                        }

                        Spacer()

                        if let version = updateChecker.availableVersion {
                            Button("Download \(version)") {
                                updateChecker.openDownloadPage()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }

                        Button {
                            updateChecker.checkForUpdates(userInitiated: true)
                        } label: {
                            if case .checking = updateChecker.status {
                                ProgressView()
                                    .controlSize(.small)
                                    .frame(width: 96)
                            } else {
                                Text("Check for Updates")
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(updateChecker.status == .checking)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
                    )
                }
            }
            .padding(20)
        }
        .frame(minWidth: 500, idealWidth: 510, minHeight: 420, idealHeight: 640)
    }

    private var updateStatusText: String {
        switch updateChecker.status {
        case .idle:
            return "Quietly checks GitHub Releases on launch"
        case .checking:
            return "Checking GitHub Releases…"
        case .upToDate(let current):
            return "You're up to date (v\(current))"
        case .updateAvailable(let version, _):
            return "New release available: \(version)"
        case .failed(let message):
            return message
        }
    }

    private var updateStatusColor: Color {
        switch updateChecker.status {
        case .updateAvailable:
            return .accentColor
        case .failed:
            return .orange
        default:
            return .secondary
        }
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

private struct HotkeyRecorderView: View {
    @ObservedObject var hotkeyManager: GlobalHotkeyManager
    @State private var isRecording: Bool = false
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 6) {
            Button {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            } label: {
                Text(buttonLabel)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(isRecording ? Color.accentColor : (hotkeyManager.shortcut == nil ? .secondary : .primary))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .frame(minWidth: 104)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(isRecording ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.07))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(
                                isRecording ? Color.accentColor : Color.primary.opacity(0.12),
                                lineWidth: isRecording ? 1.2 : 0.75
                            )
                    )
            }
            .buttonStyle(.plain)
            .help(isRecording ? "Press a key combo (or Esc to cancel)" : "Click to set a global shortcut")

            if hotkeyManager.shortcut != nil && !isRecording {
                Button {
                    hotkeyManager.shortcut = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Clear shortcut")
            }
        }
        .onDisappear {
            stopRecording()
        }
    }

    private var buttonLabel: String {
        if isRecording {
            return "Press keys…"
        }
        return hotkeyManager.shortcut?.displayString ?? "Record Shortcut"
    }

    private func startRecording() {
        isRecording = true
        hotkeyManager.setPaused(true)

        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Escape cancels recording
            if event.keyCode == UInt16(kVK_Escape) {
                stopRecording()
                return nil
            }

            let keyCode = UInt32(event.keyCode)
            let carbonMods = GlobalShortcut.carbonModifiers(from: event.modifierFlags)
            let isFunctionKey = (Int(keyCode) == kVK_F1 || Int(keyCode) == kVK_F2 || Int(keyCode) == kVK_F3
                || Int(keyCode) == kVK_F4 || Int(keyCode) == kVK_F5 || Int(keyCode) == kVK_F6
                || Int(keyCode) == kVK_F7 || Int(keyCode) == kVK_F8 || Int(keyCode) == kVK_F9
                || Int(keyCode) == kVK_F10 || Int(keyCode) == kVK_F11 || Int(keyCode) == kVK_F12)

            // Require at least one modifier (Cmd/Opt/Ctrl/Shift) unless it's a function key
            guard carbonMods != 0 || isFunctionKey else {
                NSSound.beep()
                return nil
            }

            hotkeyManager.shortcut = GlobalShortcut(keyCode: keyCode, carbonModifiers: carbonMods)
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        hotkeyManager.setPaused(false)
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
