import Foundation
import UserNotifications

/// Avisos mediante notificaciones normales, con tu grabación como sonido.
enum NotificationScheduler {
    static func isAuthorized(askIfNeeded: Bool) async -> Bool {
        let center = UNUserNotificationCenter.current()
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            guard askIfNeeded else { return false }
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        default:
            return false
        }
    }

    static func schedule(_ request: AlertRequest) async throws {
        let content = UNMutableNotificationContent()
        content.title = request.title
        content.body = request.body
        if let sound = request.sound {
            content.sound = UNNotificationSound(named: UNNotificationSoundName(rawValue: sound))
        } else {
            content.sound = .default
        }
        if let reminderID = request.reminderID {
            content.userInfo = [NotificationHandler.reminderKey: reminderID.uuidString]
        }

        let parts = Calendar.spanish.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: request.date
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        try await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: request.id.uuidString, content: content, trigger: trigger)
        )
    }

    static func cancel(_ id: UUID) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id.uuidString])
        center.removeDeliveredNotifications(withIdentifiers: [id.uuidString])
    }

    static func scheduledIDs() async -> Set<UUID> {
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return Set(requests.compactMap { UUID(uuidString: $0.identifier) })
    }
}

/// Decide qué pasa cuando llega una notificación con la app abierta y cuando la tocas.
final class NotificationHandler: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationHandler()
    static let reminderKey = "aviso"

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let value = response.notification.request.content.userInfo[Self.reminderKey] as? String
        if let value, let id = UUID(uuidString: value) {
            Task { @MainActor in ReminderStore.shared.listen(to: id) }
        }
        completionHandler()
    }
}
