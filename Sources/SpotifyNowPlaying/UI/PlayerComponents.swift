import AppKit
import QuartzCore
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

/// GPU-animated 3-bar equalizer using native Core Animation (`CALayer` + `CAKeyframeAnimation`).
/// Zero SwiftUI `TimelineView` / main-thread layout wakeups while music is playing.
struct AnimatedEqualizer: View {
    let isPlaying: Bool
    var color: Color = Color(red: 0.11, green: 0.84, blue: 0.38)
    var barWidth: CGFloat = 2.5
    var maxHeight: CGFloat = 11

    var body: some View {
        EqualizerLayerView(
            isPlaying: isPlaying,
            color: NSColor(color),
            barWidth: barWidth,
            maxHeight: maxHeight
        )
        .frame(width: barWidth * 3 + 3.6, height: maxHeight)
        .allowsHitTesting(false)
    }
}

private struct EqualizerLayerView: NSViewRepresentable {
    let isPlaying: Bool
    let color: NSColor
    let barWidth: CGFloat
    let maxHeight: CGFloat

    func makeNSView(context: Context) -> EqualizerNSView {
        let view = EqualizerNSView()
        view.configure(isPlaying: isPlaying, color: color, barWidth: barWidth, maxHeight: maxHeight)
        return view
    }

    func updateNSView(_ nsView: EqualizerNSView, context: Context) {
        nsView.configure(isPlaying: isPlaying, color: color, barWidth: barWidth, maxHeight: maxHeight)
    }
}

private final class EqualizerNSView: NSView {
    private let bars: [CALayer] = [CALayer(), CALayer(), CALayer()]
    private var isPlayingState: Bool = false
    private var hasConfigured: Bool = false
    private var lastBarWidth: CGFloat = 0
    private var lastMaxHeight: CGFloat = 0

    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        for bar in bars {
            bar.anchorPoint = CGPoint(x: 0.5, y: 1.0)
            bar.contentsScale = 2.0
            layer?.addSublayer(bar)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(isPlaying: Bool, color: NSColor, barWidth: CGFloat, maxHeight: CGFloat) {
        let geometryChanged = !hasConfigured || abs(lastBarWidth - barWidth) > 0.05 || abs(lastMaxHeight - maxHeight) > 0.05
        let playingChanged = !hasConfigured || isPlayingState != isPlaying

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        let cgColor = color.cgColor
        for (i, bar) in bars.enumerated() {
            bar.backgroundColor = cgColor
            if geometryChanged {
                let x = CGFloat(i) * (barWidth + 1.8) + barWidth * 0.5
                bar.bounds = CGRect(x: 0, y: 0, width: barWidth, height: maxHeight)
                bar.position = CGPoint(x: x, y: maxHeight)
                bar.cornerRadius = barWidth * 0.5
            }
        }

        if playingChanged {
            let durations: [CFTimeInterval] = [0.84, 0.98, 0.74]
            let sequences: [[CGFloat]] = [
                [0.34, 0.92, 0.48, 0.80, 0.34],
                [0.86, 0.40, 1.00, 0.52, 0.86],
                [0.46, 0.82, 0.28, 0.90, 0.46]
            ]

            for (i, bar) in bars.enumerated() {
                if isPlaying {
                    bar.transform = CATransform3DIdentity
                    let anim = CAKeyframeAnimation(keyPath: "transform.scale.y")
                    anim.values = sequences[i]
                    anim.duration = durations[i]
                    anim.repeatCount = .infinity
                    anim.calculationMode = .linear
                    anim.isRemovedOnCompletion = false
                    bar.add(anim, forKey: "eqBounce")
                } else {
                    bar.removeAnimation(forKey: "eqBounce")
                    bar.transform = CATransform3DMakeScale(1.0, 0.32, 1.0)
                }
            }
        }

        CATransaction.commit()

        lastBarWidth = barWidth
        lastMaxHeight = maxHeight
        isPlayingState = isPlaying
        hasConfigured = true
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
