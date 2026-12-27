import AppKit

// Generate every resolution independently for a crisp Finder and Spotlight icon.
let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: r, green: g, blue: b, alpha: a)
}

func icon(_ pixels: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                 bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                 colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = NSSize(width: 1024, height: 1024)
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    let rect = NSRect(x: 100, y: 100, width: 824, height: 824)
    let tile = NSBezierPath(roundedRect: rect, xRadius: 187, yRadius: 187)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowBlurRadius = 35
    shadow.shadowOffset = NSSize(width: 0, height: -22)
    shadow.shadowColor = rgb(0, 0.08, 0.13, 0.37)
    shadow.set()
    rgb(0.05, 0.19, 0.27).setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    tile.addClip()
    NSGradient(colors: [rgb(0.06,0.65,0.65), rgb(0.02,0.35,0.41), rgb(0.02,0.13,0.23)])!
        .draw(in: rect, angle: -55)
    if pixels >= 64 {
        let rim = NSBezierPath(roundedRect: rect.insetBy(dx: 5, dy: 5), xRadius: 182, yRadius: 182)
        rim.lineWidth = 10
        NSColor.white.withAlphaComponent(0.16).setStroke()
        rim.stroke()
    }
    let path = NSBezierPath()
    path.move(to: .init(x: 216, y: 490))
    for (x,y) in [(350,490),(444,756),(573,264),(682,552),(811,552)] {
        path.line(to: CGPoint(x: x, y: y))
    }
    path.lineWidth = pixels <= 32 ? 84 : 68
    path.lineJoinStyle = .round
    path.lineCapStyle = .round
    NSGraphicsContext.saveGraphicsState()
    let glow = NSShadow()
    glow.shadowColor = rgb(0.06, 0.98, 0.84, 0.62)
    glow.shadowBlurRadius = 60
    glow.set()
    rgb(0.55, 1, 0.88).setStroke()
    path.stroke()
    NSGraphicsContext.restoreGraphicsState()
    context.cgContext.addPath(path.cgPath)
    context.cgContext.setLineCap(.round)
    context.cgContext.setLineJoin(.round)
    context.cgContext.setLineWidth(path.lineWidth)
    context.cgContext.replacePathWithStrokedPath()
    context.cgContext.clip()
    NSGradient(colors: [.white, rgb(0.65,1,0.94), rgb(0.19,1,0.79)])!.draw(in: rect, angle: -28)
    NSGraphicsContext.restoreGraphicsState()
    bitmap.size = NSSize(width: pixels, height: pixels)
    return bitmap.representation(using: .png, properties: [:])!
}

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let filename = "icon_\(points)x\(points)" + (scale == 2 ? "@2x" : "") + ".png"
        try icon(points * scale).write(to: folder.appendingPathComponent(filename))
    }
}
