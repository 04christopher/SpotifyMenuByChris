import SwiftUI

/// Animated cute winter wonderland overlay:
/// - Crisp icy-blue 6-pointed crystal snowflakes that stand out clearly on the light pastel backdrop
/// - Twinkling multicolored fairy-light garland along the top
/// - Gently swaying hanging ornaments & cozy holly-berry corner accents
struct ChristmasDecorOverlay: View {
    var flakeCount: Int = 22
    var bulbCount: Int = 11
    var cornerRadius: CGFloat = 18
    var compact: Bool = false

    private struct Flake {
        let seedX: Double
        let seedY: Double
        let radius: Double
        let speed: Double
        let swayAmp: Double
        let swayFreq: Double
        let spinSpeed: Double
        let phase: Double
        let opacity: Double
        let isCrystal: Bool
    }

    private let flakes: [Flake]

    private static let bulbColors: [Color] = [
        Color(red: 0.95, green: 0.24, blue: 0.34),  // Candy berry red
        Color(red: 0.98, green: 0.72, blue: 0.16),  // Warm honey gold
        Color(red: 0.16, green: 0.76, blue: 0.44),  // Mint pine green
        Color(red: 0.28, green: 0.68, blue: 0.98),  // Winter sky blue
        Color(red: 0.96, green: 0.44, blue: 0.68)   // Sugarplum pink
    ]

    init(flakeCount: Int = 22, bulbCount: Int = 11, cornerRadius: CGFloat = 18, compact: Bool = false) {
        self.flakeCount = flakeCount
        self.bulbCount = bulbCount
        self.cornerRadius = cornerRadius
        self.compact = compact

        var generated: [Flake] = []
        generated.reserveCapacity(flakeCount)
        for i in 0..<flakeCount {
            let fi = Double(i + 1)
            let sx = Self.hash(fi * 12.9898)
            let sy = Self.hash(fi * 78.233)
            let sizeFactor = Self.hash(fi * 37.719)
            let speedFactor = Self.hash(fi * 93.173)
            let swayFactor = Self.hash(fi * 51.317)

            let isCrystal = (i % 2 == 0)
            generated.append(
                Flake(
                    seedX: sx,
                    seedY: sy,
                    radius: isCrystal
                        ? ((compact ? 2.6 : 3.2) + sizeFactor * (compact ? 2.0 : 2.6))
                        : ((compact ? 1.5 : 1.8) + sizeFactor * 1.4),
                    speed: 0.065 + speedFactor * 0.10,
                    swayAmp: 4.5 + swayFactor * 9.0,
                    swayFreq: 0.65 + sizeFactor * 1.0,
                    spinSpeed: (i % 2 == 0 ? 1 : -1) * (0.4 + sizeFactor * 0.8),
                    phase: sx * .pi * 2.0,
                    opacity: 0.52 + sizeFactor * 0.36,
                    isCrystal: isCrystal
                )
            )
        }
        self.flakes = generated
    }

    private static func hash(_ value: Double) -> Double {
        let s = sin(value) * 43758.5453
        return s - floor(s)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                drawSnowflakes(in: &ctx, size: size, time: t)
                drawHangingOrnaments(in: &ctx, size: size, time: t)
                drawCornerHolly(in: &ctx, size: size, time: t)
                drawFairyLights(in: &ctx, size: size, time: t)
                drawStarSparkles(in: &ctx, size: size, time: t)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .allowsHitTesting(false)
    }

    // MARK: - Crisp Icy-Blue Crystal Snowflakes

    private func drawSnowflakes(in ctx: inout GraphicsContext, size: CGSize, time t: Double) {
        let w = size.width
        let h = size.height
        guard w > 0, h > 0 else { return }

        let crystalTint = Color(red: 0.34, green: 0.60, blue: 0.90)
        let dotTint = Color(red: 0.42, green: 0.66, blue: 0.92)

        for flake in flakes {
            let yProgress = (flake.seedY + t * flake.speed).truncatingRemainder(dividingBy: 1.0)
            let y = yProgress * (h + 16) - 8
            let x = flake.seedX * w + sin(t * flake.swayFreq + flake.phase) * flake.swayAmp
            let twinkle = 0.80 + 0.20 * sin(t * 2.1 + flake.phase)
            let alpha = flake.opacity * twinkle

            if flake.isCrystal {
                let angle = t * flake.spinSpeed + flake.phase
                var crystal = Path()
                let r = flake.radius
                // 3 intersecting axes = 6-pointed snowflake crystal
                for axis in 0..<3 {
                    let a = angle + Double(axis) * (.pi / 3.0)
                    let dx = cos(a) * r
                    let dy = sin(a) * r
                    crystal.move(to: CGPoint(x: x - dx, y: y - dy))
                    crystal.addLine(to: CGPoint(x: x + dx, y: y + dy))

                    // Tiny side branches on larger crystals
                    if r >= 3.8 {
                        let branchStart = 0.58
                        let branchLen = r * 0.34
                        for dir in [-1.0, 1.0] {
                            let bx = x + dx * branchStart * dir
                            let by = y + dy * branchStart * dir
                            for side in [-0.65, 0.65] {
                                let ba = a + side + (dir < 0 ? .pi : 0)
                                crystal.move(to: CGPoint(x: bx, y: by))
                                crystal.addLine(to: CGPoint(x: bx + cos(ba) * branchLen, y: by + sin(ba) * branchLen))
                            }
                        }
                    }
                }
                ctx.stroke(crystal, with: .color(crystalTint.opacity(alpha * 0.72)), lineWidth: 1.05)

                // Bright snowy center sparkle
                let cR: CGFloat = 1.0
                ctx.fill(
                    Path(ellipseIn: CGRect(x: x - cR, y: y - cR, width: cR * 2, height: cR * 2)),
                    with: .color(.white.opacity(alpha * 0.95))
                )
            } else {
                // Soft frosty sky-blue snow dot with crisp center
                let rect = CGRect(x: x - flake.radius, y: y - flake.radius, width: flake.radius * 2, height: flake.radius * 2)
                ctx.fill(Path(ellipseIn: rect), with: .color(dotTint.opacity(alpha * 0.52)))
                let innerR = flake.radius * 0.55
                ctx.fill(
                    Path(ellipseIn: CGRect(x: x - innerR, y: y - innerR, width: innerR * 2, height: innerR * 2)),
                    with: .color(.white.opacity(alpha * 0.85))
                )
            }
        }
    }

    // MARK: - Gently Swaying Hanging Ornaments on the Sides

    private func drawHangingOrnaments(in ctx: inout GraphicsContext, size: CGSize, time t: Double) {
        let w = size.width
        let h = size.height
        guard w > 120, h > 50 else { return }

        if compact {
            // Compact mini-player: one dainty ornament tucked on the far-right edge & one tiny gold charm on far-left
            drawOrnament(
                in: &ctx,
                anchor: CGPoint(x: w - 12, y: 4),
                stringLength: 14,
                radius: 5.5,
                swayAngle: sin(t * 1.45) * 0.11,
                bodyColors: [Color(red: 0.98, green: 0.36, blue: 0.48), Color(red: 0.84, green: 0.16, blue: 0.30)],
                stripeColor: Color(red: 1.0, green: 0.88, blue: 0.48),
                opacity: 0.86
            )

            drawOrnament(
                in: &ctx,
                anchor: CGPoint(x: 10, y: 4),
                stringLength: 11,
                radius: 4.5,
                swayAngle: sin(t * 1.25 + 1.4) * 0.10,
                bodyColors: [Color(red: 1.0, green: 0.86, blue: 0.42), Color(red: 0.92, green: 0.64, blue: 0.18)],
                stripeColor: .white.opacity(0.85),
                opacity: 0.82
            )
        } else {
            // Full dropdown popover: pair of cute swaying ornaments framing left & right sides
            drawOrnament(
                in: &ctx,
                anchor: CGPoint(x: w - 16, y: 5),
                stringLength: 26,
                radius: 7.5,
                swayAngle: sin(t * 1.35) * 0.09,
                bodyColors: [Color(red: 0.98, green: 0.34, blue: 0.46), Color(red: 0.82, green: 0.14, blue: 0.28)],
                stripeColor: Color(red: 1.0, green: 0.88, blue: 0.50),
                opacity: 0.88
            )

            drawOrnament(
                in: &ctx,
                anchor: CGPoint(x: w - 33, y: 5),
                stringLength: 16,
                radius: 5.2,
                swayAngle: sin(t * 1.55 + 1.1) * 0.11,
                bodyColors: [Color(red: 0.36, green: 0.86, blue: 0.62), Color(red: 0.14, green: 0.64, blue: 0.40)],
                stripeColor: .white.opacity(0.85),
                opacity: 0.82
            )

            drawOrnament(
                in: &ctx,
                anchor: CGPoint(x: 15, y: 5),
                stringLength: 20,
                radius: 6.2,
                swayAngle: sin(t * 1.2 + 2.3) * 0.09,
                bodyColors: [Color(red: 1.0, green: 0.86, blue: 0.44), Color(red: 0.92, green: 0.64, blue: 0.18)],
                stripeColor: Color(red: 1.0, green: 0.96, blue: 0.84),
                opacity: 0.84
            )
        }
    }

    private func drawOrnament(
        in ctx: inout GraphicsContext,
        anchor: CGPoint,
        stringLength: CGFloat,
        radius: CGFloat,
        swayAngle: Double,
        bodyColors: [Color],
        stripeColor: Color,
        opacity: Double
    ) {
        let sinA = CGFloat(sin(swayAngle))
        let cosA = CGFloat(cos(swayAngle))

        let capCenter = CGPoint(
            x: anchor.x + sinA * stringLength,
            y: anchor.y + cosA * stringLength
        )
        let ballCenter = CGPoint(
            x: anchor.x + sinA * (stringLength + radius),
            y: anchor.y + cosA * (stringLength + radius)
        )

        // Fine gold hanging thread
        var thread = Path()
        thread.move(to: anchor)
        thread.addLine(to: capCenter)
        ctx.stroke(
            thread,
            with: .color(Color(red: 0.78, green: 0.60, blue: 0.28).opacity(0.55 * opacity)),
            lineWidth: 0.9
        )

        // Tiny golden cap
        let capW = radius * 0.62
        let capH = radius * 0.36
        let capRect = CGRect(x: capCenter.x - capW / 2, y: capCenter.y - capH / 2, width: capW, height: capH)
        ctx.fill(
            Path(roundedRect: capRect, cornerRadius: 1.2),
            with: .color(Color(red: 0.92, green: 0.74, blue: 0.30).opacity(opacity))
        )

        // Soft drop shadow behind bauble
        let shadowRect = CGRect(
            x: ballCenter.x - radius + 0.8,
            y: ballCenter.y - radius + 1.4,
            width: radius * 2,
            height: radius * 2
        )
        ctx.fill(Path(ellipseIn: shadowRect), with: .color(.black.opacity(0.10 * opacity)))

        // Glossy ornament body
        let ballRect = CGRect(
            x: ballCenter.x - radius,
            y: ballCenter.y - radius,
            width: radius * 2,
            height: radius * 2
        )
        ctx.fill(
            Path(ellipseIn: ballRect),
            with: .radialGradient(
                Gradient(colors: bodyColors.map { $0.opacity(opacity) }),
                center: CGPoint(x: ballCenter.x - radius * 0.3, y: ballCenter.y - radius * 0.3),
                startRadius: 0.5,
                endRadius: radius * 1.2
            )
        )

        // Delicate decorative zigzag/band across middle
        var band = Path()
        band.move(to: CGPoint(x: ballCenter.x - radius * 0.88, y: ballCenter.y))
        band.addQuadCurve(
            to: CGPoint(x: ballCenter.x + radius * 0.88, y: ballCenter.y),
            control: CGPoint(x: ballCenter.x, y: ballCenter.y + radius * 0.28)
        )
        ctx.stroke(band, with: .color(stripeColor.opacity(0.65 * opacity)), lineWidth: 1.0)

        // Specular glossy highlight dot
        let hiR = radius * 0.28
        let hiRect = CGRect(
            x: ballCenter.x - radius * 0.42 - hiR,
            y: ballCenter.y - radius * 0.38 - hiR,
            width: hiR * 2,
            height: hiR * 2
        )
        ctx.fill(Path(ellipseIn: hiRect), with: .color(.white.opacity(0.68 * opacity)))
    }

    // MARK: - Cute Holly Leaves & Berries Corner Accent

    private func drawCornerHolly(in ctx: inout GraphicsContext, size: CGSize, time t: Double) {
        let w = size.width
        let h = size.height
        guard w > 120, h > 60 else { return }

        // Nestled neatly in bottom-right corner on compact, and bottom-left + bottom-right on popover
        let scale: CGFloat = compact ? 0.78 : 1.0
        let sway = sin(t * 1.1) * 0.04

        drawHollyCluster(
            in: &ctx,
            center: CGPoint(x: w - (compact ? 14 : 18), y: h - (compact ? 11 : 14)),
            scale: scale,
            rotation: -0.25 + sway
        )

        if !compact {
            drawHollyCluster(
                in: &ctx,
                center: CGPoint(x: 18, y: h - 14),
                scale: 0.9,
                rotation: 0.35 - sway
            )
        }
    }

    private func drawHollyCluster(in ctx: inout GraphicsContext, center: CGPoint, scale: CGFloat, rotation: Double) {
        ctx.drawLayer { layer in
            layer.translateBy(x: center.x, y: center.y)
            layer.rotate(by: .radians(rotation))
            layer.scaleBy(x: scale, y: scale)

            let leafColor1 = Color(red: 0.16, green: 0.64, blue: 0.38).opacity(0.72)
            let leafColor2 = Color(red: 0.24, green: 0.74, blue: 0.46).opacity(0.68)

            // Left leaf
            var leftLeaf = Path()
            leftLeaf.move(to: .zero)
            leftLeaf.addQuadCurve(to: CGPoint(x: -11, y: -3), control: CGPoint(x: -6, y: -7))
            leftLeaf.addQuadCurve(to: .zero, control: CGPoint(x: -5, y: 2))
            layer.fill(leftLeaf, with: .color(leafColor1))

            // Right/up leaf
            var rightLeaf = Path()
            rightLeaf.move(to: .zero)
            rightLeaf.addQuadCurve(to: CGPoint(x: 3, y: -11), control: CGPoint(x: 7, y: -6))
            rightLeaf.addQuadCurve(to: .zero, control: CGPoint(x: -2, y: -5))
            layer.fill(rightLeaf, with: .color(leafColor2))

            // Trio of glossy ruby holly berries
            let berryOffsets: [CGPoint] = [
                CGPoint(x: -1.8, y: -0.5),
                CGPoint(x: 1.8, y: -1.4),
                CGPoint(x: 0.4, y: 1.8)
            ]
            for pt in berryOffsets {
                let r: CGFloat = 2.1
                layer.fill(
                    Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)),
                    with: .color(Color(red: 0.92, green: 0.20, blue: 0.32).opacity(0.88))
                )
                layer.fill(
                    Path(ellipseIn: CGRect(x: pt.x - 0.9, y: pt.y - 1.0, width: 1.1, height: 1.1)),
                    with: .color(.white.opacity(0.72))
                )
            }
        }
    }

    // MARK: - Twinkling Fairy Lights Garland

    private func drawFairyLights(in ctx: inout GraphicsContext, size: CGSize, time t: Double) {
        let w = size.width
        guard w > 40, bulbCount >= 2 else { return }

        let insetX: CGFloat = 14
        let usableW = w - insetX * 2
        let wireY: CGFloat = compact ? 3.5 : 5.0
        let sag: CGFloat = compact ? 4.5 : 7.0

        var wire = Path()
        let segments = max(2, bulbCount - 1)
        let segW = usableW / CGFloat(segments)
        wire.move(to: CGPoint(x: insetX, y: wireY))
        for i in 0..<segments {
            let x0 = insetX + CGFloat(i) * segW
            let x1 = x0 + segW
            let midX = (x0 + x1) / 2
            wire.addQuadCurve(
                to: CGPoint(x: x1, y: wireY),
                control: CGPoint(x: midX, y: wireY + sag)
            )
        }
        ctx.stroke(
            wire,
            with: .color(Color(red: 0.58, green: 0.42, blue: 0.36).opacity(0.36)),
            lineWidth: 1.0
        )

        for i in 0..<bulbCount {
            let frac = CGFloat(i) / CGFloat(max(1, bulbCount - 1))
            let x = insetX + frac * usableW
            let sagOffset: CGFloat = (i % 2 == 1) ? sag * 0.55 : 0.8
            let y = wireY + sagOffset + (compact ? 2.2 : 2.8)

            let color = Self.bulbColors[i % Self.bulbColors.count]
            let phase = Double(i) * 0.95
            let pulse = 0.55 + 0.45 * (0.5 + 0.5 * sin(t * 2.8 + phase))

            let glowR: CGFloat = (compact ? 7.2 : 9.5) * CGFloat(0.85 + 0.25 * pulse)
            let glowRect = CGRect(x: x - glowR, y: y - glowR, width: glowR * 2, height: glowR * 2)
            ctx.fill(
                Path(ellipseIn: glowRect),
                with: .radialGradient(
                    Gradient(colors: [
                        color.opacity(0.55 * pulse),
                        color.opacity(0.16 * pulse),
                        .clear
                    ]),
                    center: CGPoint(x: x, y: y),
                    startRadius: 0.5,
                    endRadius: glowR
                )
            )

            let bulbR: CGFloat = compact ? 2.3 : 2.8
            let bulbRect = CGRect(x: x - bulbR, y: y - bulbR, width: bulbR * 2, height: bulbR * 2)
            ctx.fill(Path(ellipseIn: bulbRect), with: .color(color.opacity(0.82 + 0.18 * pulse)))

            let specR: CGFloat = bulbR * 0.45
            let specRect = CGRect(x: x - specR - 0.3, y: y - specR - 0.3, width: specR * 2, height: specR * 2)
            ctx.fill(Path(ellipseIn: specRect), with: .color(.white.opacity(0.85 * pulse)))
        }
    }

    // MARK: - Ambient Floating Golden Sparkles

    private func drawStarSparkles(in ctx: inout GraphicsContext, size: CGSize, time t: Double) {
        let positions: [(CGFloat, CGFloat, Double)] = [
            (0.14, 0.74, 0.3),
            (0.86, 0.34, 1.9),
            (0.50, 0.22, 3.4),
            (0.76, 0.76, 4.7)
        ]

        for (fx, fy, offset) in positions {
            let glow = max(0, sin(t * 1.9 + offset))
            let alpha = pow(glow, 3) * 0.85
            guard alpha > 0.04 else { continue }

            let cx = size.width * fx
            let cy = size.height * fy
            let arm: CGFloat = (compact ? 3.5 : 4.8) * CGFloat(0.6 + 0.4 * glow)

            var star = Path()
            star.move(to: CGPoint(x: cx - arm, y: cy))
            star.addLine(to: CGPoint(x: cx + arm, y: cy))
            star.move(to: CGPoint(x: cx, y: cy - arm))
            star.addLine(to: CGPoint(x: cx, y: cy + arm))

            ctx.stroke(
                star,
                with: .color(Color(red: 0.94, green: 0.64, blue: 0.14).opacity(alpha)),
                lineWidth: 1.05
            )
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
                    Color(red: 0.90, green: 0.96, blue: 1.0).opacity(0.82),   // Soft icy winter sky
                    Color(red: 0.99, green: 0.96, blue: 0.97).opacity(0.84),  // Warm snow cream
                    Color(red: 1.0, green: 0.89, blue: 0.93).opacity(0.82)    // Sweet frosted blush
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [
                    Color(red: 0.83, green: 0.97, blue: 0.90).opacity(0.42),  // Subtle mint-pine glow
                    .clear
                ],
                center: .bottomLeading,
                startRadius: 4,
                endRadius: 170
            )

            RadialGradient(
                colors: [
                    Color(red: 1.0, green: 0.93, blue: 0.76).opacity(0.35),   // Cozy warm fairy-light shimmer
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
