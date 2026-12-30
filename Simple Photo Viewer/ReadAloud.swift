//
//  ReadAloud.swift
//  Simple Photo Viewer
//
//  Pure helpers for the tap-to-hear (read-aloud) accessibility feature.
//  Kept free of AVSpeechSynthesizer/UIKit so the decision logic is testable.
//

import Foundation

enum ReadAloud {
    /// Whether speech should occur: only when the feature is enabled and the
    /// system VoiceOver screen reader is not already running (avoids double-speaking).
    static func shouldSpeak(enabled: Bool, voiceOverRunning: Bool) -> Bool {
        enabled && !voiceOverRunning
    }

    /// The user's own language (e.g. "fr-FR") when it isn't the one iOS gave the app, or
    /// `nil` when they already agree. The app is only localized in English, so on a French
    /// device `Locale.current` is English and speech has to ask for French itself.
    static func languageOverride(
        preferredLanguages: [String] = Locale.preferredLanguages,
        current: Locale = .current
    ) -> String? {
        guard let preferred = preferredLanguages.first else { return nil }
        let preferredCode = Locale.Language(identifier: preferred).languageCode
        return preferredCode == current.language.languageCode ? nil : preferred
    }

    /// The locale to write spoken text in: `current`, but in the user's own language.
    /// Keeps the user's other settings, such as their calendar.
    static func spokenLocale(
        preferredLanguages: [String] = Locale.preferredLanguages,
        current: Locale = .current
    ) -> Locale {
        guard let language = languageOverride(preferredLanguages: preferredLanguages, current: current) else {
            return current
        }
        var components = Locale.Components(locale: current)
        components.languageComponents = Locale.Language.Components(identifier: language)
        return Locale(components: components)
    }

    /// A friendly, spoken-style date string (e.g. "March 5, 2024"), or `nil` when there is no date.
    static func spokenDateString(for date: Date?, locale: Locale = spokenLocale()) -> String? {
        guard let date = date else { return nil }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .long
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
}
