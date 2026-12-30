//
//  SpeechManager.swift
//  Simple Photo Viewer
//
//  Thin wrapper around AVSpeechSynthesizer for the tap-to-hear feature.
//  Reads the `readAloudOnTap` preference and the system VoiceOver state, so
//  callers can simply call `speak(_:)`. The speak/skip decision lives in the
//  testable `ReadAloud.shouldSpeak`.
//

import AVFoundation
import UIKit

final class SpeechManager {
    static let shared = SpeechManager()

    /// UserDefaults key backing the "Read names aloud on tap" Settings toggle.
    static let preferenceKey = "readAloudOnTap"

    private let synthesizer = AVSpeechSynthesizer()

    private init() {}

    /// The language to speak in, or `nil` to leave everything to the system.
    private var language: String? {
        ReadAloud.languageOverride { AVSpeechSynthesisVoice(language: $0) != nil }
    }

    /// Speaks the given text aloud when read-aloud is enabled and VoiceOver isn't running.
    func speak(_ text: String) {
        speak { _ in text }
    }

    /// Speaks text written for the locale it is handed, so the words match the voice.
    /// Nothing is looked up or written unless it will be spoken: the first voice lookup
    /// after launch is slow enough to notice.
    func speak(_ text: (Locale) -> String?) {
        let enabled = UserDefaults.standard.bool(forKey: Self.preferenceKey)
        guard ReadAloud.shouldSpeak(enabled: enabled, voiceOverRunning: UIAccessibility.isVoiceOverRunning) else {
            return
        }
        let language = self.language
        guard let text = text(ReadAloud.spokenLocale(language: language)), !text.isEmpty else { return }

        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        if let language {
            utterance.voice = AVSpeechSynthesisVoice(language: language)
        }
        synthesizer.speak(utterance)
    }
}
