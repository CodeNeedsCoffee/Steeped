import Flutter
import Foundation
import UserNotifications

/// Streak reminders on iOS: answers the `steeped/reminders` channel the same
/// way MainActivity does on Android (`schedule`, `cancel`), so the Dart side
/// (lib/features/streaks/reminder_service.dart) is shared.
///
/// One local notification at a time, no server and no push service. The
/// title and body arrive already localised. The notification permission is
/// asked from Dart (permission_handler) after the in-app explanation.
final class StreakReminders: NSObject, UNUserNotificationCenterDelegate {
  private static let id = "streak_reminder"
  private static let testId = "streak_reminder_test"
  private let channel: FlutterMethodChannel
  private let center = UNUserNotificationCenter.current()

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "steeped/reminders", binaryMessenger: messenger)
    super.init()
    // Lets the reminder (and Settings' test reminder) show while the app is
    // open; iOS hides notifications in the foreground otherwise.
    center.delegate = self
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result)
    }
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "schedule":
      let args = call.arguments as? [String: Any] ?? [:]
      let atMs = (args["at"] as? NSNumber)?.doubleValue ?? 0
      let content = UNMutableNotificationContent()
      content.title = args["title"] as? String ?? ""
      content.body = args["body"] as? String ?? ""
      content.sound = .default
      let delay = max(1, atMs / 1000 - Date().timeIntervalSince1970)
      let request = UNNotificationRequest(
        // The test reminder has its own identifier so it never replaces
        // the real one.
        identifier: (args["test"] as? Bool ?? false) ? Self.testId : Self.id,
        content: content,
        trigger: UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
      )
      // Same identifier: replaces the reminder already waiting.
      center.add(request) { error in
        DispatchQueue.main.async {
          if let error {
            result(FlutterError(code: "schedule", message: error.localizedDescription, details: nil))
          } else {
            result(nil)
          }
        }
      }
    case "cancel":
      center.removePendingNotificationRequests(withIdentifiers: [Self.id])
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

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
    // Tapping it just opens the app, which iOS has already done.
    completionHandler()
  }
}
