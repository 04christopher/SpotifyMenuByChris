import AppKit
import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case liquidGlass
    case clearGlass
    case albumGlow
    case obsidian
    case spotifyDark
    case christmas

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .liquidGlass: return "Liquid Glass"
        case .clearGlass: return "Clear Glass"
        case .albumGlow: return "Album Glow"
        case .obsidian: return "Obsidian"
        case .spotifyDark: return "Spotify"
        case .christmas: return "Christmas"
        }
    }

    var cornerRadius: CGFloat {
        switch self {
        case .liquidGlass, .clearGlass: return 22
        case .albumGlow, .christmas: return 18
        case .obsidian, .spotifyDark: return 16
        }
    }

    var miniPlayerArtworkCornerRadius: CGFloat {
        switch self {
        case .liquidGlass, .clearGlass: return 12
        case .albumGlow, .christmas: return 11
        case .obsidian, .spotifyDark: return 10
        }
    }

    var forcedAppearanceName: NSAppearance.Name? {
        switch self {
        case .obsidian, .spotifyDark: return .darkAqua
        case .christmas: return .aqua
        case .liquidGlass, .clearGlass, .albumGlow: return nil
        }
    }

    var isAnimated: Bool {
        self == .christmas
    }

    func effectiveAccent(albumAccent: Color) -> Color {
        switch self {
        case .spotifyDark:
            return Color(red: 0.11, green: 0.84, blue: 0.38)
        case .obsidian:
            return .white.opacity(0.92)
        case .christmas:
            return Color(red: 0.90, green: 0.26, blue: 0.38)
        case .liquidGlass, .clearGlass, .albumGlow:
            return albumAccent
        }
    }

    var activeControlColor: Color {
        switch self {
        case .obsidian:
            return .white
        case .christmas:
            return Color(red: 0.88, green: 0.22, blue: 0.34)
        default:
            return Color(red: 0.11, green: 0.84, blue: 0.38)
        }
    }

    /// Configures a native macOS 26+ NSGlassEffectView (or macOS 13–15 NSVisualEffectView fallback)
    /// for either the floating mini-player or menu bar dropdown.
    @MainActor
    func applyBackdrop(
        glassView: NSView?,
        fallbackVisualEffectView: NSVisualEffectView?,
        panel: NSPanel,
        accentNSColor: NSColor,
        hasTrack: Bool,
        isDropdown: Bool
    ) {
        if #available(macOS 26.0, *), let glass = glassView as? NSGlassEffectView {
            glass.cornerRadius = cornerRadius
            switch self {
            case .liquidGlass:
                glass.style = .regular
                glass.tintColor = hasTrack ? accentNSColor.withAlphaComponent(0.08) : nil
            case .clearGlass:
                glass.style = .clear
                glass.tintColor = nil
            case .albumGlow:
                glass.style = .regular
                let alpha: CGFloat = isDropdown ? 0.28 : 0.32
                let idleAlpha: CGFloat = isDropdown ? 0.14 : 0.16
                glass.tintColor = hasTrack
                    ? accentNSColor.withAlphaComponent(alpha)
                    : NSColor(srgbRed: 0.11, green: 0.73, blue: 0.33, alpha: idleAlpha)
            case .obsidian:
                glass.style = .regular
                glass.tintColor = NSColor(srgbRed: 0.04, green: 0.04, blue: 0.05, alpha: isDropdown ? 0.84 : 0.82)
            case .spotifyDark:
                glass.style = .regular
                glass.tintColor = NSColor(srgbRed: 0.06, green: 0.08, blue: 0.06, alpha: isDropdown ? 0.84 : 0.82)
            case .christmas:
                glass.style = .regular
                glass.tintColor = NSColor(srgbRed: 0.97, green: 0.94, blue: 0.98, alpha: 0.45)
            }
        } else if let vfx = fallbackVisualEffectView {
            vfx.layer?.cornerRadius = cornerRadius
            if self == .clearGlass {
                vfx.material = .underWindowBackground
            } else {
                vfx.material = isDropdown ? .popover : .hudWindow
            }
        }

        panel.appearance = forcedAppearanceName.flatMap { NSAppearance(named: $0) }
        panel.invalidateShadow()
    }
}
