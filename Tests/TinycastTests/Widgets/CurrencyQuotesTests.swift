import Foundation
import Testing

@testable import Tinycast

struct CurrencyQuotesTests {
    @Test(arguments: [
        ("en_US", "USD"), ("de_DE", "EUR"), ("ja_JP", "JPY"), ("en_GB", "GBP"),
    ])
    func theBaseIsTheReadersCurrency(identifier: String, code: String) {
        #expect(CurrencyQuotes.base(for: Locale(identifier: identifier)) == code)
    }

    @Test func aLocaleWithNoCurrencyFallsBackToUSD() {
        #expect(CurrencyQuotes.base(for: Locale(identifier: "en")) == "USD")
    }

    @Test func everyQuoteIsOneUnitOfTheBase() throws {
        let quotes = CurrencyQuotes.pick(rates: Self.rates, base: "USD", limit: 5)
        #expect(quotes.base == "USD")
        #expect(quotes.rows.map(\.code) == ["EUR", "GBP", "JPY", "BTC"])
        let euro = try #require(quotes.rows.first)
        #expect(abs(euro.value - 0.92) < 0.0001)
        let yen = try #require(quotes.rows.first { $0.code == "JPY" })
        #expect(abs(yen.value - 150) < 0.0001)
    }

    @Test func theBaseCurrencyIsNotQuotedAgainstItself() {
        let quotes = CurrencyQuotes.pick(rates: Self.rates, base: "EUR", limit: 5)
        #expect(quotes.rows.map(\.code) == ["USD", "GBP", "JPY", "BTC"])
        let dollar = quotes.rows.first
        #expect(dollar.map { abs($0.value - 1 / 0.92) < 0.0001 } == true)
    }

    @Test func theCardShowsAsManyRowsAsItsSpanAllows() {
        let wide = CurrencyQuotes.pick(rates: Self.rates, base: "USD", limit: 2)
        #expect(wide.rows.map(\.code) == ["EUR", "GBP"])
        let all = CurrencyQuotes.pick(rates: Self.rates, base: "USD", limit: 0)
        #expect(all.rows.isEmpty)
    }

    @Test func aMissingRateDropsItsRowRatherThanShowingZero() {
        let sparse = CurrencyRates(
            base: "USD", rates: ["EUR": 0.9], fetchedAt: Date(timeIntervalSince1970: 0))
        let quotes = CurrencyQuotes.pick(rates: sparse, base: "USD", limit: 5)
        #expect(quotes.rows.map(\.code) == ["EUR"])
    }

    @Test func aRateBelowOneKeepsItsSignificantDigits() {
        let locale = Locale(identifier: "en_US")
        #expect(CurrencyQuotes.amount(0.000016, locale: locale) == "0.000016")
        #expect(CurrencyQuotes.amount(0.92, locale: locale) == "0.92")
        #expect(CurrencyQuotes.amount(150, locale: locale) == "150")
    }

    private static let rates = CurrencyRates(
        base: "USD",
        rates: ["EUR": 0.92, "GBP": 0.79, "JPY": 150, "BTC": 0.000016],
        fetchedAt: Date(timeIntervalSince1970: 0))
}
