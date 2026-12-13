import Foundation
import Testing

@testable import Tinycast

struct DictationTranscriptTests {
    @Test func aGuessIsShownButNeverDelivered() {
        var transcript = DictationTranscript()
        #expect(transcript.isEmpty)
        transcript.apply(" Hello", isFinal: false)
        #expect(transcript.volatile == "Hello")
        #expect(transcript.undelivered == "")
        transcript.apply("Hello there", isFinal: false)
        #expect(transcript.volatile == "Hello there")
    }

    @Test func aFinalResultSettlesAndDropsTheGuess() {
        var transcript = DictationTranscript()
        transcript.apply("Hello there", isFinal: false)
        transcript.apply("Hello there.", isFinal: true)
        #expect(transcript.finalized == "Hello there.")
        #expect(transcript.volatile == "")
        transcript.apply("How", isFinal: false)
        #expect(transcript.tail(limit: 100).text == "Hello there. How")
        #expect(transcript.tail(limit: 100).settled == 12)
    }

    @Test func settledTextIsTakenOnceAndPunctuationGlues() {
        var transcript = DictationTranscript()
        transcript.apply("Hello there.", isFinal: true)
        #expect(transcript.takeUndelivered() == "Hello there.")
        #expect(transcript.takeUndelivered() == "")
        transcript.apply("How are you", isFinal: true)
        transcript.apply(", friend?", isFinal: true)
        #expect(transcript.finalized == "Hello there. How are you, friend?")
        #expect(transcript.takeUndelivered() == "How are you, friend?")
    }

    @Test func aTailStartsAtAWholeWord() {
        var transcript = DictationTranscript()
        transcript.apply("one two three four five six", isFinal: true)
        transcript.apply("seven", isFinal: false)
        let tail = transcript.tail(limit: 12)
        #expect(tail.text == "six seven")
        #expect(tail.settled == 3)
    }
}
