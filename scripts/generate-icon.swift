#!/usr/bin/env swift
import AppKit
import Foundation

// Generates a crisp macOS .iconset directory for ScrollSplit using CoreGraphics.
guard CommandLine.arguments.count == 2 else {
    fputs("Usage: generate-icon.swift <output.iconset>\n", stderr)
    exit(1)
}

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> Data {
    let size = CGFloat(pixelSize)
    let rep = NSBitmapImageRep(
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
    )!

    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    let inset = size * 0.08
    let rect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let cornerRadius = rect.width * 0.225

    // Rounded macOS squircle background with clean indigo-blue gradient
    let bgPath = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
    cg.saveGState()
    cg.addPath(bgPath)
    cg.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let colors = [
        CGColor(red: 0.11, green: 0.15, blue: 0.26, alpha: 1.0),
        CGColor(red: 0.18, green: 0.36, blue: 0.68, alpha: 1.0)
    ] as CFArray
    let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0])!
    cg.drawLinearGradient(
        gradient,
        start: CGPoint(x: rect.minX, y: rect.minY),
        end: CGPoint(x: rect.maxX, y: rect.maxY),
        options: []
    )

    // Subtle divider line down the center representing Split (Trackpad | Mouse)
    cg.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.18))
    cg.setLineWidth(max(1.5, size * 0.012))
    cg.move(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.18))
    cg.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.18))
    cg.strokePath()
    cg.restoreGState()

    // Subtle outer border highlight
    cg.addPath(bgPath)
    cg.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.22))
    cg.setLineWidth(max(1.0, size * 0.015))
    cg.strokePath()

    // Left upward arrow (Trackpad Natural) & Right downward arrow (Mouse Classic)
    let strokeWidth = max(2.0, size * 0.068)
    cg.setLineCap(.round)
    cg.setLineJoin(.round)
    cg.setLineWidth(strokeWidth)

    let leftX = rect.minX + rect.width * 0.30
    let rightX = rect.minX + rect.width * 0.70
    let topY = rect.minY + rect.height * 0.70
    let botY = rect.minY + rect.height * 0.30
    let head = rect.width * 0.12

    // Left arrow pointing UP (mint/cyan accent)
    cg.setStrokeColor(CGColor(red: 0.45, green: 0.92, blue: 0.86, alpha: 1.0))
    cg.move(to: CGPoint(x: leftX, y: botY))
    cg.addLine(to: CGPoint(x: leftX, y: topY))
    cg.move(to: CGPoint(x: leftX - head, y: topY - head))
    cg.addLine(to: CGPoint(x: leftX, y: topY))
    cg.addLine(to: CGPoint(x: leftX + head, y: topY - head))
    cg.strokePath()

    // Right arrow pointing DOWN (crisp white)
    cg.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.96))
    cg.move(to: CGPoint(x: rightX, y: topY))
    cg.addLine(to: CGPoint(x: rightX, y: botY))
    cg.move(to: CGPoint(x: rightX - head, y: botY + head))
    cg.addLine(to: CGPoint(x: rightX, y: botY))
    cg.addLine(to: CGPoint(x: rightX + head, y: botY + head))
    cg.strokePath()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let specs: [(String, Int)] = [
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

for (filename, px) in specs {
    let png = renderIcon(pixelSize: px)
    try png.write(to: outputDir.appendingPathComponent(filename))
}
