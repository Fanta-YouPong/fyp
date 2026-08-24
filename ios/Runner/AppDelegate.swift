import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    registerNotificationSettingsChannel()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Canale `fyp/notifications`, gemello di quello Android in MainActivity.kt.
  ///
  /// Esisteva solo su Android. Su iOS la chiamata falliva con
  /// MissingPluginException, che il lato Dart intercetta restituendo `false`:
  /// il bottone «Apri impostazioni» del banner permessi non faceva nulla e non
  /// lo diceva. Qui apre la scheda dell'app nelle Impostazioni di sistema, che
  /// e' l'unico posto dove su iOS si riattiva un permesso negato.
  private func registerNotificationSettingsChannel() {
    guard let controller = window?.rootViewController as? FlutterViewController else {
      return
    }
    let channel = FlutterMethodChannel(
      name: "fyp/notifications",
      binaryMessenger: controller.binaryMessenger
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "openNotificationSettings" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let url = URL(string: UIApplication.openSettingsURLString),
            UIApplication.shared.canOpenURL(url) else {
        result(false)
        return
      }
      UIApplication.shared.open(url, options: [:]) { aperto in result(aperto) }
    }
  }
}
