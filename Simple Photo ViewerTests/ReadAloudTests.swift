//
//  ReadAloudTests.swift
//  Simple Photo ViewerTests
//

import XCTest
@testable import Simple_Photo_Viewer

final class ReadAloudTests: XCTestCase {
    func testShouldSpeakWhenEnabledAndVoiceOverOff() {
        XCTAssertTrue(ReadAloud.shouldSpeak(enabled: true, voiceOverRunning: false))
    }

    func testShouldNotSpeakWhenDisabled() {
        XCTAssertFalse(ReadAloud.shouldSpeak(enabled: false, voiceOverRunning: false))
    }

    func testShouldNotSpeakWhenVoiceOverRunning() {
        // Avoid double-speaking over the system screen reader.
        XCTAssertFalse(ReadAloud.shouldSpeak(enabled: true, voiceOverRunning: true))
    }

    func testSpokenDateStringIsNilForNoDate() {
        XCTAssertNil(ReadAloud.spokenDateString(for: nil))
    }

    func testSpokenDateStringUsesLongStyle() {
        var components = DateComponents()
        components.year = 2024
        components.month = 3
        components.day = 5
        components.hour = 12
        let date = Calendar.current.date(from: components)!

        XCTAssertEqual(
            ReadAloud.spokenDateString(for: date, locale: Locale(identifier: "en_US")),
            "March 5, 2024"
        )
    }

    // MARK: - Language

    /// What iOS gives an English-only app on a French device.
    private let englishInFrance = Locale(identifier: "en_FR")

    private func march5() -> Date {
        Calendar.current.date(from: DateComponents(year: 2024, month: 3, day: 5, hour: 12))!
    }

    private func override(_ preferred: [String], current: Locale, hasVoice: Bool = true) -> String? {
        ReadAloud.languageOverride(preferredLanguages: preferred, current: current) { _ in hasVoice }
    }

    func testFrenchUserHearsFrenchDate() {
        let language = override(["fr-FR", "en-US"], current: englishInFrance)
        let locale = ReadAloud.spokenLocale(language: language, current: englishInFrance)

        XCTAssertEqual(language, "fr-FR")
        XCTAssertEqual(ReadAloud.spokenDateString(for: march5(), locale: locale), "5 mars 2024")
    }

    func testLanguageWithoutAVoiceIsUnchanged() {
        // Another language's voice can go silent on a month it can't read.
        let current = Locale(identifier: "en_RS")
        let language = override(["sr-RS"], current: current, hasVoice: false)

        XCTAssertNil(language)
        XCTAssertEqual(ReadAloud.spokenLocale(language: language, current: current), current)
    }

    func testEnglishUserIsUnchanged() {
        let current = Locale(identifier: "en_US")
        let language = override(["en-US", "fr-FR"], current: current)

        XCTAssertNil(language)
        XCTAssertEqual(ReadAloud.spokenLocale(language: language, current: current), current)
    }

    func testNoPreferredLanguageIsUnchanged() {
        XCTAssertNil(override([], current: englishInFrance))
    }

    func testLanguageChangeKeepsAChosenCalendar() {
        let current = Locale(identifier: "en_FR@calendar=buddhist")
        let locale = ReadAloud.spokenLocale(language: "fr-FR", current: current)

        XCTAssertEqual(locale.calendar.identifier, .buddhist)
    }

    func testLanguageChangeKeepsTheRegionsCalendar() {
        // Nothing here names a calendar: Thailand implies the Buddhist one.
        let current = Locale(identifier: "en_TH")
        XCTAssertEqual(current.calendar.identifier, .buddhist)

        let locale = ReadAloud.spokenLocale(language: "fr-FR", current: current)

        XCTAssertEqual(locale.language.languageCode, .french)
        XCTAssertEqual(locale.calendar.identifier, .buddhist)
    }
}
