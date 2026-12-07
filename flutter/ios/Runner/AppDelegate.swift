import AudioToolbox
import Flutter
import UIKit
import UserNotifications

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
      if call.method == "scheduleHoldAlert" {
        scheduleHoldAlert(call: call, result: result)
        return
      }
      if call.method == "cancelHoldAlert" {
        UNUserNotificationCenter.current()
          .removePendingNotificationRequests(withIdentifiers: ["hold-done"])
        result(nil)
        return
      }
      if call.method == "listAlertSounds" {
        result([["uri": "", "title": "Default"]])
        return
      }
      if call.method == "playAlertSound" {
        AudioServicesPlaySystemSound(1007)
        result(nil)
        return
      }
      if call.method == "stopAlertSound" {
        result(nil)
        return
      }
      result(false)
    }
  }
}

private func scheduleHoldAlert(call: FlutterMethodCall, result: @escaping FlutterResult) {
  let args = call.arguments as? [String: Any]
  let endsAt = (args?["endsAt"] as? NSNumber)?.doubleValue ?? 0
  let name = args?["name"] as? String ?? "Exercise"
  let seconds = max(endsAt / 1000.0 - Date().timeIntervalSince1970, 1)
  let sound = args?["sound"] as? Bool ?? false
  UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
    if !granted {
      DispatchQueue.main.async { result(false) }
      return
    }
    let content = UNMutableNotificationContent()
    content.title = name
    content.body = "Done"
    if sound {
      content.sound = .default
    }
    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
    let request = UNNotificationRequest(identifier: "hold-done", content: content, trigger: trigger)
    UNUserNotificationCenter.current().add(request) { _ in
      DispatchQueue.main.async { result(true) }
    }
  }
}
