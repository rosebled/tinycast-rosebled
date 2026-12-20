import SwiftUI

/// The system card: the current reading large, its last minute sparking beside it.
struct SystemGraphWidgetCard: View {
    let kind: LauncherWidget
    let span: Int
    let height: CGFloat

    @Environment(WidgetCoordinator.self) private var widgets
    @Environment(AppCore.self) private var core
    @Environment(\.metrics) private var metrics

    /// Upstream's actions and pages for this card, at the row's span.
    private var cards: UpstreamWidgetCards { UpstreamWidgetCards(core: core) }

    var body: some View {
        BuiltInWidgetCard(height: height, onTap: { cards.activate(kind) }) {
            content
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(kind.title)
    }

    private var content: some View {
        HStack(spacing: metrics.scaled(10)) {
            values
            Sparkline(kind: kind, points: widgets.history.points)
                .frame(maxWidth: .infinity)
                .frame(height: metrics.scaled(30))
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var values: some View {
        switch kind {
        case .cpu:
            cpuValues
        case .memory:
            memoryValues
        case .network:
            networkValues
        default:
            EmptyView()
        }
    }

    private var cpuValues: some View {
        let cpu = widgets.history.points.last?.cpu
        return VStack(alignment: .leading, spacing: metrics.scaled(1)) {
            Text(verbatim: cpu.map { percent($0.total) } ?? "—")
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.hero), weight: .semibold))
                .foregroundStyle(Theme.Colors.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
            Text(verbatim: cpuDetail(cpu))
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.detail)))
                .foregroundStyle(Theme.Colors.textSecondary)
                .monospacedDigit()
                .lineLimit(1)
        }
    }

    private func cpuDetail(_ cpu: WidgetMetrics.CPU?) -> String {
        guard let cpu else { return String(localized: "CPU") }
        if span >= 6 {
            return String(localized: "User \(percent(cpu.user)) · System \(percent(cpu.system))")
        }
        return String(localized: "CPU")
    }

    private var memoryValues: some View {
        let memory = widgets.history.points.last?.memory
        return VStack(alignment: .leading, spacing: metrics.scaled(1)) {
            Text(verbatim: memory.map { percent($0.fraction) } ?? "—")
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.hero), weight: .semibold))
                .foregroundStyle(Theme.Colors.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
            Text(verbatim: memoryDetail(memory))
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.detail)))
                .foregroundStyle(Theme.Colors.textSecondary)
                .monospacedDigit()
                .lineLimit(1)
        }
    }

    private func memoryDetail(_ memory: WidgetMetrics.Memory?) -> String {
        guard let memory else { return String(localized: "Memory") }
        if span >= 4 {
            return "\(memorySize(memory.used)) / \(memorySize(memory.total))"
        }
        return memorySize(memory.used)
    }

    private var networkValues: some View {
        let rates = widgets.history.points.last?.rates
        return VStack(alignment: .leading, spacing: metrics.scaled(2)) {
            rate(rates?.down, download: true)
            rate(rates?.up, download: false)
        }
    }

    private func rate(_ bytes: Double?, download: Bool) -> some View {
        let label = download ? String(localized: "Download") : String(localized: "Upload")
        let value = bytes.map {
            Int64(min($0, Double(Int64.max).nextDown)).formatted(
                .byteCount(style: .file, spellsOutZero: false))
        }
        return HStack(spacing: metrics.scaled(4)) {
            Image(systemName: download ? "arrow.down" : "arrow.up")
                .font(.system(size: metrics.scaled(10), weight: .semibold))
                .foregroundStyle(download ? Color.blue : Color.orange)
                .accessibilityLabel(label)
            if span >= 6 {
                Text(label)
                    .font(.system(size: metrics.scaled(BuiltInWidgetStyle.detail)))
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
            }
            Text(verbatim: value.map { $0 + "/s" } ?? "—")
                .font(
                    .system(
                        size: metrics.scaled(BuiltInWidgetStyle.caption),
                        weight: download ? .semibold : .medium))
                .foregroundStyle(
                    download ? Theme.Colors.textPrimary : Theme.Colors.textSecondary)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        }
    }

    private func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)))
    }

    private func memorySize(_ bytes: UInt64) -> String {
        Int64(clamping: bytes).formatted(
            .byteCount(style: .memory, allowedUnits: [.mb, .gb, .tb]))
    }

    private struct Sparkline: View {
        @Environment(\.colorScheme) private var scheme
        let kind: LauncherWidget
        let points: [WidgetMetrics]

        var body: some View {
            Canvas { context, size in
                guard let end = points.last?.time else { return }
                let height = size.height - 3
                let width = size.width - 3
                let base = kind == .network ? size.height / 2 : height + 1.5
                var axis = Path()
                axis.move(to: CGPoint(x: 0, y: base))
                axis.addLine(to: CGPoint(x: size.width, y: base))
                context.stroke(
                    axis, with: .color(Theme.Colors.textTertiary.opacity(0.35)), lineWidth: 1)

                func plot(_ color: Color, scale: Double, value: (WidgetMetrics) -> Double?) {
                    var path = Path()
                    var area = Path()
                    var last: CGPoint?
                    for sample in points {
                        if sample.startsSegment { last = nil }
                        guard let value = value(sample) else {
                            last = nil
                            continue
                        }
                        let seconds = sample.time.duration(to: end) / .seconds(WidgetHistory.seconds)
                        let point = CGPoint(x: 1.5 + (1 - seconds) * width, y: base - value * scale)
                        if let last {
                            path.addLine(to: point)
                            area.move(to: CGPoint(x: last.x, y: base))
                            area.addLine(to: last)
                            area.addLine(to: point)
                            area.addLine(to: CGPoint(x: point.x, y: base))
                            area.closeSubpath()
                        } else {
                            path.move(to: point)
                        }
                        last = point
                    }
                    context.fill(area, with: .color(color.opacity(0.15)))
                    context.stroke(
                        path, with: .color(color),
                        style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                    if let last {
                        let dot = CGRect(x: last.x - 1.5, y: last.y - 1.5, width: 3, height: 3)
                        context.fill(Path(ellipseIn: dot), with: .color(color))
                    }
                }

                switch kind {
                case .network:
                    let peak = points.reduce(1.0) { max($0, $1.rates?.down ?? 0, $1.rates?.up ?? 0) }
                    plot(.blue, scale: height / (2 * peak)) { $0.rates?.down }
                    plot(.orange, scale: -height / (2 * peak)) { $0.rates?.up }
                case .cpu:
                    plot(scheme == .dark ? .mint : .teal, scale: height) { $0.cpu?.total }
                case .memory:
                    plot(.purple, scale: height) { $0.memory?.fraction }
                default:
                    break
                }
            }
        }
    }
}
