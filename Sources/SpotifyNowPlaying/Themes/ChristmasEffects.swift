import AppKit
import QuartzCore
import SwiftUI

/// Zero-CPU winter wonderland overlay powered 100% by Core Animation (WindowServer GPU).
/// - Zero SwiftUI `TimelineView` / `UpdateCycle` ticks on the main thread
/// - All snowfall, fairy light pulses, swaying ornaments, holly sway, and star sparkles
///   run as GPU-composited `CALayer` + `CABasicAnimation` layers
/// - Freezes cleanly (`speed = 0`) when hidden or in Settings previews (0% CPU & 0% GPU)
struct ChristmasDecorOverlay: View, Equatable {
    var flakeCount: Int = 18
    var bulbCount: Int = 11
    var cornerRadius: CGFloat = 18
    var compact: Bool = false
    var isAnimated: Bool = true

    var body: some View {
        ChristmasDecorLayerView(
            flakeCount: flakeCount,
            bulbCount: bulbCount,
            cornerRadius: cornerRadius,
            compact: compact,
            isAnimated: isAnimated
        )
        .allowsHitTesting(false)
    }
}

private struct ChristmasDecorLayerView: NSViewRepresentable {
    let flakeCount: Int
    let bulbCount: Int
    let cornerRadius: CGFloat
    let compact: Bool
    let isAnimated: Bool

    func makeNSView(context: Context) -> ChristmasDecorNSView {
        let view = ChristmasDecorNSView()
        view.configure(
            flakeCount: flakeCount,
            bulbCount: bulbCount,
            cornerRadius: cornerRadius,
            compact: compact,
            isAnimated: isAnimated
        )
        return view
    }

    func updateNSView(_ nsView: ChristmasDecorNSView, context: Context) {
        nsView.configure(
            flakeCount: flakeCount,
            bulbCount: bulbCount,
            cornerRadius: cornerRadius,
            compact: compact,
            isAnimated: isAnimated
        )
    }
}

// MARK: - Core Animation Backing View

private final class ChristmasDecorNSView: NSView {
    private struct FlakeSpec {
        let seedX: CGFloat
        let seedY: CGFloat
        let radius: CGFloat
        let speed: Double
        let swayAmp: CGFloat
        let swayFreq: Double
        let spinSpeed: Double
        let phase: Double
        let opacity: Float
        let isCrystal: Bool
    }

    private static let bulbColors: [NSColor] = [
        NSColor(srgbRed: 0.95, green: 0.24, blue: 0.34, alpha: 1),  // Candy berry red
        NSColor(srgbRed: 0.98, green: 0.72, blue: 0.16, alpha: 1),  // Warm honey gold
        NSColor(srgbRed: 0.16, green: 0.76, blue: 0.44, alpha: 1),  // Mint pine green
        NSColor(srgbRed: 0.28, green: 0.68, blue: 0.98, alpha: 1),  // Winter sky blue
        NSColor(srgbRed: 0.96, green: 0.44, blue: 0.68, alpha: 1)   // Sugarplum pink
    ]

    private static let compactFlakes: [FlakeSpec] = generateFlakes(count: 24, compact: true)
    private static let fullFlakes: [FlakeSpec] = generateFlakes(count: 24, compact: false)

    // Pre-rendered retina sprites (built once per process)
    private static let crystalSprite: CGImage? = renderCrystalSprite()
    private static let dotSprite: CGImage? = renderDotSprite()
    private static let hollySprite: CGImage? = renderHollySprite()
    private static let sparkleSprite: CGImage? = renderSparkleSprite()
    private static let bulbGlowSprites: [CGImage?] = bulbColors.map { renderBulbGlowSprite(color: $0) }
    private static let bulbCoreSprites: [CGImage?] = bulbColors.map { renderBulbCoreSprite(color: $0) }

    private let sceneLayer = CALayer()
    private var flakeCount: Int = 18
    private var bulbCount: Int = 11
    private var cornerRadius: CGFloat = 18
    private var compact: Bool = false
    private var isAnimated: Bool = true
    private var hasConfiguredOnce: Bool = false
    private var lastBuiltSize: CGSize = .zero

    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        guard let root = layer else { return }
        root.masksToBounds = true
        root.cornerCurve = .continuous
        root.backgroundColor = NSColor.clear.cgColor

        sceneLayer.anchorPoint = CGPoint(x: 0, y: 0)
        sceneLayer.position = .zero
        sceneLayer.contentsScale = 2.0
        root.addSublayer(sceneLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        flakeCount: Int,
        bulbCount: Int,
        cornerRadius: CGFloat,
        compact: Bool,
        isAnimated: Bool
    ) {
        let structureChanged = !hasConfiguredOnce
            || self.flakeCount != flakeCount
            || self.bulbCount != bulbCount
            || self.compact != compact

        let radiusChanged = !hasConfiguredOnce || self.cornerRadius != cornerRadius
        let animationChanged = !hasConfiguredOnce || self.isAnimated != isAnimated

        self.flakeCount = flakeCount
        self.bulbCount = bulbCount
        self.cornerRadius = cornerRadius
        self.compact = compact
        self.isAnimated = isAnimated
        self.hasConfiguredOnce = true

        if radiusChanged {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer?.cornerRadius = cornerRadius
            CATransaction.commit()
        }

        if structureChanged {
            lastBuiltSize = .zero
            rebuildSceneIfNeeded()
            applyAnimationState(initial: true)
        } else if animationChanged {
            applyAnimationState(initial: false)
        }
    }

    override func layout() {
        super.layout()
        rebuildSceneIfNeeded()
    }

    private func applyAnimationState(initial: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if isAnimated {
            if initial {
                sceneLayer.speed = 1.0
                sceneLayer.timeOffset = 0
                sceneLayer.beginTime = 0
            } else if sceneLayer.speed == 0 {
                let pausedTime = sceneLayer.timeOffset
                sceneLayer.speed = 1.0
                sceneLayer.timeOffset = 0
                sceneLayer.beginTime = 0
                let timeSincePause = sceneLayer.convertTime(CACurrentMediaTime(), from: nil) - pausedTime
                sceneLayer.beginTime = timeSincePause
            }
        } else {
            if initial {
                sceneLayer.speed = 0.0
                sceneLayer.timeOffset = 1.2
            } else if sceneLayer.speed != 0 {
                let pausedTime = sceneLayer.convertTime(CACurrentMediaTime(), from: nil)
                sceneLayer.speed = 0.0
                sceneLayer.timeOffset = pausedTime
            }
        }
        CATransaction.commit()
    }

    private func rebuildSceneIfNeeded() {
        let size = bounds.size
        guard size.width > 12, size.height > 12 else { return }
        if abs(size.width - lastBuiltSize.width) < 0.5 && abs(size.height - lastBuiltSize.height) < 0.5 {
            return
        }
        lastBuiltSize = size

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        sceneLayer.frame = CGRect(origin: .zero, size: size)
        sceneLayer.sublayers?.forEach { $0.removeFromSuperlayer() }

        addSnowflakes(in: size)
        addHangingOrnaments(in: size)
        addCornerHolly(in: size)
        addFairyLights(in: size)
        addStarSparkles(in: size)

        CATransaction.commit()
    }

    // MARK: - 1. Crisp Icy-Blue Snowflakes (GPU-animated CALayers)

    private func addSnowflakes(in size: CGSize) {
        let source = compact ? Self.compactFlakes : Self.fullFlakes
        let flakes = source.prefix(min(flakeCount, source.count))
        let w = size.width
        let h = size.height

        for flake in flakes {
            let layer = CALayer()
            let diameter = flake.radius * 2.2
            layer.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
            layer.position = CGPoint(x: flake.seedX * w, y: -8)
            layer.contents = flake.isCrystal ? Self.crystalSprite : Self.dotSprite
            layer.contentsScale = 2.0
            layer.contentsGravity = .resizeAspect
            layer.opacity = flake.opacity

            let fallDuration = 1.0 / flake.speed
            let fall = CABasicAnimation(keyPath: "position.y")
            fall.fromValue = -8.0
            fall.toValue = Double(h + 8.0)
            fall.duration = fallDuration
            fall.repeatCount = .infinity
            fall.timeOffset = Double(flake.seedY) * fallDuration
            fall.isRemovedOnCompletion = false
            layer.add(fall, forKey: "fall")

            let sway = CABasicAnimation(keyPath: "transform.translation.x")
            sway.fromValue = -Double(flake.swayAmp)
            sway.toValue = Double(flake.swayAmp)
            sway.duration = .pi / flake.swayFreq
            sway.autoreverses = true
            sway.repeatCount = .infinity
            sway.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            sway.timeOffset = flake.phase
            sway.isRemovedOnCompletion = false
            layer.add(sway, forKey: "sway")

            if flake.isCrystal {
                let spin = CABasicAnimation(keyPath: "transform.rotation.z")
                spin.fromValue = 0.0
                spin.toValue = (flake.spinSpeed >= 0 ? 1.0 : -1.0) * Double.pi * 2.0
                spin.duration = (Double.pi * 2.0) / max(0.2, abs(flake.spinSpeed))
                spin.repeatCount = .infinity
                spin.timeOffset = flake.phase
                spin.isRemovedOnCompletion = false
                layer.add(spin, forKey: "spin")
            }

            let twinkle = CABasicAnimation(keyPath: "opacity")
            twinkle.fromValue = flake.opacity * 0.65
            twinkle.toValue = flake.opacity
            twinkle.duration = 1.6 + (flake.phase.truncatingRemainder(dividingBy: 1.2))
            twinkle.autoreverses = true
            twinkle.repeatCount = .infinity
            twinkle.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            twinkle.timeOffset = flake.phase
            twinkle.isRemovedOnCompletion = false
            layer.add(twinkle, forKey: "twinkle")

            sceneLayer.addSublayer(layer)
        }
    }

    // MARK: - 2. Gently Swaying Hanging Ornaments (Pendulum-anchored CALayers)

    private func addHangingOrnaments(in size: CGSize) {
        let w = size.width
        let h = size.height
        guard w > 120, h > 50 else { return }

        if compact {
            addOrnament(
                anchor: CGPoint(x: w - 12, y: 4),
                stringLength: 14,
                radius: 5.5,
                maxSway: 0.11,
                period: 4.3,
                phase: 0.0,
                bodyColor: NSColor(srgbRed: 0.92, green: 0.24, blue: 0.38, alpha: 1),
                stripeColor: NSColor(srgbRed: 1.0, green: 0.88, blue: 0.48, alpha: 1),
                opacity: 0.88
            )
            addOrnament(
                anchor: CGPoint(x: 10, y: 4),
                stringLength: 11,
                radius: 4.5,
                maxSway: 0.10,
                period: 5.0,
                phase: 1.4,
                bodyColor: NSColor(srgbRed: 0.96, green: 0.74, blue: 0.24, alpha: 1),
                stripeColor: NSColor.white.withAlphaComponent(0.85),
                opacity: 0.84
            )
        } else {
            addOrnament(
                anchor: CGPoint(x: w - 16, y: 5),
                stringLength: 26,
                radius: 7.5,
                maxSway: 0.09,
                period: 4.6,
                phase: 0.0,
                bodyColor: NSColor(srgbRed: 0.92, green: 0.22, blue: 0.36, alpha: 1),
                stripeColor: NSColor(srgbRed: 1.0, green: 0.88, blue: 0.50, alpha: 1),
                opacity: 0.90
            )
            addOrnament(
                anchor: CGPoint(x: w - 33, y: 5),
                stringLength: 16,
                radius: 5.2,
                maxSway: 0.11,
                period: 4.0,
                phase: 1.1,
                bodyColor: NSColor(srgbRed: 0.22, green: 0.74, blue: 0.48, alpha: 1),
                stripeColor: NSColor.white.withAlphaComponent(0.85),
                opacity: 0.84
            )
            addOrnament(
                anchor: CGPoint(x: 15, y: 5),
                stringLength: 20,
                radius: 6.2,
                maxSway: 0.09,
                period: 5.2,
                phase: 2.3,
                bodyColor: NSColor(srgbRed: 0.96, green: 0.74, blue: 0.26, alpha: 1),
                stripeColor: NSColor(srgbRed: 1.0, green: 0.96, blue: 0.84, alpha: 1),
                opacity: 0.86
            )
        }
    }

    private func addOrnament(
        anchor: CGPoint,
        stringLength: CGFloat,
        radius: CGFloat,
        maxSway: Double,
        period: Double,
        phase: Double,
        bodyColor: NSColor,
        stripeColor: NSColor,
        opacity: Float
    ) {
        let width = ceil(radius * 2 + 6)
        let height = ceil(stringLength + radius * 2 + 4)

        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: width, height: height)
        layer.anchorPoint = CGPoint(x: 0.5, y: 0.0)
        layer.position = anchor
        layer.opacity = opacity
        layer.contentsScale = 2.0
        layer.contents = Self.renderOrnamentSprite(
            width: width,
            height: height,
            stringLength: stringLength,
            radius: radius,
            bodyColor: bodyColor,
            stripeColor: stripeColor
        )

        let sway = CABasicAnimation(keyPath: "transform.rotation.z")
        sway.fromValue = -maxSway
        sway.toValue = maxSway
        sway.duration = period * 0.5
        sway.autoreverses = true
        sway.repeatCount = .infinity
        sway.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        sway.timeOffset = phase
        sway.isRemovedOnCompletion = false
        layer.add(sway, forKey: "sway")

        sceneLayer.addSublayer(layer)
    }

    // MARK: - 3. Cute Holly Leaves & Berries Corner Accent

    private func addCornerHolly(in size: CGSize) {
        let w = size.width
        let h = size.height
        guard w > 120, h > 60 else { return }

        let scale: CGFloat = compact ? 0.78 : 1.0
        addHolly(
            center: CGPoint(x: w - (compact ? 14 : 18), y: h - (compact ? 11 : 14)),
            scale: scale,
            baseRotation: -0.25,
            phase: 0.0
        )

        if !compact {
            addHolly(
                center: CGPoint(x: 18, y: h - 14),
                scale: 0.9,
                baseRotation: 0.35,
                phase: 1.5
            )
        }
    }

    private func addHolly(center: CGPoint, scale: CGFloat, baseRotation: Double, phase: Double) {
        let dim: CGFloat = 28 * scale
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: dim, height: dim)
        layer.position = center
        layer.contents = Self.hollySprite
        layer.contentsScale = 2.0
        layer.contentsGravity = .resizeAspect

        let sway = CABasicAnimation(keyPath: "transform.rotation.z")
        sway.fromValue = baseRotation - 0.04
        sway.toValue = baseRotation + 0.04
        sway.duration = 2.8
        sway.autoreverses = true
        sway.repeatCount = .infinity
        sway.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        sway.timeOffset = phase
        sway.isRemovedOnCompletion = false
        layer.add(sway, forKey: "sway")

        sceneLayer.addSublayer(layer)
    }

    // MARK: - 4. Twinkling Fairy Lights Garland

    private func addFairyLights(in size: CGSize) {
        let w = size.width
        guard w > 40, bulbCount >= 2 else { return }

        let insetX: CGFloat = 14
        let usableW = w - insetX * 2
        let wireY: CGFloat = compact ? 3.5 : 5.0
        let sag: CGFloat = compact ? 4.5 : 7.0

        // Static scalloped wire path
        let wirePath = CGMutablePath()
        let segments = max(2, bulbCount - 1)
        let segW = usableW / CGFloat(segments)
        wirePath.move(to: CGPoint(x: insetX, y: wireY))
        for i in 0..<segments {
            let x0 = insetX + CGFloat(i) * segW
            let x1 = x0 + segW
            let midX = (x0 + x1) * 0.5
            wirePath.addQuadCurve(to: CGPoint(x: x1, y: wireY), control: CGPoint(x: midX, y: wireY + sag))
        }

        let wireLayer = CAShapeLayer()
        wireLayer.path = wirePath
        wireLayer.strokeColor = NSColor(srgbRed: 0.58, green: 0.42, blue: 0.36, alpha: 0.36).cgColor
        wireLayer.fillColor = nil
        wireLayer.lineWidth = 1.0
        sceneLayer.addSublayer(wireLayer)

        let haloDim: CGFloat = compact ? 15.0 : 19.0
        let coreDim: CGFloat = compact ? 5.2 : 6.4

        for i in 0..<bulbCount {
            let frac = CGFloat(i) / CGFloat(max(1, bulbCount - 1))
            let x = insetX + frac * usableW
            let sagOffset: CGFloat = (i % 2 == 1) ? sag * 0.55 : 0.8
            let y = wireY + sagOffset + (compact ? 2.2 : 2.8)
            let colorIdx = i % Self.bulbColors.count
            let phase = Double(i) * 0.36

            let halo = CALayer()
            halo.bounds = CGRect(x: 0, y: 0, width: haloDim, height: haloDim)
            halo.position = CGPoint(x: x, y: y)
            halo.contents = Self.bulbGlowSprites[colorIdx]
            halo.contentsScale = 2.0
            halo.contentsGravity = .resizeAspect

            let haloOpacity = CABasicAnimation(keyPath: "opacity")
            haloOpacity.fromValue = 0.48
            haloOpacity.toValue = 1.0
            haloOpacity.duration = 1.2
            haloOpacity.autoreverses = true
            haloOpacity.repeatCount = .infinity
            haloOpacity.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            haloOpacity.timeOffset = phase
            haloOpacity.isRemovedOnCompletion = false
            halo.add(haloOpacity, forKey: "pulseOpacity")

            let haloScale = CABasicAnimation(keyPath: "transform.scale")
            haloScale.fromValue = 0.88
            haloScale.toValue = 1.08
            haloScale.duration = 1.2
            haloScale.autoreverses = true
            haloScale.repeatCount = .infinity
            haloScale.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            haloScale.timeOffset = phase
            haloScale.isRemovedOnCompletion = false
            halo.add(haloScale, forKey: "pulseScale")

            sceneLayer.addSublayer(halo)

            let core = CALayer()
            core.bounds = CGRect(x: 0, y: 0, width: coreDim, height: coreDim)
            core.position = CGPoint(x: x, y: y)
            core.contents = Self.bulbCoreSprites[colorIdx]
            core.contentsScale = 2.0
            core.contentsGravity = .resizeAspect
            sceneLayer.addSublayer(core)
        }
    }

    // MARK: - 5. Ambient Floating Golden Sparkles

    private func addStarSparkles(in size: CGSize) {
        let positions: [(CGFloat, CGFloat, Double)] = [
            (0.14, 0.74, 0.2),
            (0.86, 0.34, 1.1),
            (0.50, 0.22, 2.0),
            (0.76, 0.76, 2.8)
        ]

        let dim: CGFloat = compact ? 9.0 : 12.0

        for (fx, fy, offset) in positions {
            let star = CALayer()
            star.bounds = CGRect(x: 0, y: 0, width: dim, height: dim)
            star.position = CGPoint(x: size.width * fx, y: size.height * fy)
            star.contents = Self.sparkleSprite
            star.contentsScale = 2.0
            star.contentsGravity = .resizeAspect
            star.opacity = 0

            let opacityAnim = CAKeyframeAnimation(keyPath: "opacity")
            opacityAnim.values = [0.0, 0.0, 0.85, 0.0, 0.0]
            opacityAnim.keyTimes = [0.0, 0.32, 0.50, 0.68, 1.0]
            opacityAnim.duration = 3.4
            opacityAnim.repeatCount = .infinity
            opacityAnim.timeOffset = offset
            opacityAnim.isRemovedOnCompletion = false
            star.add(opacityAnim, forKey: "twinkle")

            let scaleAnim = CAKeyframeAnimation(keyPath: "transform.scale")
            scaleAnim.values = [0.55, 0.55, 1.05, 0.55, 0.55]
            scaleAnim.keyTimes = [0.0, 0.32, 0.50, 0.68, 1.0]
            scaleAnim.duration = 3.4
            scaleAnim.repeatCount = .infinity
            scaleAnim.timeOffset = offset
            scaleAnim.isRemovedOnCompletion = false
            star.add(scaleAnim, forKey: "scale")

            sceneLayer.addSublayer(star)
        }
    }

    // MARK: - Deterministic Flake Table

    private static func generateFlakes(count: Int, compact: Bool) -> [FlakeSpec] {
        var generated: [FlakeSpec] = []
        generated.reserveCapacity(count)
        for i in 0..<count {
            let fi = Double(i + 1)
            let sx = hash(fi * 12.9898)
            let sy = hash(fi * 78.233)
            let sizeFactor = hash(fi * 37.719)
            let speedFactor = hash(fi * 93.173)
            let swayFactor = hash(fi * 51.317)

            let isCrystal = (i % 2 == 0)
            generated.append(
                FlakeSpec(
                    seedX: CGFloat(sx),
                    seedY: CGFloat(sy),
                    radius: CGFloat(
                        isCrystal
                            ? ((compact ? 2.6 : 3.1) + sizeFactor * (compact ? 1.8 : 2.2))
                            : ((compact ? 1.5 : 1.8) + sizeFactor * 1.2)
                    ),
                    speed: 0.065 + speedFactor * 0.095,
                    swayAmp: CGFloat(4.0 + swayFactor * 8.0),
                    swayFreq: 0.65 + sizeFactor * 0.95,
                    spinSpeed: (i % 2 == 0 ? 1 : -1) * (0.4 + sizeFactor * 0.7),
                    phase: sx * .pi * 2.0,
                    opacity: Float(0.52 + sizeFactor * 0.34),
                    isCrystal: isCrystal
                )
            )
        }
        return generated
    }

    private static func hash(_ value: Double) -> Double {
        let s = sin(value) * 43758.5453
        return s - floor(s)
    }

    // MARK: - One-Time Retina Sprite Generators

    private static func renderBitmap(size: CGSize, scale: CGFloat = 2.0, draw: (CGContext) -> Void) -> CGImage? {
        let pxW = max(2, Int(ceil(size.width * scale)))
        let pxH = max(2, Int(ceil(size.height * scale)))
        guard let ctx = CGContext(
            data: nil,
            width: pxW,
            height: pxH,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        // Flip to top-left origin so drawing matches SwiftUI/flipped NSView coordinates
        ctx.translateBy(x: 0, y: CGFloat(pxH))
        ctx.scaleBy(x: scale, y: -scale)
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        draw(ctx)
        return ctx.makeImage()
    }

    private static func renderCrystalSprite() -> CGImage? {
        renderBitmap(size: CGSize(width: 14, height: 14)) { ctx in
            let cx: CGFloat = 7
            let cy: CGFloat = 7
            let r: CGFloat = 5.4
            ctx.setStrokeColor(NSColor(srgbRed: 0.34, green: 0.60, blue: 0.90, alpha: 0.82).cgColor)
            ctx.setLineWidth(1.25)
            ctx.setLineCap(.round)
            for axis in 0..<3 {
                let a = CGFloat(axis) * (.pi / 3.0)
                let dx = cos(a) * r
                let dy = sin(a) * r
                ctx.move(to: CGPoint(x: cx - dx, y: cy - dy))
                ctx.addLine(to: CGPoint(x: cx + dx, y: cy + dy))
            }
            ctx.strokePath()

            ctx.setFillColor(NSColor.white.withAlphaComponent(0.95).cgColor)
            ctx.fillEllipse(in: CGRect(x: cx - 1.3, y: cy - 1.3, width: 2.6, height: 2.6))
        }
    }

    private static func renderDotSprite() -> CGImage? {
        renderBitmap(size: CGSize(width: 10, height: 10)) { ctx in
            ctx.setFillColor(NSColor(srgbRed: 0.42, green: 0.66, blue: 0.92, alpha: 0.58).cgColor)
            ctx.fillEllipse(in: CGRect(x: 1, y: 1, width: 8, height: 8))
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.88).cgColor)
            ctx.fillEllipse(in: CGRect(x: 2.8, y: 2.8, width: 4.4, height: 4.4))
        }
    }

    private static func renderBulbGlowSprite(color: NSColor) -> CGImage? {
        renderBitmap(size: CGSize(width: 20, height: 20)) { ctx in
            ctx.setFillColor(color.withAlphaComponent(0.16).cgColor)
            ctx.fillEllipse(in: CGRect(x: 1, y: 1, width: 18, height: 18))
            ctx.setFillColor(color.withAlphaComponent(0.32).cgColor)
            ctx.fillEllipse(in: CGRect(x: 4.2, y: 4.2, width: 11.6, height: 11.6))
        }
    }

    private static func renderBulbCoreSprite(color: NSColor) -> CGImage? {
        renderBitmap(size: CGSize(width: 8, height: 8)) { ctx in
            ctx.setFillColor(color.withAlphaComponent(0.95).cgColor)
            ctx.fillEllipse(in: CGRect(x: 1, y: 1, width: 6, height: 6))
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.85).cgColor)
            ctx.fillEllipse(in: CGRect(x: 2.2, y: 2.0, width: 2.2, height: 2.2))
        }
    }

    private static func renderOrnamentSprite(
        width: CGFloat,
        height: CGFloat,
        stringLength: CGFloat,
        radius: CGFloat,
        bodyColor: NSColor,
        stripeColor: NSColor
    ) -> CGImage? {
        renderBitmap(size: CGSize(width: width, height: height)) { ctx in
            let cx = width * 0.5
            let capY = stringLength
            let ballY = stringLength + radius

            // Gold thread
            ctx.setStrokeColor(NSColor(srgbRed: 0.78, green: 0.60, blue: 0.28, alpha: 0.60).cgColor)
            ctx.setLineWidth(0.9)
            ctx.move(to: CGPoint(x: cx, y: 0))
            ctx.addLine(to: CGPoint(x: cx, y: capY))
            ctx.strokePath()

            // Gold cap
            let capW = radius * 0.62
            let capH = radius * 0.36
            let capRect = CGRect(x: cx - capW * 0.5, y: capY - capH * 0.5, width: capW, height: capH)
            let capPath = CGPath(roundedRect: capRect, cornerWidth: 1.2, cornerHeight: 1.2, transform: nil)
            ctx.setFillColor(NSColor(srgbRed: 0.92, green: 0.74, blue: 0.30, alpha: 1).cgColor)
            ctx.addPath(capPath)
            ctx.fillPath()

            // Soft drop shadow
            ctx.setFillColor(NSColor.black.withAlphaComponent(0.09).cgColor)
            ctx.fillEllipse(in: CGRect(x: cx - radius + 0.8, y: ballY - radius + 1.4, width: radius * 2, height: radius * 2))

            // Bauble body
            ctx.setFillColor(bodyColor.cgColor)
            ctx.fillEllipse(in: CGRect(x: cx - radius, y: ballY - radius, width: radius * 2, height: radius * 2))

            // Decorative curved band
            ctx.setStrokeColor(stripeColor.withAlphaComponent(0.68).cgColor)
            ctx.setLineWidth(1.0)
            ctx.move(to: CGPoint(x: cx - radius * 0.84, y: ballY))
            ctx.addQuadCurve(
                to: CGPoint(x: cx + radius * 0.84, y: ballY),
                control: CGPoint(x: cx, y: ballY + radius * 0.30)
            )
            ctx.strokePath()

            // Specular highlight
            let hiR = radius * 0.30
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.58).cgColor)
            ctx.fillEllipse(in: CGRect(
                x: cx - radius * 0.38 - hiR,
                y: ballY - radius * 0.36 - hiR,
                width: hiR * 2,
                height: hiR * 2
            ))
        }
    }

    private static func renderHollySprite() -> CGImage? {
        renderBitmap(size: CGSize(width: 28, height: 28)) { ctx in
            let cx: CGFloat = 14
            let cy: CGFloat = 15

            ctx.setFillColor(NSColor(srgbRed: 0.16, green: 0.64, blue: 0.38, alpha: 0.74).cgColor)
            ctx.move(to: CGPoint(x: cx, y: cy))
            ctx.addQuadCurve(to: CGPoint(x: cx - 11, y: cy - 3), control: CGPoint(x: cx - 6, y: cy - 7))
            ctx.addQuadCurve(to: CGPoint(x: cx, y: cy), control: CGPoint(x: cx - 5, y: cy + 2))
            ctx.fillPath()

            ctx.setFillColor(NSColor(srgbRed: 0.24, green: 0.74, blue: 0.46, alpha: 0.70).cgColor)
            ctx.move(to: CGPoint(x: cx, y: cy))
            ctx.addQuadCurve(to: CGPoint(x: cx + 3, y: cy - 11), control: CGPoint(x: cx + 7, y: cy - 6))
            ctx.addQuadCurve(to: CGPoint(x: cx, y: cy), control: CGPoint(x: cx - 2, y: cy - 5))
            ctx.fillPath()

            ctx.setFillColor(NSColor(srgbRed: 0.92, green: 0.20, blue: 0.32, alpha: 0.90).cgColor)
            let berries: [(CGFloat, CGFloat)] = [(-1.8, -0.5), (1.8, -1.4), (0.4, 1.8)]
            let r: CGFloat = 2.1
            for (bx, by) in berries {
                ctx.fillEllipse(in: CGRect(x: cx + bx - r, y: cy + by - r, width: r * 2, height: r * 2))
            }
        }
    }

    private static func renderSparkleSprite() -> CGImage? {
        renderBitmap(size: CGSize(width: 12, height: 12)) { ctx in
            let c: CGFloat = 6
            let arm: CGFloat = 4.6
            ctx.setStrokeColor(NSColor(srgbRed: 0.94, green: 0.64, blue: 0.14, alpha: 0.95).cgColor)
            ctx.setLineWidth(1.1)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: c - arm, y: c))
            ctx.addLine(to: CGPoint(x: c + arm, y: c))
            ctx.move(to: CGPoint(x: c, y: c - arm))
            ctx.addLine(to: CGPoint(x: c, y: c + arm))
            ctx.strokePath()
        }
    }
}

/// Cute, light snowy-pastel winter wonderland backdrop (icy sky blue, snow cream, and soft blush pink).
struct ChristmasBackgroundView: View {
    var cornerRadius: CGFloat = 18

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.90, green: 0.96, blue: 1.0).opacity(0.82),
                    Color(red: 0.99, green: 0.96, blue: 0.97).opacity(0.84),
                    Color(red: 1.0, green: 0.89, blue: 0.93).opacity(0.82)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [
                    Color(red: 0.83, green: 0.97, blue: 0.90).opacity(0.42),
                    .clear
                ],
                center: .bottomLeading,
                startRadius: 4,
                endRadius: 170
            )

            RadialGradient(
                colors: [
                    Color(red: 1.0, green: 0.93, blue: 0.76).opacity(0.35),
                    .clear
                ],
                center: .top,
                startRadius: 4,
                endRadius: 140
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .allowsHitTesting(false)
    }
}
