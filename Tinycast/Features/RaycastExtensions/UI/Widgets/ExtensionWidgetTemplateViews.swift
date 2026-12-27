import SwiftUI

/// A `Widget.List`: tiles or rows, paged by the card, the first item leading.
struct ExtensionWidgetListCard: View {
    let list: ExtensionWidgetContent.List
    let span: Int
    let page: Int
    let assetsPath: String?
    let onItem: (String) -> Void

    @Environment(\.metrics) private var metrics
    @Environment(\.isDarkAppearance) private var isDark

    var body: some View {
        let perPage = ExtensionWidgetPaging.listSize(list.layout, span: span)
        let items = ExtensionWidgetPaging.slice(list.items, perPage: perPage, page: page)
        if list.layout == .tiles {
            tileRow(items)
        } else {
            rowStack(items)
        }
    }

    private func tileRow(_ items: ArraySlice<ExtensionWidgetContent.ListItem>) -> some View {
        HStack(alignment: .top, spacing: metrics.scaled(6)) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: metrics.scaled(6)) {
                    ExtensionIconView(resolved: icon(item.iconJSON), size: metrics.scaled(18))
                    Text(item.title)
                        .font(.system(size: metrics.scaled(ExtensionWidgetStyle.caption)))
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, metrics.scaled(6))
                .padding(.vertical, metrics.scaled(7))
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: metrics.scaled(8), style: .continuous)
                        .fill(ExtensionWidgetStyle.tile))
                // An item without an action of its own leaves its tap to the card.
                .modifier(ItemTap(id: item.id, action: onItem))
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func rowStack(_ items: ArraySlice<ExtensionWidgetContent.ListItem>) -> some View {
        VStack(alignment: .leading, spacing: metrics.scaled(5)) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(spacing: metrics.scaled(6)) {
                    ExtensionIconView(resolved: icon(item.iconJSON), size: metrics.scaled(16))
                    Text(item.title)
                        .font(.system(size: metrics.scaled(ExtensionWidgetStyle.title)))
                        .lineLimit(1)
                    Spacer(minLength: metrics.scaled(4))
                    if let accessory = trailing(item) {
                        Text(accessory)
                            .font(.system(size: metrics.scaled(ExtensionWidgetStyle.caption)))
                            .foregroundStyle(
                                ExtensionImage.color(item.accessories.first?.text?.color, isDark: isDark)
                                    ?? Theme.Colors.textSecondary)
                            .lineLimit(1)
                    }
                }
                // An item without an action of its own leaves its tap to the card.
                .modifier(ItemTap(id: item.id, action: onItem))
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func trailing(_ item: ExtensionWidgetContent.ListItem) -> String? {
        item.accessories.first?.text?.value
    }

    private func icon(_ json: String?) -> ExtensionImage.Resolved? {
        ExtensionImage.resolve(json: json, assetsPath: assetsPath, isDark: isDark)
    }
}

/// A tap on an item that can act; any other item keeps the card's own tap underneath.
private struct ItemTap: ViewModifier {
    let id: String?
    let action: (String) -> Void
    @Environment(\.extensionWidgetActionableItems) private var actionable

    func body(content: Content) -> some View {
        if let id, actionable?.contains(id) ?? true {
            content
                .contentShape(.rect)
                .onTapGesture { action(id) }
        } else {
            content
        }
    }
}

/// A `Widget.Stats`: one large value over a muted label, a dot tying a colour to its item.
struct ExtensionWidgetStatsCard: View {
    let stats: [ExtensionWidgetContent.Stat]
    let span: Int
    let page: Int
    let onItem: (String) -> Void

    @Environment(\.metrics) private var metrics
    @Environment(\.isDarkAppearance) private var isDark

    var body: some View {
        let perPage = ExtensionWidgetPaging.rowSize(span: span)
        let items = ExtensionWidgetPaging.slice(stats, perPage: perPage, page: page)
        HStack(alignment: .top, spacing: metrics.scaled(8)) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, stat in
                VStack(alignment: .leading, spacing: metrics.scaled(4)) {
                    Text(stat.value)
                        .font(.system(size: heroSize(items.count), weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    HStack(spacing: metrics.scaled(4)) {
                        if let color = ExtensionImage.color(stat.color, isDark: isDark) {
                            Circle().fill(color).frame(width: 4, height: 4)
                        }
                        Text(stat.title)
                            .font(.system(size: metrics.scaled(ExtensionWidgetStyle.caption)))
                            .foregroundStyle(
                                stat.isStale ? Theme.Colors.textTertiary : Theme.Colors.textSecondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(ItemTap(id: stat.id, action: onItem))
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func heroSize(_ count: Int) -> CGFloat {
        metrics.scaled(count > 2 ? ExtensionWidgetStyle.status : ExtensionWidgetStyle.hero)
    }
}

/// A `Widget.Gauges`: thick round-capped arcs over a grey track, a ring or a half dial.
struct ExtensionWidgetGaugesCard: View {
    let gauges: ExtensionWidgetContent.Gauges
    let span: Int
    let page: Int
    let onItem: (String) -> Void

    @Environment(\.metrics) private var metrics
    @Environment(\.isDarkAppearance) private var isDark

    var body: some View {
        let perPage = ExtensionWidgetPaging.rowSize(span: span)
        let items = ExtensionWidgetPaging.slice(gauges.items, perPage: perPage, page: page)
        HStack(alignment: .top, spacing: metrics.scaled(8)) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, gauge in
                VStack(spacing: metrics.scaled(6)) {
                    WidgetGaugeArc(
                        fraction: gauge.fraction, value: gauge.value, variant: gauges.variant,
                        ink: ExtensionImage.color(gauge.color, isDark: isDark) ?? Theme.Colors.textPrimary)
                    Text(gauge.title)
                        .font(.system(size: metrics.scaled(ExtensionWidgetStyle.caption)))
                        .foregroundStyle(
                            gauge.isStale ? Theme.Colors.textTertiary : Theme.Colors.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .top)
                .modifier(ItemTap(id: gauge.id, action: onItem))
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

private struct WidgetGaugeArc: View {
    let fraction: Double?
    /// The extension's own value: it wins over the percentage when it gives one.
    let value: String?
    let variant: ExtensionWidgetContent.Gauges.Variant
    let ink: Color

    @Environment(\.metrics) private var metrics

    var body: some View {
        let side = metrics.scaled(40)
        let width = metrics.scaled(5)
        let style = StrokeStyle(lineWidth: width, lineCap: .round)
        let covered = variant == .dial ? 0.5 : 1
        let share = Self.clamped(fraction)
        ZStack {
            arc(to: covered, side: side).stroke(ExtensionWidgetStyle.track, style: style)
            if let share, share > 0 {
                arc(to: covered * share, side: side).stroke(ink, style: style)
            }
            if let text = Self.centre(value, share) {
                Text(verbatim: text)
                    .font(.system(size: metrics.scaled(10), weight: .semibold))
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .offset(y: variant == .dial ? metrics.scaled(6) : 0)
            }
        }
        .frame(width: side, height: side)
    }

    /// A ring starts at twelve o'clock; a dial is the top half, left to right.
    private func arc(to end: Double, side: CGFloat) -> Path {
        Path { path in
            let start = variant == .dial ? 180.0 : -90
            path.addArc(
                center: CGPoint(x: side / 2, y: side / 2), radius: (side - metrics.scaled(5)) / 2,
                startAngle: .degrees(start), endAngle: .degrees(start + 360 * end),
                clockwise: false)
        }
    }

    private static func clamped(_ fraction: Double?) -> Double? {
        guard let fraction, fraction.isFinite else { return nil }
        return max(0, min(1, fraction))
    }

    /// The extension's value, else the percentage, else nothing at all.
    private static func centre(_ value: String?, _ fraction: Double?) -> String? {
        value ?? fraction.map(percent)
    }

    /// A percentage the way Raycast writes one: whole numbers, no padded digits.
    private static func percent(_ fraction: Double) -> String {
        "\(Int((fraction * 100).rounded()))%"
    }
}

/// A `Widget.Charts`: a thin line over a gradient that fades out, no axes and no grid.
struct ExtensionWidgetChartsCard: View {
    let charts: [ExtensionWidgetContent.Chart]
    let span: Int
    let page: Int
    let onItem: (String) -> Void

    @Environment(\.metrics) private var metrics
    @Environment(\.isDarkAppearance) private var isDark

    var body: some View {
        let perPage = ExtensionWidgetPaging.chartSize(span: span)
        let items = ExtensionWidgetPaging.slice(charts, perPage: perPage, page: page)
        HStack(alignment: .top, spacing: metrics.scaled(12)) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, chart in
                VStack(alignment: .leading, spacing: metrics.scaled(4)) {
                    title(of: chart)
                    WidgetChartLine(
                        points: chart.points, start: chart.start, end: chart.end,
                        minimum: chart.minimum, maximum: chart.maximum,
                        referenceLine: chart.referenceLine,
                        ink: ExtensionImage.color(chart.color, isDark: isDark)
                            ?? Theme.Colors.textPrimary.opacity(0.85))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(ItemTap(id: chart.id, action: onItem))
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func title(of chart: ExtensionWidgetContent.Chart) -> some View {
        HStack(spacing: metrics.scaled(6)) {
            Text(chart.title)
                .font(.system(size: metrics.scaled(ExtensionWidgetStyle.title), weight: .medium))
                .lineLimit(1)
            Spacer(minLength: metrics.scaled(4))
            if let accessory = chart.accessories.first?.text {
                Text(accessory.value)
                    .font(.system(size: metrics.scaled(ExtensionWidgetStyle.caption)))
                    .foregroundStyle(
                        ExtensionImage.color(accessory.color, isDark: isDark)
                            ?? Theme.Colors.textSecondary)
                    .lineLimit(1)
            }
        }
    }
}

private struct WidgetChartLine: View {
    let points: [ExtensionWidgetContent.ChartPoint]
    let start: Date?
    let end: Date?
    let minimum: Double?
    let maximum: Double?
    let referenceLine: Double?
    let ink: Color

    var body: some View {
        GeometryReader { proxy in
            let scale = Scale(line: self)
            let runs = Self.segments(samples(in: proxy.size, scale: scale))
            ZStack {
                if let reference = scale.referenceY(in: proxy.size.height) {
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: reference))
                        path.addLine(to: CGPoint(x: proxy.size.width, y: reference))
                    }
                    .stroke(ink.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                area(runs, height: proxy.size.height).fill(
                    LinearGradient(
                        colors: [ink.opacity(0.26), ink.opacity(0)],
                        startPoint: .top, endPoint: .bottom))
                line(runs).stroke(ink, style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
                ForEach(Array(runs.filter { $0.count == 1 }.enumerated()), id: \.offset) { _, run in
                    Circle().fill(ink).frame(width: 3.2, height: 3.2).position(run[0])
                }
            }
        }
    }

    /// Raycast's edge rules: `start`/`end` and `min`/`max` apply only as valid pairs.
    private struct Scale {
        let timed: Bool
        let earliest: Date?
        let latest: Date?
        let lowest: Double
        let highest: Double
        let reference: Double?

        init(line: WidgetChartLine) {
            let points = line.points
            let timed = !points.isEmpty && points.allSatisfy { $0.time != nil }
            self.timed = timed
            let times = points.compactMap(\.time)
            var earliest = line.start ?? times.min()
            var latest = line.end ?? times.max()
            if let first = earliest, let last = latest, first >= last {
                earliest = times.min()
                latest = times.max()
            }
            self.earliest = earliest
            self.latest = latest

            let shown = points.filter { point in
                guard timed, let time = point.time, let first = earliest, let last = latest
                else { return true }
                return time >= first && time <= last
            }
            let finite = shown.compactMap(\.value).filter(\.isFinite)
            var minimum = line.minimum.flatMap { $0.isFinite ? $0 : nil }
            var maximum = line.maximum.flatMap { $0.isFinite ? $0 : nil }
            if (minimum ?? finite.min() ?? 0) >= (maximum ?? finite.max() ?? 1) {
                minimum = nil
                maximum = nil
            }
            var lowest = minimum ?? finite.min() ?? 0
            var highest = maximum ?? finite.max() ?? 1
            let reference = line.referenceLine.flatMap { $0.isFinite ? $0 : nil }
            if let reference {
                if minimum == nil { lowest = min(lowest, reference) }
                if maximum == nil { highest = max(highest, reference) }
            }
            self.lowest = lowest
            self.highest = highest
            self.reference = reference.flatMap { $0 >= lowest && $0 <= highest ? $0 : nil }
        }

        func y(_ value: Double, in height: CGFloat) -> CGFloat {
            let range = highest - lowest
            let ratio = range > 0 ? (value - lowest) / range : 0.5
            return height - height * CGFloat(max(0, min(1, ratio)))
        }

        func referenceY(in height: CGFloat) -> CGFloat? {
            reference.map { y($0, in: height) }
        }
    }

    /// Timed points sit at their time between the edges; plain numbers are equally spaced.
    private func samples(in size: CGSize, scale: Scale) -> [CGPoint?] {
        let span = points.count > 1 ? CGFloat(points.count - 1) : 1
        return points.enumerated().compactMap { index, point -> CGPoint?? in
            var x = size.width * CGFloat(index) / span
            if scale.timed, let time = point.time, let first = scale.earliest,
                let last = scale.latest
            {
                guard time >= first, time <= last else { return .none }
                let width = last.timeIntervalSince(first)
                x = width > 0 ? size.width * CGFloat(time.timeIntervalSince(first) / width) : 0
            }
            guard let value = point.value, value.isFinite else { return .some(nil) }
            return .some(CGPoint(x: x, y: scale.y(value, in: size.height)))
        }
    }

    private func line(_ runs: [[CGPoint]]) -> Path {
        Path { path in
            for run in runs where run.count > 1 {
                path.move(to: run[0])
                for point in run.dropFirst() { path.addLine(to: point) }
            }
        }
    }

    /// One area per run of drawn points, so a gap leaves the gradient broken with the line.
    private func area(_ runs: [[CGPoint]], height: CGFloat) -> Path {
        Path { path in
            for run in runs where run.count > 1 {
                guard let first = run.first, let last = run.last else { continue }
                path.move(to: first)
                for point in run.dropFirst() { path.addLine(to: point) }
                path.addLine(to: CGPoint(x: last.x, y: height))
                path.addLine(to: CGPoint(x: first.x, y: height))
                path.closeSubpath()
            }
        }
    }

    private static func segments(_ samples: [CGPoint?]) -> [[CGPoint]] {
        var runs: [[CGPoint]] = []
        var run: [CGPoint] = []
        for sample in samples {
            guard let point = sample else {
                if !run.isEmpty { runs.append(run) }
                run = []
                continue
            }
            run.append(point)
        }
        if !run.isEmpty { runs.append(run) }
        return runs
    }
}

/// A `Widget.Media`: artwork, track, transport controls and a progress advanced natively.
struct ExtensionWidgetMediaCard: View {
    let media: ExtensionWidgetContent.Media
    let assetsPath: String?
    let onMedia: (ExtensionWidgetManager.Activation) -> Void

    @Environment(\.metrics) private var metrics
    @Environment(\.isDarkAppearance) private var isDark

    var body: some View {
        // Ticks only while the position moves; a paused card draws once and leaves it alone.
        if media.isPlaying {
            TimelineView(.periodic(from: .now, by: 1)) { timeline in
                content(at: timeline.date)
            }
        } else {
            content(at: .now)
        }
    }

    private func content(at now: Date) -> some View {
        HStack(spacing: metrics.scaled(10)) {
            artwork
            VStack(alignment: .leading, spacing: metrics.scaled(4)) {
                Text(media.title ?? String(localized: "Now Playing"))
                    .font(.system(size: metrics.scaled(ExtensionWidgetStyle.title), weight: .semibold))
                    .lineLimit(1)
                if let artist = media.artist {
                    Text(artist)
                        .font(.system(size: metrics.scaled(ExtensionWidgetStyle.caption)))
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                }
                progress(at: now)
                controls
            }
        }
    }

    private var artwork: some View {
        ExtensionIconView(
            resolved: icon(media.artworkJSON), size: metrics.scaled(ExtensionWidgetStyle.artwork))
    }

    @ViewBuilder
    private func progress(at now: Date) -> some View {
        if let duration = media.duration, duration > 0 {
            let position = position(at: now)
            VStack(alignment: .leading, spacing: metrics.scaled(3)) {
                Capsule()
                    .fill(ExtensionWidgetStyle.track)
                    .frame(height: metrics.scaled(ExtensionWidgetStyle.bar))
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in
                            Capsule()
                                .fill(Theme.Colors.textSecondary)
                                .frame(
                                    width: proxy.size.width
                                        * min(1, max(0, position / duration)))
                        }
                    }
                HStack {
                    Text(verbatim: Self.clock(position))
                    Spacer(minLength: metrics.scaled(4))
                    Text(verbatim: Self.clock(duration))
                }
                .font(.system(size: metrics.scaled(9)))
                .foregroundStyle(Theme.Colors.textTertiary)
            }
        }
    }

    private var controls: some View {
        HStack(spacing: metrics.scaled(8)) {
            if media.hasPrevious {
                control("backward.fill", activation: .previous,
                        label: String(localized: "Previous"))
            }
            if media.hasTogglePlayback {
                Button {
                    onMedia(.togglePlayback)
                } label: {
                    Image(systemName: media.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: metrics.scaled(10), weight: .bold))
                        .foregroundStyle(ExtensionWidgetStyle.buttonInk)
                        .frame(
                            width: metrics.scaled(ExtensionWidgetStyle.mediaButton),
                            height: metrics.scaled(ExtensionWidgetStyle.mediaButton))
                        .background(ExtensionWidgetStyle.buttonFill, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(media.isPlaying ? Text("Pause") : Text("Play"))
            }
            if media.hasNext {
                control("forward.fill", activation: .next, label: String(localized: "Next"))
            }
        }
    }

    private func control(
        _ symbol: String, activation: ExtensionWidgetManager.Activation, label: String
    ) -> some View {
        Button {
            onMedia(activation)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: metrics.scaled(9), weight: .semibold))
                .foregroundStyle(Theme.Colors.textSecondary)
                .frame(
                    width: metrics.scaled(ExtensionWidgetStyle.mediaControl),
                    height: metrics.scaled(ExtensionWidgetStyle.mediaControl))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// The frame's observation, plus however long it has been playing since, never past the end.
    private func position(at now: Date) -> Double {
        let elapsed: Double =
            if media.isPlaying, let observedAt = media.observedAt {
                media.position + max(0, now.timeIntervalSince(observedAt))
            } else {
                media.position
            }
        let position = elapsed.isFinite ? max(0, elapsed) : 0
        guard let duration = media.duration, duration > 0 else { return position }
        return min(position, duration)
    }

    private func icon(_ json: String?) -> ExtensionImage.Resolved? {
        ExtensionImage.resolve(json: json, assetsPath: assetsPath, isDark: isDark)
    }

    private static func clock(_ seconds: Double) -> String {
        let total = Self.seconds(seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let rest = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, rest)
            : String(format: "%d:%02d", minutes, rest)
    }

    /// Whole seconds in a range `Int` can hold: a NaN or an infinity would trap the conversion.
    private static func seconds(_ seconds: Double) -> Int {
        let finite = seconds.isFinite ? seconds : 0
        return Int(max(0, min(finite, 359_999)).rounded())
    }
}

/// A `Widget.Timer`: a countdown or a stopwatch, ticking natively between samples.
struct ExtensionWidgetTimerCard: View {
    let timer: ExtensionWidgetContent.Timer

    @Environment(\.metrics) private var metrics
    @Environment(\.isDarkAppearance) private var isDark

    var body: some View {
        // Ticks only while the clock moves: a paused or finished timer draws once and holds.
        if ticks {
            TimelineView(ClockSchedule(end: timer.endsAt)) { timeline in
                content(at: timeline.date)
            }
        } else {
            content(at: .now)
        }
    }

    private func content(at now: Date) -> some View {
        VStack(alignment: .leading, spacing: metrics.scaled(5)) {
            Text(verbatim: Self.clock(displayed(at: now)))
                .font(
                    .system(
                        size: metrics.scaled(ExtensionWidgetStyle.hero), weight: .semibold)
                )
                .monospacedDigit()
                .foregroundStyle(
                    ExtensionImage.color(timer.color, isDark: isDark) ?? Theme.Colors.textPrimary)
                .lineLimit(1)
            Text(timer.subtitle ?? timer.title)
                .font(.system(size: metrics.scaled(ExtensionWidgetStyle.title)))
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
            if let fraction = fraction(at: now) {
                Capsule()
                    .fill(ExtensionWidgetStyle.track)
                    .frame(height: metrics.scaled(ExtensionWidgetStyle.bar))
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in
                            Capsule()
                                .fill(Theme.Colors.textSecondary)
                                .frame(width: proxy.size.width * fraction)
                        }
                    }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Running means unpaused with somewhere to go: a countdown stops once it has reached zero.
    private var ticks: Bool {
        guard timer.pausedAt == nil else { return false }
        if timer.endsAt != nil { return displayed(at: .now) > 0 }
        return timer.startedAt != nil
    }

    private func end(at now: Date) -> Date { timer.pausedAt ?? now }

    /// Seconds on the clock: what is left of a countdown, or how long a stopwatch has run.
    private func displayed(at now: Date) -> Double {
        let instant = end(at: now)
        if let endsAt = timer.endsAt {
            // A countdown counts down to its end and stays at zero after it.
            return max(0, endsAt.timeIntervalSince(instant))
        }
        guard let startedAt = timer.startedAt else { return 0 }
        return max(0, instant.timeIntervalSince(startedAt))
    }

    /// A countdown's share of its length, or a stopwatch's share of the same length.
    private func fraction(at now: Date) -> Double? {
        guard let duration = timer.duration, duration > 0 else { return nil }
        let share = displayed(at: now) / (duration / 1000)
        return max(0, min(1, timer.endsAt == nil ? share : 1 - share))
    }

    private static func clock(_ seconds: Double) -> String {
        let total = Self.seconds(seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let rest = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, rest)
            : String(format: "%02d:%02d", minutes, rest)
    }

    /// Whole seconds in a range `Int` can hold: a NaN or an infinity would trap the conversion.
    private static func seconds(_ seconds: Double) -> Int {
        let finite = seconds.isFinite ? seconds : 0
        return Int(max(0, min(finite, 359_999)).rounded())
    }
}

/// A `Widget.Status`: a hero line and its muted second level, nothing else.
struct ExtensionWidgetStatusCard: View {
    let status: ExtensionWidgetContent.Status

    @Environment(\.metrics) private var metrics

    var body: some View {
        VStack(alignment: .leading, spacing: metrics.scaled(4)) {
            Text(status.title)
                .font(.system(size: metrics.scaled(ExtensionWidgetStyle.status), weight: .semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            if let subtitle = status.subtitle {
                Text(subtitle)
                    .font(.system(size: metrics.scaled(ExtensionWidgetStyle.caption)))
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

extension ExtensionImage {
    /// A stored `iconJSON` back into a value, so a card draws the extension's own artwork.
    static func resolve(json: String?, assetsPath: String?, isDark: Bool) -> Resolved? {
        guard let json, let data = json.data(using: .utf8),
            let object = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
        else { return nil }
        return resolve(RenderValue(json: object), assetsPath: assetsPath, isDark: isDark)
    }

    /// A stored content colour, in either of the shapes an extension gives one.
    static func color(_ color: ExtensionWidgetContent.Color?, isDark: Bool) -> Color? {
        switch color {
        case .value(let text): return self.color(.string(text), isDark: isDark)
        case .adaptive(let json):
            guard let data = json.data(using: .utf8),
                let object = try? JSONSerialization.jsonObject(
                    with: data, options: .fragmentsAllowed)
            else { return nil }
            return self.color(RenderValue(json: object), isDark: isDark)
        case nil: return nil
        }
    }
}

/// A tick a second that lands once on `end` and stops, so a finished countdown stops redrawing.
private struct ClockSchedule: TimelineSchedule {
    let end: Date?

    func entries(from startDate: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
        var next: Date? = startDate
        return AnyIterator {
            guard let current = next else { return nil }
            guard let end else {
                next = current.addingTimeInterval(1)
                return current
            }
            if current >= end {
                next = nil
                return end
            }
            next = min(current.addingTimeInterval(1), end)
            return current
        }
    }
}

extension EnvironmentValues {
    /// Item ids with an action of their own; nil for a frame saved before this was recorded.
    @Entry var extensionWidgetActionableItems: Set<String>?
}
