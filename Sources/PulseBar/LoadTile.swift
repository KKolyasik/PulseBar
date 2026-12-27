import SwiftUI
import PulseCore

struct LoadTile: View {
    let metric: Metric
    let reading: Reading
    let history: History
    @State private var hoverSecond: Int?

    private var isCPU: Bool { metric == .cpu }
    private var color: Color { metric.tint }
    private func value(_ r: Reading) -> Double? { isCPU ? r.cpu : r.gpu }
    private func temperature(_ r: Reading) -> Double? { isCPU ? r.cpuTemperature : r.gpuTemperature }

    private var focus: Reading? {
        guard let hoverSecond else { return nil }
        let target = reading.time - Double(hoverSecond)
        guard let first = history.samples.first, target >= first.time - 0.5 else { return nil }
        return history.samples.min { abs($0.time - target) < abs($1.time - target) }
    }

    var body: some View {
        let current = focus ?? reading
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: metric.symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(color)
                Text(isCPU ? "CPU" : "GPU")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                HStack(spacing: 3) {
                    Image(systemName: "thermometer.medium").font(.system(size: 11, weight: .medium))
                    Text(Format.temperature(temperature(current)))
                        .font(.system(size: 12, weight: .medium)).monospacedDigit()
                }
                .foregroundStyle(.secondary)
                .help((isCPU ? Metric.cpuTemperature : .gpuTemperature).explanation)
            }
            .padding(.top, 12)
            .padding(.horizontal, 13)

            HStack(alignment: .firstTextBaseline, spacing: 1) {
                if let number = value(current) {
                    Text("\(Int(number.rounded()))").font(.system(size: 28, weight: .semibold, design: .rounded))
                    Text("%").font(.system(size: 17, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
                } else {
                    Text("—").font(.system(size: 28, weight: .semibold, design: .rounded))
                }
                Spacer(minLength: 2)
                if let focus {
                    let seconds = max(0, Int((reading.time - focus.time).rounded()))
                    Text(seconds == 0 ? "сейчас" : "−\(seconds) с")
                        .font(.callout).foregroundStyle(color)
                }
            }
            .monospacedDigit()
            .padding(.top, 3)
            .padding(.horizontal, 13)

            GeometryReader { geometry in
                let selected = focus
                Canvas { context, size in
                    let range = max(1, size.width - 6)
                    let height = max(1, size.height - 9)
                    let baseline = size.height - 5
                    let hue = color
                    func point(_ item: Reading, level: Double) -> CGPoint {
                        CGPoint(x: 3 + range * (1 - (reading.time - item.time) / History.duration),
                                y: baseline - height * level / 100)
                    }

                    for fraction in [0.0, 0.5, 1.0] {
                        let y = baseline - fraction * height
                        var line = Path()
                        line.move(to: CGPoint(x: 0, y: y))
                        line.addLine(to: CGPoint(x: size.width, y: y))
                        context.stroke(line, with: .color(Color.secondary.opacity(0.24)),
                                       style: StrokeStyle(lineWidth: 0.6, dash: [2, 3]))
                    }
                    var points: [CGPoint] = []
                    func renderSegment() {
                        guard let first = points.first, let last = points.last else { return }
                        var path = Path()
                        path.addLines(points)
                        var fill = path
                        fill.addLine(to: CGPoint(x: last.x, y: size.height))
                        fill.addLine(to: CGPoint(x: first.x, y: size.height))
                        fill.closeSubpath()
                        context.fill(fill, with: .linearGradient(
                            Gradient(colors: [hue.opacity(0.28), hue.opacity(0.03)]),
                            startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                        context.stroke(path, with: .color(hue),
                                       style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                        points.removeAll(keepingCapacity: true)
                    }
                    for item in history.samples {
                        if let number = value(item) {
                            points.append(point(item, level: number))
                        } else {
                            renderSegment()
                        }
                    }
                    renderSegment()
                    let marker = selected ?? reading
                    if let level = value(marker) {
                        let position = point(marker, level: level)
                        if selected != nil {
                            context.fill(Path(CGRect(x: position.x - 0.5, y: 0, width: 1, height: size.height)),
                                         with: .color(hue.opacity(0.6)))
                        }
                        let radius: CGFloat = selected == nil ? 2.5 : 3.5
                        context.fill(Path(ellipseIn: CGRect(x: position.x - radius, y: position.y - radius,
                                                            width: radius * 2, height: radius * 2)),
                                     with: .color(hue))
                    }
                }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let p):
                        let fraction = min(1, max(0, (p.x - 3) / max(1, geometry.size.width - 6)))
                        let second = Int(((1 - fraction) * History.duration).rounded())
                        if hoverSecond != second { hoverSecond = second }
                    case .ended: hoverSecond = nil
                    }
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 124)
        .background(LinearGradient(colors: [color.opacity(0.015), color.opacity(0.065)],
                                   startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .tile()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(metric.title)
        .accessibilityValue(Format.percent(value(reading)) + ", " + Format.temperature(temperature(reading)))
        .help(metric.explanation + " График за последнюю минуту.")
    }
}
