import SwiftUI

/// The now-playing card: transport controls, track and artwork.
struct NowPlayingWidgetCard: View {
    let span: Int
    let height: CGFloat

    @Environment(NowPlayingStore.self) private var store
    @Environment(\.metrics) private var metrics

    var body: some View {
        BuiltInWidgetCard(height: height) {
            content
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(BuiltInWidget.nowPlaying.title)
    }

    @ViewBuilder
    private var content: some View {
        if let track = store.track {
            playing(track)
        } else {
            BuiltInWidgetMessage(
                title: BuiltInWidget.nowPlaying.title, message: "Nothing playing")
        }
    }

    /// Raycast's shape at every width: transport, track, then the artwork against the right edge.
    private func playing(_ track: NowPlayingTrack) -> some View {
        HStack(spacing: metrics.scaled(10)) {
            if span >= 6 {
                controls
            } else {
                playButton
            }
            trackText(track)
            artwork.overlay(alignment: .topTrailing) { sourceBadge }
        }
        .frame(maxHeight: .infinity)
    }

    /// The playing app's icon, flush in the artwork's corner: its drawn edge on the artwork's edges.
    @ViewBuilder
    private var sourceBadge: some View {
        if let icon = store.sourceIcon {
            let side = metrics.scaled(BuiltInWidgetStyle.sourceBadge)
            Image(nsImage: icon)
                .resizable()
                .frame(width: side, height: side)
                .offset(x: side * BuiltInWidgetStyle.iconMargin, y: -side * BuiltInWidgetStyle.iconMargin)
                .accessibilityHidden(true)
        }
    }

    /// Raycast's order: the artist quiet above, the track itself below.
    private func trackText(_ track: NowPlayingTrack) -> some View {
        VStack(alignment: .leading, spacing: metrics.scaled(1)) {
            Text(track.artist)
                .foregroundStyle(Theme.Colors.textSecondary)
            Text(track.title)
                .fontWeight(.semibold)
                .foregroundStyle(Theme.Colors.textPrimary)
        }
        .font(.system(size: metrics.scaled(BuiltInWidgetStyle.title), weight: .medium))
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var artwork: some View {
        if let image = store.artwork {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
                .frame(
                    width: metrics.scaled(BuiltInWidgetStyle.artwork),
                    height: metrics.scaled(BuiltInWidgetStyle.artwork)
                )
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: metrics.scaled(BuiltInWidgetStyle.artworkRadius),
                        style: .continuous))
        } else {
            RoundedRectangle(
                cornerRadius: metrics.scaled(BuiltInWidgetStyle.artworkRadius), style: .continuous
            )
            .fill(BuiltInWidgetStyle.tile)
            .frame(
                width: metrics.scaled(BuiltInWidgetStyle.artwork),
                height: metrics.scaled(BuiltInWidgetStyle.artwork)
            )
            .overlay {
                Image(systemName: "music.note")
                    .font(.system(size: metrics.scaled(16)))
                    .foregroundStyle(Theme.Colors.textTertiary)
            }
        }
    }

    private var controls: some View {
        HStack(spacing: metrics.scaled(4)) {
            controlButton("backward.fill", label: "Previous Track", action: store.previous)
            playButton
            controlButton("forward.fill", label: "Next Track", action: store.next)
        }
    }

    private var playButton: some View {
        Button(action: store.togglePlayPause) {
            Circle()
                .fill(BuiltInWidgetStyle.buttonFill)
                .frame(
                    width: metrics.scaled(BuiltInWidgetStyle.mediaButton),
                    height: metrics.scaled(BuiltInWidgetStyle.mediaButton)
                )
                .overlay {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: metrics.scaled(9), weight: .bold))
                        .foregroundStyle(BuiltInWidgetStyle.buttonInk)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isPlaying ? Text("Pause") : Text("Play"))
    }

    private func controlButton(
        _ symbol: String, label: LocalizedStringResource, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: metrics.scaled(10), weight: .semibold))
                .foregroundStyle(Theme.Colors.textSecondary)
                .frame(
                    width: metrics.scaled(BuiltInWidgetStyle.mediaControl),
                    height: metrics.scaled(BuiltInWidgetStyle.mediaControl)
                )
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var isPlaying: Bool { store.track?.isPlaying ?? false }
}
