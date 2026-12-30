import AVFoundation
import AuthenticationServices
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var precise: PreciseRecognizer?
  private var reminders: StreakReminders?
  private var signIn: BrowserSignIn?
  private var scanner: BarcodeScanner?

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
    let scanRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "SteepedScan")
    scanner = BarcodeScanner(messenger: scanRegistrar!.messenger())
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

/// Reads the barcode on a book with the camera. In this file rather than its
/// own so the project file needs no entry for it.
final class BarcodeScanner: NSObject {
  init(messenger: FlutterBinaryMessenger) {
    super.init()
    FlutterMethodChannel(name: "steeped/scan", binaryMessenger: messenger)
      .setMethodCallHandler { [weak self] call, result in
        switch call.method {
        case "available":
          result(AVCaptureDevice.default(for: .video) != nil)
        case "isbn":
          let words = call.arguments as? [String: String] ?? [:]
          AVCaptureDevice.requestAccess(for: .video) { granted in
            DispatchQueue.main.async {
              guard granted else {
                result(FlutterError(code: "denied", message: nil, details: nil))
                return
              }
              self?.show(words, result)
            }
          }
        default:
          result(FlutterMethodNotImplemented)
        }
      }
  }

  private func show(_ words: [String: String], _ result: @escaping FlutterResult) {
    var top = UIApplication.shared.connectedScenes
      .compactMap { ($0 as? UIWindowScene)?.keyWindow }
      .first?.rootViewController
    while let next = top?.presentedViewController { top = next }
    guard let host = top, !(host is BarcodeViewController) else {
      result(nil)
      return
    }
    let camera = BarcodeViewController(
      hint: words["hint"] ?? "", cancel: words["cancel"] ?? "", done: result)
    camera.modalPresentationStyle = .fullScreen
    host.present(camera, animated: true)
  }
}

/// The camera, full screen, until it sees a book's number or is closed.
final class BarcodeViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
  private let session = AVCaptureSession()
  private let queue = DispatchQueue(label: "steeped.scan")
  private lazy var preview = AVCaptureVideoPreviewLayer(session: session)
  private let hint: String
  private let cancel: String
  private var done: FlutterResult?

  init(hint: String, cancel: String, done: @escaping FlutterResult) {
    self.hint = hint
    self.cancel = cancel
    self.done = done
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { fatalError("not used") }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black
    preview.videoGravity = .resizeAspectFill
    view.layer.addSublayer(preview)

    let label = UILabel()
    label.text = hint
    label.textColor = .white
    label.textAlignment = .center
    label.numberOfLines = 0
    label.font = .preferredFont(forTextStyle: .headline)
    label.adjustsFontForContentSizeCategory = true
    label.shadowColor = .black
    label.shadowOffset = CGSize(width: 0, height: 1)

    let close = UIButton(type: .system)
    close.setTitle(cancel, for: .normal)
    close.tintColor = .white
    close.titleLabel?.font = .preferredFont(forTextStyle: .body)
    close.titleLabel?.adjustsFontForContentSizeCategory = true
    close.addTarget(self, action: #selector(closed), for: .touchUpInside)

    for item in [label, close] {
      item.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(item)
    }
    let safe = view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      close.topAnchor.constraint(equalTo: safe.topAnchor, constant: 8),
      close.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
      close.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
      label.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 24),
      label.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -24),
      label.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -32),
    ])

    queue.async { [weak self] in self?.start() }
  }

  private func start() {
    guard let device = AVCaptureDevice.default(for: .video),
      let input = try? AVCaptureDeviceInput(device: device),
      session.canAddInput(input)
    else {
      DispatchQueue.main.async { [weak self] in self?.finish(nil) }
      return
    }
    session.beginConfiguration()
    session.addInput(input)
    let output = AVCaptureMetadataOutput()
    if session.canAddOutput(output) {
      session.addOutput(output)
      output.setMetadataObjectsDelegate(self, queue: .main)
      // a book's number is an EAN-13
      if output.availableMetadataObjectTypes.contains(.ean13) {
        output.metadataObjectTypes = [.ean13]
      }
    }
    session.commitConfiguration()
    session.startRunning()
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    preview.frame = view.bounds
    // an iPad may be held any way up
    if let connection = preview.connection, connection.isVideoOrientationSupported {
      switch view.window?.windowScene?.interfaceOrientation {
      case .landscapeLeft: connection.videoOrientation = .landscapeLeft
      case .landscapeRight: connection.videoOrientation = .landscapeRight
      case .portraitUpsideDown: connection.videoOrientation = .portraitUpsideDown
      default: connection.videoOrientation = .portrait
      }
    }
  }

  func metadataOutput(
    _ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject],
    from connection: AVCaptureConnection
  ) {
    for case let code as AVMetadataMachineReadableCodeObject in objects {
      // other things with bars on them are passed over: books start 978 or 979
      guard let number = code.stringValue,
        number.hasPrefix("978") || number.hasPrefix("979")
      else { continue }
      UINotificationFeedbackGenerator().notificationOccurred(.success)
      finish(number)
      return
    }
  }

  @objc private func closed() { finish(nil) }

  /// Answers once, however it ends.
  private func finish(_ number: String?) {
    guard let answer = done else { return }
    done = nil
    queue.async { [session] in session.stopRunning() }
    dismiss(animated: true) { answer(number) }
  }
}
