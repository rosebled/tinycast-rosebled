import SwiftUI

/// The currency card: what one unit of the reader's own currency buys in a few others.
struct CurrencyWidgetCard: View {
    let height: CGFloat

    @Environment(CurrencyRateStore.self) private var rates
    @Environment(\.metrics) private var metrics

    var body: some View {
        BuiltInWidgetCard(height: height) {
            content
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(BuiltInWidget.currency.title)
    }

    @ViewBuilder
    private var content: some View {
        let base = CurrencyQuotes.base(for: .current)
        let quotes = rates.rates.map {
            CurrencyQuotes.pick(rates: $0, base: base, limit: CurrencyQuotes.limit)
        }
        if let quotes, !quotes.rows.isEmpty {
            rows(quotes)
        } else {
            BuiltInWidgetMessage(
                title: BuiltInWidget.currency.title, message: "No exchange rates yet")
        }
    }

    private func rows(_ quotes: CurrencyQuotes) -> some View {
        VStack(alignment: .leading, spacing: metrics.scaled(BuiltInWidgetStyle.rowGap)) {
            ForEach(quotes.rows) { quote in
                HStack(spacing: metrics.scaled(6)) {
                    Text(verbatim: "1 \(quotes.base)")
                        .foregroundStyle(Theme.Colors.textTertiary)
                    Text(verbatim: "\u{2192}")
                        .foregroundStyle(Theme.Colors.textTertiary)
                    Text(
                        verbatim:
                            "\(CurrencyQuotes.amount(quote.value, locale: .current)) \(quote.code)"
                    )
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .monospacedDigit()
                }
                .font(.system(size: metrics.scaled(BuiltInWidgetStyle.caption)))
                .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }
}
