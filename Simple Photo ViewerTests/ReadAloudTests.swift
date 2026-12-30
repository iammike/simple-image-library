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

    func testFrenchUserHearsFrenchDate() {
        let locale = ReadAloud.spokenLocale(preferredLanguages: ["fr-FR", "en-US"], current: englishInFrance)

        XCTAssertEqual(ReadAloud.spokenDateString(for: march5(), locale: locale), "5 mars 2024")
    }

    func testFrenchUserGetsFrenchVoice() {
        XCTAssertEqual(
            ReadAloud.languageOverride(preferredLanguages: ["fr-FR", "en-US"], current: englishInFrance),
            "fr-FR"
        )
    }

    func testEnglishUserIsUnchanged() {
        let current = Locale(identifier: "en_US")

        XCTAssertNil(ReadAloud.languageOverride(preferredLanguages: ["en-US", "fr-FR"], current: current))
        XCTAssertEqual(ReadAloud.spokenLocale(preferredLanguages: ["en-US", "fr-FR"], current: current), current)
    }

    func testNoPreferredLanguageIsUnchanged() {
        XCTAssertNil(ReadAloud.languageOverride(preferredLanguages: [], current: englishInFrance))
    }

    func testLanguageChangeKeepsTheUsersCalendar() {
        let current = Locale(identifier: "en_TH@calendar=buddhist")
        let locale = ReadAloud.spokenLocale(preferredLanguages: ["th-TH"], current: current)

        XCTAssertEqual(locale.language.languageCode, .thai)
        XCTAssertEqual(locale.calendar.identifier, .buddhist)
    }
}
