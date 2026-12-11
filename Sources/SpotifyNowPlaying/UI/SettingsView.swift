import AppKit
import Carbon.HIToolbox
import Combine
import SwiftUI

/// Isolated view model for Settings so 0.5s playback progress ticks never trigger Settings re-layouts.
@MainActor
private final class SettingsBridge: ObservableObject {
    let controller: SpotifyController
    private var cancellables = Set<AnyCancellable>()

    init(controller: SpotifyController) {
        self.controller = controller
        let groupA = Publishers.Merge4(
            controller.$theme.map { _ in () },
            controller.$accentColor.map { _ in () },
            controller.$menuBarStyle.map { _ in () },
            controller.$showMenuBarIcon.map { _ in () }
        )
        let groupB = Publishers.Merge4(
            controller.$menuBarMaxWidth.map { _ in () },
            controller.$hideMenuBarTextWhenPaused.map { _ in () },
            controller.$isMiniPlayerVisible.map { _ in () },
            controller.$miniPlayerSize.map { _ in () }
        )
        Publishers.Merge3(groupA, groupB, controller.$syncWithSpotify.map { _ in () })
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }
}

struct SettingsView: View {
    @StateObject private var bridge: SettingsBridge
    @ObservedObject var updateChecker: UpdateChecker
    @ObservedObject var hotkeyManager: GlobalHotkeyManager

    private var controller: SpotifyController { bridge.controller }

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    init(
        controller: SpotifyController,
        updateChecker: UpdateChecker,
        hotkeyManager: GlobalHotkeyManager
    ) {
        _bridge = StateObject(wrappedValue: SettingsBridge(controller: controller))
        self.updateChecker = updateChecker
        self.hotkeyManager = hotkeyManager
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 20) {
                // Header with new ♫C emblem
                HStack(spacing: 11) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.08, green: 0.10, blue: 0.15),
                                        Color(red: 0.17, green: 0.19, blue: 0.28)
                                    ],
                                    startPoint: .bottomLeading,
                                    endPoint: .topTrailing
                                )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(.white.opacity(0.22), lineWidth: 0.75)
                            )
                            .frame(width: 36, height: 36)

                        HStack(spacing: 1.5) {
                            Image(systemName: "music.note")
                                .font(.system(size: 13, weight: .semibold))
                            Text("C")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                        }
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

                // Menu Bar Section (fixed row structure prevents layout jumping on toggle)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Menu Bar")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)

                    let showsText = controller.menuBarStyle.showsText

                    VStack(spacing: 0) {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Layout")
                                    .font(.system(size: 12.5, weight: .medium))
                                Text("Menu bar track format")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 8)
                            Picker("", selection: binding(\.menuBarStyle)) {
                                ForEach(MenuBarStyle.allCases) { style in
                                    Text(style.displayName).tag(style)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 214)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 48)

                        Divider().padding(.leading, 12).opacity(0.5)

                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Max width")
                                    .font(.system(size: 12.5, weight: .medium))
                                Text("Truncate text beyond this width")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 8)
                            HStack(spacing: 8) {
                                Slider(value: binding(\.menuBarMaxWidth), in: 100...320, step: 5)
                                    .controlSize(.small)
                                    .frame(width: 120)
                                Text("\(Int(controller.menuBarMaxWidth)) pt")
                                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .frame(width: 42, alignment: .trailing)
                            }
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 46)
                        .opacity(showsText ? 1 : 0.42)
                        .disabled(!showsText)

                        Divider().padding(.leading, 12).opacity(0.5)

                        settingsToggleRow(
                            title: "Show icon",
                            subtitle: "Display music or pause symbol beside text",
                            isOn: binding(\.showMenuBarIcon)
                        )
                        .opacity(showsText ? 1 : 0.42)
                        .disabled(!showsText)

                        Divider().padding(.leading, 12).opacity(0.5)

                        settingsToggleRow(
                            title: "Hide text when paused",
                            subtitle: "Collapse to the pause icon while paused",
                            isOn: binding(\.hideMenuBarTextWhenPaused)
                        )
                        .opacity(showsText ? 1 : 0.42)
                        .disabled(!showsText)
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
                            subtitle: "Draggable always-on-top desktop widget",
                            isOn: binding(\.isMiniPlayerVisible)
                        )

                        Divider().padding(.leading, 12).opacity(0.5)

                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Mini-player size")
                                    .font(.system(size: 12.5, weight: .medium))
                                Text("Compact, medium, or large")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 8)
                            Picker("", selection: binding(\.miniPlayerSize)) {
                                ForEach(MiniPlayerSize.allCases) { size in
                                    Text(size.displayName).tag(size)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 196)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 48)

                        Divider().padding(.leading, 12).opacity(0.5)

                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Toggle mini-player shortcut")
                                    .font(.system(size: 12.5, weight: .medium))
                                Text("Optional global hotkey from any app")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 8)
                            HotkeyRecorderView(hotkeyManager: hotkeyManager)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 46)

                        Divider().padding(.leading, 12).opacity(0.5)

                        settingsToggleRow(
                            title: "Open & close with Spotify",
                            subtitle: "Launch and quit automatically with Spotify",
                            isOn: binding(\.syncWithSpotify)
                        )
                    }
                    .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
                    )
                }

                Divider().opacity(0.6)

                // Updates & Feedback Section
                VStack(alignment: .leading, spacing: 10) {
                    Text("Updates & Feedback")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)

                    VStack(spacing: 0) {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Version \(updateChecker.currentVersion)")
                                    .font(.system(size: 12.5, weight: .medium))
                                Text(updateStatusText)
                                    .font(.system(size: 11))
                                    .foregroundStyle(updateStatusColor)
                                    .lineLimit(1)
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
                        .frame(height: 50)

                        Divider().padding(.leading, 12).opacity(0.5)

                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Feedback & Requests")
                                    .font(.system(size: 12.5, weight: .medium))
                                Text("Suggest a theme, feature, or report a bug")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer()

                            Button {
                                if let url = URL(string: "https://04christopher.github.io/SpotifyMenuByChris/#feedback") {
                                    NSWorkspace.shared.open(url)
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Text("Send Feedback")
                                    Image(systemName: "arrow.up.right")
                                        .font(.system(size: 9.5, weight: .semibold))
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 48)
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
        .frame(minWidth: 500, idealWidth: 510, minHeight: 420, idealHeight: 650)
    }

    private func binding<T>(_ keyPath: ReferenceWritableKeyPath<SpotifyController, T>) -> Binding<T> {
        Binding(
            get: { controller[keyPath: keyPath] },
            set: { controller[keyPath: keyPath] = $0 }
        )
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
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .frame(height: 46)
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
