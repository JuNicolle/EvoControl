import Foundation
import UserNotifications

/// Where the store sends its notifications.
@MainActor
protocol Notifying {
    /// Replaces every planned schedule reminder by `notices`.
    func replaceReminders(_ notices: [Notice]) async
    /// Shows a notification now.
    func post(_ notice: Notice) async
}

/// Does nothing: previews and unit tests.
struct SilentNotifier: Notifying {
    func replaceReminders(_ notices: [Notice]) async {}
    func post(_ notice: Notice) async {}
}

/// Local notifications through the system.
struct SystemNotifier: Notifying {
    private var center: UNUserNotificationCenter { .current() }

    func replaceReminders(_ notices: [Notice]) async {
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(
            withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix("reminder-") })
        for notice in notices { await post(notice) }
    }

    func post(_ notice: Notice) async {
        guard await isAllowed() else { return }
        let content = UNMutableNotificationContent()
        content.title = notice.title
        content.body = notice.body
        content.sound = .default
        var trigger: UNNotificationTrigger?
        if let date = notice.fireDate {
            let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
            trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        }
        try? await center.add(UNNotificationRequest(identifier: notice.id, content: content, trigger: trigger))
    }

    /// Asks the first time, then follows the user's answer.
    private func isAllowed() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        case .authorized, .provisional, .ephemeral: return true
        default: return false
        }
    }
}
