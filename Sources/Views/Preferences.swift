import SwiftUI

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: Self { self }

    var label: String {
        switch self {
        case .system: "Automatique"
        case .light: "Clair"
        case .dark: "Sombre"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// `UserDefaults` keys of the settings screen.
enum PreferenceKey {
    static let appearance = "appearance"
    static let haptics = "hapticsEnabled"
    static let scheduleReminder = "scheduleReminderEnabled"
    static let alarmNotice = "alarmNoticeEnabled"
}
