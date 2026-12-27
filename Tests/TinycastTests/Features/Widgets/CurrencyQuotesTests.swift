import CalculatorEngine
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
        let quotes = CurrencyQuotes.pick(rates: try Self.makeRates(), base: "USD", limit: 5)
        #expect(quotes.base == "USD")
        #expect(quotes.rows.map(\.code) == ["EUR", "GBP", "JPY", "BTC"])
        let euro = try #require(quotes.rows.first)
        #expect(abs(euro.value - 0.92) < 0.0001)
        let yen = try #require(quotes.rows.first { $0.code == "JPY" })
        #expect(abs(yen.value - 150) < 0.0001)
    }

    @Test func theBaseCurrencyIsNotQuotedAgainstItself() throws {
        let quotes = CurrencyQuotes.pick(rates: try Self.makeRates(), base: "EUR", limit: 5)
        #expect(quotes.rows.map(\.code) == ["USD", "GBP", "JPY", "BTC"])
        let dollar = quotes.rows.first
        #expect(dollar.map { abs($0.value - 1 / 0.92) < 0.0001 } == true)
        let pound = quotes.rows.first { $0.code == "GBP" }
        #expect(pound.map { abs($0.value - 0.79 / 0.92) < 0.0001 } == true)
    }

    @Test func theCardShowsAsManyRowsAsItsSpanAllows() throws {
        let wide = CurrencyQuotes.pick(rates: try Self.makeRates(), base: "USD", limit: 2)
        #expect(wide.rows.map(\.code) == ["EUR", "GBP"])
        let all = CurrencyQuotes.pick(rates: try Self.makeRates(), base: "USD", limit: 0)
        #expect(all.rows.isEmpty)
    }

    @Test func aMissingRateDropsItsRowRatherThanShowingZero() throws {
        let sparse = CurrencyRates(fiat: try Self.snapshot(rates: ["EUR": 0.9]))
        let quotes = CurrencyQuotes.pick(rates: sparse, base: "USD", limit: 5)
        #expect(quotes.rows.map(\.code) == ["EUR"])
    }

    private static func snapshot(base: String = "USD", rates: [String: Double]) throws -> CurrencyFeed.Snapshot {
        let entries = rates.map { "\"" + $0.key + "\": \($0.value)" }.joined(separator: ", ")
        let json = "{\"base\": \"" + base + "\", \"rates\": {" + entries + "}, \"fetchedAt\": 0}"
        return try JSONDecoder().decode(CurrencyFeed.Snapshot.self, from: Data(json.utf8))
    }

    private static func makeRates() throws -> CurrencyRates {
        try CurrencyRates(
            fiat: snapshot(rates: ["EUR": 0.92, "GBP": 0.79, "JPY": 150]),
            crypto: snapshot(rates: ["BTC": 0.000016]))
    }

    @Test func aRateBelowOneKeepsItsSignificantDigits() {
        let locale = Locale(identifier: "en_US")
        #expect(CurrencyQuotes.amount(0.000016, locale: locale) == "0.000016")
        #expect(CurrencyQuotes.amount(0.92, locale: locale) == "0.92")
        #expect(CurrencyQuotes.amount(150, locale: locale) == "150")
    }

}
