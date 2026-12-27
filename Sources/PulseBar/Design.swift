import SwiftUI
import PulseCore

enum Palette {
    static let teal = adaptive(0x007f73, 0x55e0cb)
    static let violet = adaptive(0x7550da, 0xb8a0ff)
    static let blue = adaptive(0x256fce, 0x74b9ff)
    static let green = adaptive(0x32824a, 0x75d697)
    static let amber = adaptive(0xb95a00, 0xffb966)
    static let tile = adaptive(0xffffff, 0x44464b)
    static let surface = adaptive(0xf2f4f6, 0x202125)

    private static func adaptive(_ light: Int, _ dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let hex = isDark ? dark : light
            return NSColor(srgbRed: CGFloat(hex >> 16) / 255,
                           green: CGFloat(hex >> 8 & 255) / 255,
                           blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
    }
}

extension Metric {
    var tint: Color {
        switch self {
        case .cpu, .cpuTemperature, .incoming: Palette.teal
        case .gpu, .gpuTemperature, .outgoing: Palette.violet
        case .memory, .fans, .freeSpace, .swap: Palette.blue
        case .battery, .batteryTemperature: Palette.green
        case .power: Palette.amber
        }
    }
}

struct Surface: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    var radius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(Palette.tile.opacity(scheme == .dark ? 0.52 : 0.84), in: shape)
            .overlay(shape.strokeBorder(.primary.opacity(contrast == .increased ? 0.30 : 0.08), lineWidth: 0.7))
    }
}

extension View {
    func tile(radius: CGFloat = 15) -> some View { modifier(Surface(radius: radius)) }
}

struct PulseMark: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let points: [(CGFloat, CGFloat)] = [
                (0.13, 0.53), (0.30, 0.53), (0.42, 0.205), (0.57, 0.795), (0.70, 0.455), (0.865, 0.455)
            ]
            var path = Path()
            path.addLines(points.map { CGPoint(x: $0.0 * w, y: $0.1 * w) })
            context.stroke(path, with: .linearGradient(Gradient(colors: [.white, Color(red: 0.29, green: 1, blue: 0.82)]),
                           startPoint: .zero, endPoint: CGPoint(x: w, y: w)),
                           style: StrokeStyle(lineWidth: w * 0.081, lineCap: .round, lineJoin: .round))
        }
        .background(LinearGradient(colors: [Color(red: 0.05, green: 0.51, blue: 0.53),
                                            Color(red: 0.02, green: 0.16, blue: 0.24)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .frame(width: 36, height: 36)
        .accessibilityHidden(true)
    }
}

struct CircleAction: View {
    let symbol: String
    let label: String
    var active = false
    var action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(active ? Palette.teal : .primary)
                .frame(width: 28, height: 28)
                .background((active ? Palette.teal : Color.primary).opacity(hover || active ? 0.13 : 0.055),
                            in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .help(label)
        .onHover { hover = $0 }
    }
}

struct CaptionLabel: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
            .tracking(0.45)
    }
}
