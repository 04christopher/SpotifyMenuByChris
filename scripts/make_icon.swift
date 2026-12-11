#!/usr/bin/env swift
import AppKit
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: make_icon.swift <output_iconset_dir>\n", stderr)
    exit(1)
}

let iconsetPath = CommandLine.arguments[1]
let fm = FileManager.default
try? fm.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> Data? {
    let size = CGFloat(pixelSize)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    guard let ctx = NSGraphicsContext.current?.cgContext else {
        NSGraphicsContext.restoreGraphicsState()
        return nil
    }

    // Standard macOS app icon squircle inset
    let inset = size * 0.085
    let rect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let cornerRadius = rect.width * 0.225
    let path = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()

    // Refined obsidian-slate Liquid Glass backdrop (clean, modern, non-generic)
    let bgColors = [
        CGColor(red: 0.07, green: 0.08, blue: 0.12, alpha: 1.0),
        CGColor(red: 0.12, green: 0.14, blue: 0.21, alpha: 1.0),
        CGColor(red: 0.17, green: 0.19, blue: 0.28, alpha: 1.0)
    ] as CFArray
    if let bgGrad = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: bgColors,
        locations: [0.0, 0.55, 1.0]
    ) {
        ctx.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: rect.minX, y: rect.minY),
            end: CGPoint(x: rect.maxX, y: rect.maxY),
            options: []
        )
    }

    // Subtle soft atmospheric glass glow in upper-left
    if let glow = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [
            CGColor(red: 0.62, green: 0.78, blue: 1.0, alpha: 0.22),
            CGColor(red: 0.85, green: 0.70, blue: 1.0, alpha: 0.08),
            CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.0)
        ] as CFArray,
        locations: [0.0, 0.48, 1.0]
    ) {
        ctx.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: rect.minX + rect.width * 0.22, y: rect.maxY - rect.height * 0.18),
            startRadius: 0,
            endCenter: CGPoint(x: rect.minX + rect.width * 0.22, y: rect.maxY - rect.height * 0.18),
            endRadius: rect.width * 0.75,
            options: []
        )
    }

    // Top specular glass highlight
    if let hi = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.16),
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
        ] as CFArray,
        locations: [0.0, 1.0]
    ) {
        ctx.drawLinearGradient(
            hi,
            start: CGPoint(x: rect.midX, y: rect.maxY),
            end: CGPoint(x: rect.midX, y: rect.midY),
            options: []
        )
    }
    ctx.restoreGState()

    // Crisp subtle glass rim stroke
    ctx.saveGState()
    ctx.addPath(path)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.20))
    ctx.setLineWidth(max(1.0, size * 0.012))
    ctx.strokePath()
    ctx.restoreGState()

    // Foreground emblem: simple music symbol followed by a bold rounded "C"
    let symPointSize = rect.width * 0.36
    let symConfig = NSImage.SymbolConfiguration(pointSize: symPointSize, weight: .semibold)
    let rawSymbol = NSImage(systemSymbolName: "music.note", accessibilityDescription: nil)?
        .withSymbolConfiguration(symConfig)

    let baseFont = NSFont.systemFont(ofSize: rect.width * 0.42, weight: .bold)
    let roundedDesc = baseFont.fontDescriptor.withDesign(.rounded) ?? baseFont.fontDescriptor
    let cFont = NSFont(descriptor: roundedDesc, size: rect.width * 0.42) ?? baseFont

    let cAttr = NSAttributedString(
        string: "C",
        attributes: [
            .font: cFont,
            .foregroundColor: NSColor.white.withAlphaComponent(0.96)
        ]
    )
    let cSize = cAttr.size()
    let symSize = rawSymbol?.size ?? NSSize(width: rect.width * 0.24, height: rect.width * 0.34)
    let spacing = rect.width * 0.045
    let totalWidth = symSize.width + spacing + cSize.width
    let startX = rect.midX - totalWidth / 2

    if let rawSymbol {
        let tinted = NSImage(size: symSize)
        tinted.lockFocus()
        NSColor.white.withAlphaComponent(0.94).set()
        let symBounds = NSRect(origin: .zero, size: symSize)
        rawSymbol.draw(in: symBounds)
        symBounds.fill(using: .sourceAtop)
        tinted.unlockFocus()

        let symRect = NSRect(
            x: startX,
            y: rect.midY - symSize.height / 2 + rect.height * 0.01,
            width: symSize.width,
            height: symSize.height
        )
        tinted.draw(in: symRect)
    }

    // Optically center the "C" vertically with the music note
    let cOrigin = NSPoint(
        x: startX + symSize.width + spacing,
        y: rect.midY - cSize.height / 2 - rect.height * 0.015
    )
    cAttr.draw(at: cOrigin)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let sizes: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in sizes {
    guard let data = renderIcon(pixelSize: px) else { continue }
    let outURL = URL(fileURLWithPath: iconsetPath).appendingPathComponent(filename)
    try data.write(to: outURL)
}
