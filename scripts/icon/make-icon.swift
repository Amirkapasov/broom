// Draws Broom's app icon from scratch (no SF Symbols or emoji: their licenses don't allow app icons)
// and writes Resources/AppIcon.icns. Usage: swift scripts/icon/make-icon.swift
import AppKit

let size: CGFloat = 1024

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

/// Four-pointed sparkle.
func sparkle(center c: CGPoint, radius r: CGFloat) -> NSBezierPath {
    let p = NSBezierPath()
    let w = r * 0.22
    p.move(to: CGPoint(x: c.x, y: c.y + r))
    p.curve(to: CGPoint(x: c.x + r, y: c.y), controlPoint1: CGPoint(x: c.x + w, y: c.y + w), controlPoint2: CGPoint(x: c.x + w, y: c.y + w))
    p.curve(to: CGPoint(x: c.x, y: c.y - r), controlPoint1: CGPoint(x: c.x + w, y: c.y - w), controlPoint2: CGPoint(x: c.x + w, y: c.y - w))
    p.curve(to: CGPoint(x: c.x - r, y: c.y), controlPoint1: CGPoint(x: c.x - w, y: c.y - w), controlPoint2: CGPoint(x: c.x - w, y: c.y - w))
    p.curve(to: CGPoint(x: c.x, y: c.y + r), controlPoint1: CGPoint(x: c.x - w, y: c.y + w), controlPoint2: CGPoint(x: c.x - w, y: c.y + w))
    p.close()
    return p
}

func drawIcon() {
    let ctx = NSGraphicsContext.current!.cgContext

    // macOS icon grid: 824×824 rounded square inside a 1024 canvas.
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)

    // Soft drop shadow under the tile.
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
    shadow.shadowBlurRadius = 28
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    shadow.set()
    color(0x2A2F8F).setFill()
    shape.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Background: indigo → violet, with a warm glow where the broom sweeps.
    NSGraphicsContext.saveGraphicsState()
    shape.addClip()
    NSGradient(colors: [color(0x2B2F94), color(0x5A2A9C), color(0x8A2F8F)])!.draw(in: tile, angle: -65)
    let glow = NSGradient(colors: [color(0xFF7A45, 0.75), color(0xFF7A45, 0)])!
    glow.draw(fromCenter: CGPoint(x: 330, y: 300), radius: 0, toCenter: CGPoint(x: 330, y: 300), radius: 430, options: [])
    let light = NSGradient(colors: [color(0x6FA8FF, 0.35), color(0x6FA8FF, 0)])!
    light.draw(fromCenter: CGPoint(x: 760, y: 800), radius: 0, toCenter: CGPoint(x: 760, y: 800), radius: 380, options: [])

    // The broom, drawn upright, then tilted so it sweeps towards the bottom-left.
    ctx.saveGState()
    ctx.translateBy(x: 560, y: 520)
    ctx.rotate(by: -0.62)
    ctx.translateBy(x: -512, y: -512)

    // Handle.
    let handle = NSBezierPath(roundedRect: CGRect(x: 488, y: 560, width: 48, height: 360), xRadius: 24, yRadius: 24)
    NSGradient(colors: [color(0xFFF1D6), color(0xE9C99A)])!.draw(in: handle, angle: 0)
    // Bristles: a flared head with a rounded sweep edge.
    let head = NSBezierPath()
    head.move(to: CGPoint(x: 440, y: 548))
    head.line(to: CGPoint(x: 584, y: 548))
    head.curve(to: CGPoint(x: 690, y: 250), controlPoint1: CGPoint(x: 640, y: 470), controlPoint2: CGPoint(x: 690, y: 360))
    head.curve(to: CGPoint(x: 334, y: 250), controlPoint1: CGPoint(x: 600, y: 210), controlPoint2: CGPoint(x: 424, y: 210))
    head.curve(to: CGPoint(x: 440, y: 548), controlPoint1: CGPoint(x: 334, y: 360), controlPoint2: CGPoint(x: 384, y: 470))
    head.close()
    NSGradient(colors: [color(0xFFE066), color(0xFFB02E)])!.draw(in: head, angle: -90)
    // Bristle strands.
    NSGraphicsContext.saveGraphicsState()
    head.addClip()
    color(0xD9861A, 0.55).setStroke()
    for i in 0..<9 {
        let k = CGFloat(i) / 8
        let strand = NSBezierPath()
        strand.lineWidth = 7
        strand.lineCapStyle = .round
        strand.move(to: CGPoint(x: 452 + 120 * k, y: 540))
        strand.line(to: CGPoint(x: 350 + 324 * k, y: 230))
        strand.stroke()
    }
    NSGraphicsContext.restoreGraphicsState()
    // Binding band.
    let band = NSBezierPath(roundedRect: CGRect(x: 426, y: 528, width: 172, height: 58), xRadius: 18, yRadius: 18)
    NSGradient(colors: [color(0xFF7A2E), color(0xE5531A)])!.draw(in: band, angle: -90)
    color(0xFFFFFF, 0.35).setFill()
    NSBezierPath(roundedRect: CGRect(x: 440, y: 566, width: 144, height: 10), xRadius: 5, yRadius: 5).fill()
    ctx.restoreGState()

    // Sparkles where the mess used to be.
    color(0xFFFFFF).setFill()
    sparkle(center: CGPoint(x: 268, y: 330), radius: 78).fill()
    color(0xFFFFFF, 0.9).setFill()
    sparkle(center: CGPoint(x: 360, y: 205), radius: 40).fill()
    color(0xFFFFFF, 0.75).setFill()
    sparkle(center: CGPoint(x: 200, y: 470), radius: 30).fill()

    // Gentle top highlight, like system icons.
    NSGradient(colors: [color(0xFFFFFF, 0.16), color(0xFFFFFF, 0)])!
        .draw(in: CGRect(x: 100, y: 600, width: 824, height: 324), angle: -90)
    NSGraphicsContext.restoreGraphicsState()
}

func render(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: size, height: size)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current!.imageInterpolation = .high
    drawIcon()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon-\(UUID().uuidString).iconset")
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try! render(pixels: base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try! render(pixels: base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
let resources = root.appendingPathComponent("Resources", isDirectory: true)
try! FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
try! render(pixels: 1024).write(to: resources.appendingPathComponent("AppIcon.png"))

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", resources.appendingPathComponent("AppIcon.icns").path]
try! iconutil.run()
iconutil.waitUntilExit()
try? FileManager.default.removeItem(at: iconset)
print(iconutil.terminationStatus == 0 ? "Wrote Resources/AppIcon.icns and Resources/AppIcon.png" : "iconutil failed")
