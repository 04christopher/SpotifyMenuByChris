import AppKit
import SwiftUI

enum PlaybackState: String, Equatable {
    case playing
    case paused
    case stopped
    case unknown
}

struct SpotifyTrack: Equatable {
    let id: String
    let name: String
    let artist: String
    let album: String
    let artworkURL: String
    let spotifyURL: String
    let duration: Double // seconds

    var webURL: URL? {
        let parts = spotifyURL.split(separator: ":")
        if parts.count == 3, parts[0] == "spotify" {
            return URL(string: "https://open.spotify.com/\(parts[1])/\(parts[2])")
        }
        return URL(string: spotifyURL)
    }

    var menuBarTitle: String {
        if artist.isEmpty {
            return name
        }
        return "\(name) — \(artist)"
    }
}

extension NSImage {
    /// Extracts a subtle vibrant accent NSColor from album artwork for Liquid Glass tinting & ambient glow.
    func dominantAccentNSColor() -> NSColor {
        let fallback = NSColor(srgbRed: 0.11, green: 0.73, blue: 0.33, alpha: 1.0)
        guard let cgImage = self.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return fallback
        }

        let size = 12
        var bitmap = [UInt8](repeating: 0, count: size * size * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &bitmap,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: size * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return fallback
        }

        context.interpolationQuality = .low
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: size, height: size))

        var bestR: CGFloat = 0.11
        var bestG: CGFloat = 0.73
        var bestB: CGFloat = 0.33
        var bestScore: CGFloat = -1

        var totalR: CGFloat = 0
        var totalG: CGFloat = 0
        var totalB: CGFloat = 0
        var count: CGFloat = 0

        for i in stride(from: 0, to: bitmap.count, by: 4) {
            let r = CGFloat(bitmap[i]) / 255.0
            let g = CGFloat(bitmap[i + 1]) / 255.0
            let b = CGFloat(bitmap[i + 2]) / 255.0
            let a = CGFloat(bitmap[i + 3]) / 255.0
            guard a > 0.5 else { continue }

            totalR += r
            totalG += g
            totalB += b
            count += 1

            let maxC = max(r, g, b)
            let minC = min(r, g, b)
            let sat = maxC > 0 ? (maxC - minC) / maxC : 0
            let lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
            let lumWeight = 1.0 - abs(lum - 0.52) * 1.4
            let score = sat * max(0.15, lumWeight)
            if score > bestScore {
                bestScore = score
                bestR = r
                bestG = g
                bestB = b
            }
        }

        if bestScore < 0.15, count > 0 {
            return NSColor(srgbRed: totalR / count, green: totalG / count, blue: totalB / count, alpha: 1.0)
        }

        return NSColor(srgbRed: bestR, green: bestG, blue: bestB, alpha: 1.0)
    }

    func dominantAccentColor() -> Color {
        Color(nsColor: dominantAccentNSColor())
    }
}

func formatPlaybackTime(_ seconds: Double) -> String {
    guard seconds.isFinite && seconds >= 0 else { return "0:00" }
    let total = Int(seconds.rounded(.down))
    let hours = total / 3600
    let mins = (total % 3600) / 60
    let secs = total % 60
    if hours > 0 {
        return String(format: "%d:%02d:%02d", hours, mins, secs)
    }
    return String(format: "%d:%02d", mins, secs)
}
