import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var precise: PreciseRecognizer?
  private var reminders: StreakReminders?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Gets this phone's push address from Apple. It asks the person nothing: the
    // permission prompt comes only when they turn a notification on.
    application.registerForRemoteNotifications()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SteepedPrecise")
    precise = PreciseRecognizer(messenger: registrar!.messenger())
    let reminderRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "SteepedReminders")
    reminders = StreakReminders(messenger: reminderRegistrar!.messenger())
  }
}
