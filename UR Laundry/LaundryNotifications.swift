//
//  LaundryNotifications.swift
//  UR Laundry
//
//  Milestone 6b: local notifications for a running cycle — a 5-minute warning
//  and an at-zero "done" alert — plus cancellation when the owner picks up.
//  Local notifications only: no Info.plist key or capability required.
//

import Foundation
import UserNotifications

/// Shows foreground notifications as banners (default iOS behavior hides them
/// while the app is active).
final class LaundryNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

enum LaundryNotifications {
    private static let delegate = LaundryNotificationDelegate()

    /// Configure the delegate and request permission. Call once at launch.
    static func start() async {
        UNUserNotificationCenter.current().delegate = delegate
        _ = try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])
    }

    /// Schedule the 5-minute warning (if applicable) and the at-zero alert.
    static func schedule(machineID: UUID, machineLabel: String, buildingName: String, endDate: Date) {
        let center = UNUserNotificationCenter.current()
        let now = Date()

        // 5-minute warning — only if the cycle is more than 5 minutes out.
        let warnDate = endDate.addingTimeInterval(-5 * 60)
        if warnDate > now {
            let content = UNMutableNotificationContent()
            content.title = "Laundry almost done"
            content.body = "\(machineLabel) in \(buildingName) finishes in 5 minutes."
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(
                timeInterval: warnDate.timeIntervalSince(now), repeats: false)
            center.add(UNNotificationRequest(identifier: warnID(machineID), content: content, trigger: trigger))
        }

        // At-zero "done" alert.
        if endDate > now {
            let content = UNMutableNotificationContent()
            content.title = "Laundry done"
            content.body = "\(machineLabel) in \(buildingName) is finished. Please pick up."
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(
                timeInterval: max(1, endDate.timeIntervalSince(now)), repeats: false)
            center.add(UNNotificationRequest(identifier: doneID(machineID), content: content, trigger: trigger))
        }
    }

    /// Whether the user has explicitly denied notification permission.
    static func isDenied() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .denied
    }

    /// Immediately notify the (mock) owner that someone nudged them to pick up.
    static func sendNudge(machineLabel: String, buildingName: String, occupant: String?) {
        let content = UNMutableNotificationContent()
        content.title = "Pickup reminder"
        if let occupant {
            content.body = "\(occupant), your laundry in \(buildingName) (\(machineLabel)) is done — someone needs the machine."
        } else {
            content.body = "Your laundry in \(buildingName) (\(machineLabel)) is done — someone needs the machine."
        }
        content.sound = .default
        // Immediate delivery (nil trigger).
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    /// Cancel any pending/delivered notifications for a machine (on pickup).
    static func cancel(machineID: UUID) {
        let center = UNUserNotificationCenter.current()
        let ids = [warnID(machineID), doneID(machineID)]
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    private static func warnID(_ id: UUID) -> String { "\(id.uuidString)-warning" }
    private static func doneID(_ id: UUID) -> String { "\(id.uuidString)-done" }
}
