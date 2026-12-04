import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ExerciseTimer")
    guard let messenger = registrar?.messenger() else { return }
    let channel = FlutterMethodChannel(
      name: "app.mending/exercise_timer",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      if call.method == "capabilities" {
        result([
          "available": false,
          "notificationsAllowed": false,
          "canPromote": false,
        ])
        return
      }
      result(false)
    }
  }
}
