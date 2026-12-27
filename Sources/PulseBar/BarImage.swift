import AppKit
import PulseCore

/// Draw a single monochrome status item. AppKit supplies the correct tint
/// for the wallpaper, appearance, and pressed state.
@MainActor
enum BarImage {
    private struct Cell {
        let metric: Metric
        let label: String?
        let value: String

        var symbol: String {
            switch metric {
            case .fans: "fanblades.fill"
            case .batteryTemperature: "battery.75"
            default: metric.symbol
            }
        }
    }

    static func render(_ prefs: Preferences, reading: Reading, page: Int) -> NSImage {
        guard !prefs.selected.isEmpty else { return pulseIcon() }
        let compact = prefs.rows == 2
        let numberFont = NSFont.monospacedDigitSystemFont(
            ofSize: compact ? 10 : 12, weight: compact ? .semibold : .medium)
        let labelFont = NSFont.systemFont(ofSize: compact ? 9 : 10.5, weight: .semibold)
        let gap: CGFloat = compact ? 3 : 4
        let gutter: CGFloat = compact ? 9 : 10
        let iconSize: CGFloat = compact ? 11 : 14
        let labelStyle: [NSAttributedString.Key: Any] = [.font: labelFont, .foregroundColor: NSColor.black]
        let valueStyle: [NSAttributedString.Key: Any] = [.font: numberFont, .foregroundColor: NSColor.black]

        func cells(_ index: Int) -> [[Cell]] {
            let columns = prefs.page(index)
            return columns.enumerated().map { i, column in
                column.enumerated().map { j, metric in
                    let previous = i > 0 ? columns[i - 1][j] : nil
                    let label: String? = switch metric {
                    case .cpu: "CPU"
                    case .gpu: "GPU"
                    case .memory: "RAM"
                    case .cpuTemperature: previous == .cpu ? "" : "CPU"
                    case .gpuTemperature: previous == .gpu ? "" : "GPU"
                    case .swap: "SWP"
                    default: nil
                    }
                    return Cell(metric: metric, label: label,
                                value: metric.value(for: reading, memoryInGB: prefs.memoryInGB,
                                                    bothFans: prefs.bothFans, compact: true))
                }
            }
        }

        func labelWidth(_ cell: Cell) -> CGFloat {
            guard let label = cell.label else { return iconSize }
            return ceil((label as NSString).size(withAttributes: labelStyle).width)
        }

        func width(_ cell: Cell) -> CGFloat {
            let example: String = switch cell.metric {
            case .cpu, .gpu, .battery: "100%"
            case .memory: prefs.memoryInGB ? "99,9ГБ" : "100%"
            case .cpuTemperature, .gpuTemperature, .batteryTemperature: "100°"
            case .fans: prefs.bothFans && (reading.fans?.count ?? 2) > 1 ? "9999/9999" : "9999"
            case .power: "99,9Вт"
            case .freeSpace: "999ГБ"
            case .swap: "1023МБ"
            case .incoming, .outgoing: "999МБ"
            }
            let label = labelWidth(cell)
            let value = max((example as NSString).size(withAttributes: valueStyle).width,
                            (cell.value as NSString).size(withAttributes: valueStyle).width)
            return label + (label > 0 ? gap : 0) + ceil(value)
        }

        // Reserve enough room for every page, so neighbouring menu items never
        // move as the values change or as the next group appears.
        let pages = (0..<prefs.pageCount).map(cells)
        let measures = pages.map { columns in columns.map { $0.map(width).max() ?? 0 } }
        let totals = measures.map { $0.reduce(0, +) + CGFloat($0.count - 1) * gutter }
        let size = NSSize(width: (totals.max() ?? 0) + 2, height: 22)
        let index = max(0, page) % pages.count
        let shown = pages[index]
        let widths = measures[index]
        return draw(size) {
            var x = (size.width - totals[index]) / 2
            for (i, column) in shown.enumerated() {
                if i > 0 {
                    NSColor.black.withAlphaComponent(0.28).setFill()
                    NSRect(x: x - gutter / 2, y: compact ? 3 : 5, width: 0.5, height: compact ? 16 : 12).fill()
                }
                for (j, cell) in column.enumerated() {
                    let y: CGFloat = column.count == 1 ? 11 : (j == 0 ? 16.5 : 5.5)
                    let valueWidth = (cell.value as NSString).size(withAttributes: valueStyle).width
                    let padding = cell.label == nil
                        ? max(0, (widths[i] - iconSize - gap - valueWidth) / 2) : 0
                    if let label = cell.label {
                        text(label, at: x, center: y, style: labelStyle)
                    } else if let symbol = NSImage(systemSymbolName: cell.symbol, accessibilityDescription: nil)?
                        .withSymbolConfiguration(.init(pointSize: iconSize, weight: .medium)) {
                        let scale = min(iconSize / symbol.size.width, (compact ? 10 : 14) / symbol.size.height)
                        let w = symbol.size.width * scale, h = symbol.size.height * scale
                        symbol.draw(in: NSRect(x: x + padding + (iconSize - w) / 2, y: y - h / 2, width: w, height: h))
                    }
                    text(cell.value, at: x + widths[i] - valueWidth - padding, center: y, style: valueStyle)
                }
                x += widths[i] + gutter
            }
        }
    }

    private static func text(_ string: String, at x: CGFloat, center y: CGFloat,
                             style: [NSAttributedString.Key: Any]) {
        let value = string as NSString
        let height = value.size(withAttributes: style).height
        value.draw(at: NSPoint(x: (x * 2).rounded() / 2, y: ((y - height / 2) * 2).rounded() / 2),
                   withAttributes: style)
    }

    private static func draw(_ size: NSSize, shape: () -> Void) -> NSImage {
        let result = NSImage(size: size)
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil,
            pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return result }
        bitmap.size = size
        guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return result }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        shape()
        NSGraphicsContext.restoreGraphicsState()
        result.addRepresentation(bitmap)
        result.isTemplate = true
        return result
    }

    private static func pulseIcon() -> NSImage {
        draw(NSSize(width: 20, height: 22)) {
            let path = NSBezierPath()
            path.move(to: .init(x: 1, y: 10))
            for (x, y) in [(5,10), (8,18), (12,4), (15,12), (19,12)] {
                path.line(to: .init(x: x, y: y))
            }
            path.lineJoinStyle = .round
            path.lineCapStyle = .round
            path.lineWidth = 2
            NSColor.black.setStroke()
            path.stroke()
        }
    }
}
