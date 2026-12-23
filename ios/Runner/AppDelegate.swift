import AuthenticationServices
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var precise: PreciseRecognizer?
  private var reminders: StreakReminders?
  private var signIn: BrowserSignIn?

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
    let signInRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "SteepedSignIn")
    signIn = BrowserSignIn(messenger: signInRegistrar!.messenger())
  }
}

/// Apple and Google sign-in in the system's sheet, which hands back the
/// steeped:// address it was sent to, or nothing when it is closed.
final class BrowserSignIn: NSObject, ASWebAuthenticationPresentationContextProviding {
  private var session: ASWebAuthenticationSession?

  init(messenger: FlutterBinaryMessenger) {
    super.init()
    FlutterMethodChannel(name: "steeped/signin", binaryMessenger: messenger)
      .setMethodCallHandler { [weak self] call, result in
        guard call.method == "open", let text = call.arguments as? String,
          let url = URL(string: text)
        else {
          result(FlutterMethodNotImplemented)
          return
        }
        self?.open(url, result)
      }
  }

  private func open(_ url: URL, _ result: @escaping FlutterResult) {
    let started = ASWebAuthenticationSession(url: url, callbackURLScheme: "steeped") { back, _ in
      result(back?.absoluteString)
    }
    started.presentationContextProvider = self
    session = started
    if !started.start() { result(nil) }
  }

  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    UIApplication.shared.connectedScenes
      .compactMap { ($0 as? UIWindowScene)?.keyWindow }
      .first ?? ASPresentationAnchor()
  }
}
