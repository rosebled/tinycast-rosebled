import Foundation

/// A settled widget render, flattened and validated; live cards and snapshots share this decoder.
struct ExtensionWidgetContent: Codable, Sendable, Equatable {
    enum Template: String, Codable, Sendable {
        case list, stats, gauges, charts, media, timer, status
    }

    /// A colour as the extension gave it: a Raycast name or CSS value, or its `{light, dark}` JSON.
    enum Color: Codable, Sendable, Equatable {
        case value(String)
        case adaptive(String)
    }

    struct Text: Codable, Sendable, Equatable {
        var value: String
        var color: Color?
    }

    struct Accessory: Codable, Sendable, Equatable {
        var text: Text?
        /// An icon travels as JSON because a rendered prop is not Codable.
        var iconJSON: String?
        var tooltip: String?
    }

    struct ListItem: Codable, Sendable, Equatable {
        var id: String?
        var title: String
        var subtitle: Text?
        var accessories: [Accessory]
        var iconJSON: String?
    }

    struct List: Codable, Sendable, Equatable {
        enum Layout: String, Codable, Sendable {
            case tiles, rows
        }

        var layout: Layout
        var items: [ListItem]
    }

    struct Stat: Codable, Sendable, Equatable {
        var id: String?
        var title: String
        var value: String
        var fraction: Double?
        var color: Color?
        var isStale: Bool
        var tooltip: String?
    }

    struct Gauge: Codable, Sendable, Equatable {
        var id: String?
        var title: String
        var subtitle: String?
        var value: String?
        var fraction: Double?
        var iconJSON: String?
        var color: Color?
        var isStale: Bool
        var tooltip: String?
    }

    struct Gauges: Codable, Sendable, Equatable {
        enum Variant: String, Codable, Sendable {
            case ring, dial
        }

        var variant: Variant
        var items: [Gauge]
    }

    struct ChartPoint: Codable, Sendable, Equatable {
        /// nil for an evenly spaced number, and alongside a nil `value` for a gap in the line.
        var time: Date?
        var value: Double?
    }

    struct Chart: Codable, Sendable, Equatable {
        var id: String?
        var title: String
        var accessories: [Accessory]
        var color: Color?
        var points: [ChartPoint]
        var start: Date?
        var end: Date?
        var minimum: Double?
        var maximum: Double?
        var referenceLine: Double?
    }

    struct Media: Codable, Sendable, Equatable {
        var title: String?
        var artist: String?
        var artworkJSON: String?
        /// Seconds; nil for a live stream or an unknown length.
        var duration: Double?
        /// Seconds at `observedAt`; the card advances it natively while playing.
        var position: Double
        var observedAt: Date?
        var isPlaying: Bool
        var appIconJSON: String?
        var hasTogglePlayback: Bool
        var hasNext: Bool
        var hasPrevious: Bool
    }

    struct Timer: Codable, Sendable, Equatable {
        var title: String
        var subtitle: String?
        var endsAt: Date?
        var startedAt: Date?
        /// The countdown's full length in milliseconds; without it there is no progress bar.
        var duration: Double?
        var pausedAt: Date?
        var color: Color?
    }

    struct Status: Codable, Sendable, Equatable {
        var title: String
        var subtitle: String?
    }

    struct EmptyState: Codable, Sendable, Equatable {
        var title: String
        var subtitle: String?
    }

    /// Raycast draws at most twelve items; the rest are left out rather than paged away.
    static let maximumItems = 12

    var template: Template
    var list: List?
    var stats: [Stat]?
    var gauges: Gauges?
    var charts: [Chart]?
    var media: Media?
    var timer: Timer?
    var status: Status?
    var emptyState: EmptyState?
    /// What a click can run, so a display-only card or item never dispatches into nothing.
    var hasCardAction: Bool?
    var actionableItemIDs: [String]?

    init?(node: RenderNode) {
        switch node.type {
        case "Widget.List": template = .list
        case "Widget.Stats": template = .stats
        case "Widget.Gauges": template = .gauges
        case "Widget.Charts": template = .charts
        case "Widget.Media": template = .media
        case "Widget.Timer": template = .timer
        case "Widget.Status": template = .status
        default: return nil
        }
        emptyState = Self.emptyState(in: node)
        let actions = try? ExtensionWidgetActions(node: node)
        hasCardAction = actions?.card != nil
        actionableItemIDs = actions.map { $0.items.keys.sorted() }
        switch template {
        case .list:
            list = List(
                layout: List.Layout(rawValue: node.string("layout") ?? "") ?? .tiles,
                items: Self.items(of: "Widget.List.Item", in: node).map(Self.listItem))
        case .stats:
            stats = Self.items(of: "Widget.Stats.Item", in: node).map(Self.stat)
        case .gauges:
            gauges = Gauges(
                variant: Gauges.Variant(rawValue: node.string("variant") ?? "") ?? .ring,
                items: Self.items(of: "Widget.Gauges.Item", in: node).map(Self.gauge))
        case .charts:
            charts = Self.items(of: "Widget.Charts.Item", in: node).map(Self.chart)
        case .media:
            media = Self.media(in: node)
        case .timer:
            timer = Timer(
                title: node.string("title") ?? "", subtitle: node.string("subtitle"),
                endsAt: Self.instant(node, "endsAt"), startedAt: Self.instant(node, "startedAt"),
                duration: node.double("duration"), pausedAt: Self.instant(node, "pausedAt"),
                color: Self.color(node.props["color"]))
        case .status:
            status = Status(
                title: node.string("title") ?? "", subtitle: node.string("subtitle"))
        }
    }

    // MARK: - Reading

    private static func items(of type: String, in node: RenderNode) -> ArraySlice<RenderNode> {
        let matches = node.children.filter { $0.type == type }
        return matches.prefix(maximumItems)
    }

    private static func listItem(_ node: RenderNode) -> ListItem {
        ListItem(
            id: node.string("id"), title: node.string("title") ?? "",
            subtitle: text(node.props["subtitle"]),
            accessories: accessories(node), iconJSON: icon(node.props["icon"]))
    }

    private static func stat(_ node: RenderNode) -> Stat {
        Stat(
            id: node.string("id"), title: node.string("title") ?? "",
            value: node.string("value") ?? "", fraction: node.double("fraction"),
            color: color(node.props["color"]), isStale: node.bool("isStale") == true,
            tooltip: node.string("tooltip"))
    }

    private static func gauge(_ node: RenderNode) -> Gauge {
        Gauge(
            id: node.string("id"), title: node.string("title") ?? "",
            subtitle: node.string("subtitle"), value: node.string("value"),
            fraction: node.double("fraction"), iconJSON: icon(node.props["icon"]),
            color: color(node.props["color"]), isStale: node.bool("isStale") == true,
            tooltip: node.string("tooltip"))
    }

    private static func chart(_ node: RenderNode) -> Chart {
        Chart(
            id: node.string("id"), title: node.string("title") ?? "",
            accessories: accessories(node), color: color(node.props["color"]),
            points: node.array("points").map { value in
                guard let point = value.objectValue else {
                    return ChartPoint(time: nil, value: value.doubleValue)
                }
                return ChartPoint(time: instant(point["time"]), value: point["value"]?.doubleValue)
            },
            start: instant(node, "start"), end: instant(node, "end"),
            minimum: node.double("min"), maximum: node.double("max"),
            referenceLine: node.double("referenceLine"))
    }

    private static func media(in node: RenderNode) -> Media? {
        guard let value = node.object("media"), let position = value["position"]?.doubleValue
        else { return nil }
        return Media(
            title: value["title"]?.stringValue, artist: value["artist"]?.stringValue,
            artworkJSON: icon(value["artwork"]), duration: value["duration"]?.doubleValue,
            position: position, observedAt: instant(value["observedAt"]),
            isPlaying: value["isPlaying"]?.boolValue ?? false,
            appIconJSON: icon(value["appIcon"]),
            hasTogglePlayback: node.handler("onTogglePlayback") != nil,
            hasNext: node.handler("onNext") != nil,
            hasPrevious: node.handler("onPrevious") != nil)
    }

    private static func emptyState(in node: RenderNode) -> EmptyState? {
        guard let child = node.children.first(where: { $0.type == "Widget.EmptyState" })
        else { return nil }
        return EmptyState(
            title: child.string("title") ?? "", subtitle: child.string("subtitle"))
    }

    private static func accessories(_ node: RenderNode) -> [Accessory] {
        node.array("accessories").compactMap { value in
            guard let entry = value.objectValue else { return nil }
            return Accessory(
                text: text(entry["text"]), iconJSON: icon(entry["icon"]),
                tooltip: entry["tooltip"]?.stringValue)
        }
    }

    private static func text(_ value: RenderValue?) -> Text? {
        switch value {
        case .string(let value):
            return Text(value: value)
        case .object(let entry):
            guard let text = entry["value"]?.stringValue else { return nil }
            return Text(value: text, color: color(entry["color"]))
        default:
            return nil
        }
    }

    private static func color(_ value: RenderValue?) -> Color? {
        switch value {
        case .string(let value):
            return .value(value)
        case .object:
            return json(value).map(Color.adaptive)
        default:
            return nil
        }
    }

    /// An `ImageLike`, or its `{value, tooltip}` wrapper, as the JSON a snapshot can carry.
    private static func icon(_ value: RenderValue?) -> String? {
        guard let value else { return nil }
        if let entry = value.objectValue, entry["tooltip"] != nil {
            return json(entry["value"])
        }
        return json(value)
    }

    private static func json(_ value: RenderValue?) -> String? {
        guard let value, value != .null,
            let data = try? JSONSerialization.data(
                withJSONObject: value.jsonValue, options: .fragmentsAllowed)
        else { return nil }
        return String(bytes: data, encoding: .utf8)
    }

    /// Dates cross from the runtime as epoch milliseconds; a `$date` prop still reads.
    private static func instant(_ value: RenderValue?) -> Date? {
        if let date = value?.dateValue { return date }
        return value?.doubleValue.map { Date(timeIntervalSince1970: $0 / 1000) }
    }

    private static func instant(_ node: RenderNode, _ key: String) -> Date? {
        instant(node.props[key])
    }
}
