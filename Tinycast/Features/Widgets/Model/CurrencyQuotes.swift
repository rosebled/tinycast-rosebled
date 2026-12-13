import Foundation

/// The currency card's quotes: one unit of the reader's own currency in a few others.
struct CurrencyQuotes: Sendable {
    struct Row: Identifiable, Sendable {
        let code: String
        let value: Double

        var id: String { code }
    }

    /// The card's own short list, so it never grows a row a narrow card cannot draw.
    static let quoted = ["USD", "EUR", "GBP", "JPY", "BTC"]

    let base: String
    let rows: [Row]

    /// The reader's currency, and USD for a machine that has not picked one.
    static func base(for locale: Locale) -> String {
        guard let code = locale.currency?.identifier, !code.isEmpty else { return "USD" }
        return code
    }

    /// Two rows fill a card at any width; the card is only a search row tall.
    static let limit = 2

    /// Every quote is worth one unit of the base, so the rows read the same way in any currency.
    static func pick(rates: CurrencyRates, base: String, limit: Int) -> Self {
        guard limit > 0 else { return Self(base: base, rows: []) }
        let rows = quoted.filter { $0 != base }.compactMap { code in
            rates.convert(1, from: base, to: code).map { Row(code: code, value: $0) }
        }
        return Self(base: base, rows: Array(rows.prefix(limit)))
    }

    /// Whole yen, cents for most, and three significant digits below one so BTC never reads 0.
    static func amount(_ value: Double, locale: Locale) -> String {
        if value < 1 {
            return value.formatted(.number.precision(.significantDigits(1...3)).locale(locale))
        }
        let digits = value >= 100 ? 0 : 2
        return value.formatted(
            .number.precision(.fractionLength(digits...digits)).locale(locale))
    }
}
