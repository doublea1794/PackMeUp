import Foundation
import UserNotifications

/// Schedules one local "time to pack" notification per trip.
enum ReminderScheduler {
    private static var center: UNUserNotificationCenter { .current() }

    /// Asks for permission if needed. Returns whether notifications are allowed.
    static func requestAuthorization() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        default:
            return false
        }
    }

    /// Replaces any existing reminder for the trip with one at `trip.packBy` (if set and in the future).
    static func schedule(for trip: Trip) {
        cancel(for: trip)
        guard let packBy = trip.packBy, packBy > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "Time to pack"
        content.body = "Your \(trip.name) checklist is ready when you are."
        content.sound = .default

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: packBy)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        center.add(UNNotificationRequest(identifier: trip.uuid.uuidString, content: content, trigger: trigger))
    }

    static func cancel(for trip: Trip) {
        center.removePendingNotificationRequests(withIdentifiers: [trip.uuid.uuidString])
    }
}

/// Lets reminders show as banners even while the app is open.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
