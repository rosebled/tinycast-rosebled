import SwiftUI

/// The chat sessions card: recent titles, two to a column, a replying mark where one answers.
struct ChatSessionsWidgetCard: View {
    let span: Int
    let height: CGFloat

    @Environment(WidgetCoordinator.self) private var widgets
    @Environment(AppCore.self) private var core
    @Environment(\.metrics) private var metrics

    /// Upstream's actions and pages for this card, at the row's span.
    private var cards: UpstreamWidgetCards { UpstreamWidgetCards(core: core) }

    var body: some View {
        BuiltInWidgetCard(height: height, onTap: { cards.activate(.chatSessions) }) {
            content
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(BuiltInWidget.chatSessions.title)
    }

    @ViewBuilder
    private var content: some View {
        let chats = widgets.chats
        if chats.isEmpty {
            BuiltInWidgetMessage(
                title: BuiltInWidget.chatSessions.title, message: "No conversations")
        } else if widgets.layout.hideTitles {
            BuiltInWidgetMessage(
                title: BuiltInWidget.chatSessions.title, message: "\(chats.count.formatted())")
        } else {
            list(cards.visible(chats, for: .chatSessions, span: span))
        }
    }

    private func list(_ chats: ArraySlice<ChatConversation>) -> some View {
        VStack(alignment: .leading, spacing: metrics.scaled(2)) {
            HStack(spacing: metrics.scaled(6)) {
                Text(BuiltInWidget.chatSessions.title)
                    .font(
                        .system(size: metrics.scaled(BuiltInWidgetStyle.caption), weight: .semibold))
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(verbatim: "\(widgets.chats.count)")
                    .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption)))
                    .foregroundStyle(Theme.Colors.textTertiary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            rows(chats)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func rows(_ chats: ArraySlice<ChatConversation>) -> some View {
        let perColumn = 2
        return HStack(spacing: metrics.scaled(10)) {
            let starts = stride(from: chats.startIndex, to: chats.endIndex, by: perColumn)
            ForEach(Array(starts), id: \.self) { start in
                if start > chats.startIndex {
                    Rectangle()
                        .fill(BuiltInWidgetStyle.rim)
                        .frame(width: 1)
                        .padding(.vertical, metrics.scaled(2))
                }
                VStack(alignment: .leading, spacing: metrics.scaled(2)) {
                    ForEach(chats[start...].prefix(perColumn)) { chat in
                        row(chat)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
    }

    private func row(_ chat: ChatConversation) -> some View {
        let replying = widgets.replying.contains(chat.id)
        return Button { widgets.showChat(chat.id) } label: {
            HStack(spacing: metrics.scaled(6)) {
                Image(systemName: replying ? "ellipsis.bubble.fill" : LauncherWidget.chatSessions.symbol)
                    .font(.system(size: metrics.scaled(11)))
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .accessibilityLabel(
                        replying ? Text("Replying") : Text(BuiltInWidget.chatSessions.title))
                Text(chat.displayTitle)
                    .font(.system(size: metrics.scaled(BuiltInWidgetStyle.title), weight: .semibold))
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: metrics.scaled(4))
                if span >= 4 {
                    Text(chat.updatedAt, style: .relative)
                        .font(.system(size: metrics.scaled(BuiltInWidgetStyle.detail)))
                        .foregroundStyle(Theme.Colors.textTertiary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(chat.displayTitle)
    }
}
