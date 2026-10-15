// Renders the Quench app icon (macOS squircle, teal→blue gradient, glossy droplet) and builds AppIcon.icns.
// Usage: swift packaging/make_icon.swift <output-dir>   (writes AppIcon.iconset/ and AppIcon.icns)
import AppKit

func render(size: Int) -> Data {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: s / 1024, y: s / 1024)
    let cs = CGColorSpaceCreateDeviceRGB()

    // Icon body: Apple grid (824 pt squircle inside the 1024 canvas), with soft drop shadow.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let squircle = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 28, color: CGColor(gray: 0, alpha: 0.35))
    ctx.addPath(squircle); ctx.setFillColor(CGColor(red: 0.1, green: 0.4, blue: 0.85, alpha: 1)); ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(squircle); ctx.clip()
    let bg = CGGradient(colorsSpace: cs, colors: [CGColor(red: 0.22, green: 0.85, blue: 0.78, alpha: 1),
                                                  CGColor(red: 0.13, green: 0.50, blue: 0.93, alpha: 1),
                                                  CGColor(red: 0.10, green: 0.30, blue: 0.78, alpha: 1)] as CFArray,
                        locations: [0, 0.55, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 160, y: 924), end: CGPoint(x: 864, y: 100), options: [])

    // Soft light bloom, top-left.
    let bloom = CGGradient(colorsSpace: cs, colors: [CGColor(gray: 1, alpha: 0.35), CGColor(gray: 1, alpha: 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(bloom, startCenter: CGPoint(x: 320, y: 820), startRadius: 0,
                           endCenter: CGPoint(x: 320, y: 820), endRadius: 520, options: [])

    // Ripple rings under the droplet.
    for (i, r) in [CGFloat(270), 340, 410].enumerated() {
        ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.20 - CGFloat(i) * 0.05))
        ctx.setLineWidth(10)
        ctx.strokeEllipse(in: CGRect(x: 512 - r, y: 330 - r * 0.30, width: r * 2, height: r * 0.60))
    }

    // Droplet.
    let drop = CGMutablePath()
    drop.move(to: CGPoint(x: 512, y: 810))
    drop.addCurve(to: CGPoint(x: 730, y: 420), control1: CGPoint(x: 560, y: 715), control2: CGPoint(x: 730, y: 590))
    drop.addCurve(to: CGPoint(x: 512, y: 205), control1: CGPoint(x: 730, y: 300), control2: CGPoint(x: 632, y: 205))
    drop.addCurve(to: CGPoint(x: 294, y: 420), control1: CGPoint(x: 392, y: 205), control2: CGPoint(x: 294, y: 300))
    drop.addCurve(to: CGPoint(x: 512, y: 810), control1: CGPoint(x: 294, y: 590), control2: CGPoint(x: 464, y: 715))
    drop.closeSubpath()

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 34, color: CGColor(red: 0, green: 0.1, blue: 0.4, alpha: 0.45))
    ctx.addPath(drop); ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(drop); ctx.clip()
    let dropGrad = CGGradient(colorsSpace: cs, colors: [CGColor(gray: 1, alpha: 1),
                                                        CGColor(red: 0.80, green: 0.95, blue: 1.0, alpha: 1)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(dropGrad, start: CGPoint(x: 400, y: 810), end: CGPoint(x: 640, y: 205), options: [])
    // Glass highlight.
    ctx.setFillColor(CGColor(gray: 1, alpha: 0.95))
    ctx.fillEllipse(in: CGRect(x: 365, y: 360, width: 70, height: 175))
    ctx.setFillColor(CGColor(gray: 1, alpha: 0.9))
    ctx.fillEllipse(in: CGRect(x: 372, y: 300, width: 38, height: 38))
    ctx.restoreGState()
    ctx.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
let iconset = out.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

for base in [16, 32, 128, 256, 512] {
    try render(size: base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try render(size: base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
try render(size: 1024).write(to: out.appendingPathComponent("AppIcon-1024.png"))

let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", out.appendingPathComponent("AppIcon.icns").path]
try p.run(); p.waitUntilExit()
print(p.terminationStatus == 0 ? "wrote \(out.path)/AppIcon.icns" : "iconutil failed")
