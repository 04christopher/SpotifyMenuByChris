import AppKit
import SwiftUI

struct ArtworkView: View {
    let image: NSImage?
    let size: CGFloat
    let cornerRadius: CGFloat
    let accentColor: Color
    var onTap: (() -> Void)? = nil

    @State private var isHovered = false

    var body: some View {
        ZStack {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .transition(.opacity.animation(.easeInOut(duration: 0.25)))
            } else {
                LinearGradient(
                    colors: [accentColor.opacity(0.65), accentColor.opacity(0.25)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.36, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
            }

            if isHovered && onTap != nil {
                Color.black.opacity(0.28)
                Image(systemName: "arrow.up.forward.app.fill")
                    .font(.system(size: size * 0.28, weight: .medium))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(.white.opacity(0.16), lineWidth: 0.75)
        )
        .shadow(color: .black.opacity(0.25), radius: 6, x: 0, y: 3)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
        .onTapGesture {
            onTap?()
        }
        .help(onTap != nil ? "Open in Spotify" : "")
    }
}

struct AnimatedEqualizer: View {
    let isPlaying: Bool
    var color: Color = Color(red: 0.11, green: 0.84, blue: 0.38)
    var barWidth: CGFloat = 2.5
    var maxHeight: CGFloat = 11

    @State private var phase: Bool = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 1.8) {
            bar(minScale: 0.32, maxScale: 0.95, duration: 0.42)
            bar(minScale: 0.48, maxScale: 1.0, duration: 0.34)
            bar(minScale: 0.25, maxScale: 0.85, duration: 0.48)
        }
        .frame(width: barWidth * 3 + 3.6, height: maxHeight, alignment: .bottom)
        .onAppear {
            phase = isPlaying
        }
        .onChange(of: isPlaying) { playing in
            phase = playing
        }
    }

    private func bar(minScale: CGFloat, maxScale: CGFloat, duration: Double) -> some View {
        let scale: CGFloat = isPlaying ? (phase ? maxScale : minScale) : 0.32
        return Capsule()
            .fill(color)
            .frame(width: barWidth, height: maxHeight)
            .scaleEffect(x: 1.0, y: scale, anchor: .bottom)
            .animation(
                isPlaying
                    ? .easeInOut(duration: duration).repeatForever(autoreverses: true)
                    : .easeOut(duration: 0.2),
                value: phase
            )
    }
}

struct InteractiveProgressBar: View {
    @Binding var position: Double
    let duration: Double
    let accentColor: Color
    var height: CGFloat = 4
    var onSeekStart: () -> Void
    var onSeekEnd: (Double) -> Void

    @State private var isHovered = false
    @State private var isDragging = false

    private var progress: Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, position / duration))
    }

    var body: some View {
        GeometryReader { geo in
            let barHeight: CGFloat = (isHovered || isDragging) ? height + 2 : height
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.primary.opacity(0.14))
                    .frame(height: barHeight)

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [accentColor.opacity(0.9), .primary.opacity(0.85)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(0, geo.size.width * progress), height: barHeight)

                if isHovered || isDragging {
                    Circle()
                        .fill(.white)
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                        .frame(width: barHeight + 4, height: barHeight + 4)
                        .offset(x: max(0, min(geo.size.width - (barHeight + 4), geo.size.width * progress - (barHeight + 4) / 2)))
                }
            }
            .frame(height: max(12, height + 6))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard duration > 0 else { return }
                        if !isDragging {
                            isDragging = true
                            onSeekStart()
                        }
                        let ratio = min(1, max(0, value.location.x / max(1, geo.size.width)))
                        position = ratio * duration
                    }
                    .onEnded { value in
                        guard duration > 0 else { return }
                        let ratio = min(1, max(0, value.location.x / max(1, geo.size.width)))
                        let target = ratio * duration
                        isDragging = false
                        onSeekEnd(target)
                    }
            )
        }
        .frame(height: max(12, height + 6))
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
    }
}

struct ControlIconButton: View {
    let systemName: String
    var iconSize: CGFloat = 15
    var buttonSize: CGFloat = 30
    var prominent: Bool = false
    var isActive: Bool = false
    var activeColor: Color = Color(red: 0.11, green: 0.84, blue: 0.38)
    var isDisabled: Bool = false
    var helpText: String = ""
    let action: () -> Void

    @State private var isHovered = false

    private var foregroundStyle: AnyShapeStyle {
        if prominent {
            return AnyShapeStyle(.background)
        }
        if isActive {
            return AnyShapeStyle(activeColor)
        }
        return AnyShapeStyle(isDisabled ? .tertiary : .primary)
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                if prominent {
                    Circle()
                        .fill(.primary.opacity(isHovered ? 0.92 : 0.85))
                } else if isHovered && !isDisabled {
                    Circle()
                        .fill(.primary.opacity(0.1))
                }

                Image(systemName: systemName)
                    .font(.system(size: iconSize, weight: prominent ? .bold : .semibold))
                    .foregroundStyle(foregroundStyle)
                    .offset(x: systemName == "play.fill" ? 1 : 0)

                if !prominent {
                    Circle()
                        .fill(activeColor)
                        .frame(width: 3.5, height: 3.5)
                        .offset(y: buttonSize * 0.36)
                        .opacity(isActive ? 1 : 0)
                }
            }
            .frame(width: buttonSize, height: buttonSize)
            .contentShape(Circle())
            .scaleEffect(isHovered && !isDisabled ? 1.05 : 1.0)
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.12)) {
                isHovered = hovering
            }
        }
        .help(helpText)
    }
}
