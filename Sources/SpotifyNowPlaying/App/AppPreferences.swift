import CoreGraphics
import Foundation

enum MenuBarStyle: String, CaseIterable, Identifiable {
    case twoLine
    case singleLine
    case trackOnly
    case iconOnly

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .twoLine: return "2-Line"
        case .singleLine: return "1-Line"
        case .trackOnly: return "Track"
        case .iconOnly: return "Icon"
        }
    }

    var showsText: Bool {
        self != .iconOnly
    }
}

enum MiniPlayerSize: String, CaseIterable, Identifiable {
    case compact
    case medium
    case large

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .compact: return "Compact"
        case .medium: return "Medium"
        case .large: return "Large"
        }
    }

    var panelSize: CGSize {
        switch self {
        case .compact: return CGSize(width: 292, height: 68)
        case .medium: return CGSize(width: 344, height: 80)
        case .large: return CGSize(width: 416, height: 98)
        }
    }

    var artworkSize: CGFloat {
        switch self {
        case .compact: return 46
        case .medium: return 56
        case .large: return 72
        }
    }

    var titleFontSize: CGFloat {
        switch self {
        case .compact: return 11.5
        case .medium: return 12.5
        case .large: return 14.0
        }
    }

    var artistFontSize: CGFloat {
        switch self {
        case .compact: return 10.5
        case .medium: return 11.0
        case .large: return 12.0
        }
    }

    var showsAlbum: Bool {
        self == .large
    }

    var playButtonSize: CGFloat {
        switch self {
        case .compact: return 24
        case .medium: return 28
        case .large: return 32
        }
    }

    var playIconSize: CGFloat {
        switch self {
        case .compact: return 10.5
        case .medium: return 12.0
        case .large: return 13.5
        }
    }

    var controlButtonSize: CGFloat {
        switch self {
        case .compact: return 21
        case .medium: return 24
        case .large: return 27
        }
    }

    var controlIconSize: CGFloat {
        switch self {
        case .compact: return 9.5
        case .medium: return 11.0
        case .large: return 12.5
        }
    }

    var shuffleIconSize: CGFloat {
        switch self {
        case .compact: return 9.5
        case .medium: return 10.5
        case .large: return 12.0
        }
    }

    var horizontalPadding: CGFloat {
        switch self {
        case .compact: return 10
        case .medium: return 12
        case .large: return 14
        }
    }

    var verticalPadding: CGFloat {
        switch self {
        case .compact: return 10
        case .medium: return 12
        case .large: return 13
        }
    }

    var progressBarHeight: CGFloat {
        switch self {
        case .compact: return 2.5
        case .medium: return 3.0
        case .large: return 3.5
        }
    }

    var christmasBulbCount: Int {
        switch self {
        case .compact: return 9
        case .medium: return 11
        case .large: return 13
        }
    }
}
