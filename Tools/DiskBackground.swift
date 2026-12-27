import AppKit

// Finder positions the two 104 pt icons at (155, 178) and (465, 178).
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let version = CommandLine.arguments[2]
let bounds = NSRect(x: 0, y: 0, width: 620, height: 340)
let ink = NSColor(srgbRed: 0.03, green: 0.20, blue: 0.25, alpha: 1)
let teal = NSColor(srgbRed: 0.00, green: 0.48, blue: 0.45, alpha: 1)

func label(_ text: String, _ y: CGFloat, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color
    ]
    let width = (text as NSString).size(withAttributes: attributes).width
    (text as NSString).draw(at: NSPoint(x: ((620 - width) / 2).rounded(), y: y), withAttributes: attributes)
}

for scale in [1, 2] {
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 620 * scale, pixelsHigh: 340 * scale,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    image.size = bounds.size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
    NSGradient(colors: [NSColor(srgbRed: 0.83, green: 0.96, blue: 0.94, alpha: 1),
                        .white, NSColor(srgbRed: 0.90, green: 0.94, blue: 1, alpha: 1)])!
        .draw(in: bounds, angle: -30)
    label("Пульс", 276, size: 30, weight: .bold, color: ink)
    label("Перетащите «Пульс» в папку «Программы»", 248, size: 16, weight: .medium, color: ink)
    let path = NSBezierPath()
    path.move(to: NSPoint(x: 248, y: 162))
    for (x,y) in [(278,162),(290,185),(306,140),(318,162),(371,162),(357,176)] {
        path.line(to: NSPoint(x: x, y: y))
    }
    path.move(to: NSPoint(x: 371, y: 162))
    path.line(to: NSPoint(x: 357, y: 148))
    path.lineWidth = 4
    path.lineJoinStyle = .round
    path.lineCapStyle = .round
    teal.setStroke()
    path.stroke()
    label("PulseBar  \(version)     ·     Apple Silicon     ·     macOS 14+", 26,
          size: 12, weight: .medium, color: ink.withAlphaComponent(0.72))
    NSGraphicsContext.restoreGraphicsState()
    let name = scale == 1 ? "Install.png" : "Install@2x.png"
    try image.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(name))
}
