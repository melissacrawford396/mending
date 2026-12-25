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
    UNUserNotificationCenter.current().delegate = self
    registerReminderCategory()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func applicationDidBecomeActive(_ application: UIApplication) {
    UNUserNotificationCenter.current()
      .removeDeliveredNotifications(withIdentifiers: ["hold-done"])
    super.applicationDidBecomeActive(application)
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if notification.request.identifier == "hold-done",
       UIApplication.shared.applicationState == .active {
      completionHandler([])
      return
    }
    super.userNotificationCenter(
      center,
      willPresent: notification,
      withCompletionHandler: completionHandler
    )
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    if response.notification.request.identifier.hasPrefix("reminder-") {
      if response.actionIdentifier == reminderSnoozeAction {
        pendingReminderAction = reminderSnoozeAction
      } else if response.actionIdentifier == reminderOpenAction {
        pendingReminderAction = reminderOpenAction
      }
    }
    super.userNotificationCenter(
      center,
      didReceive: response,
      withCompletionHandler: completionHandler
    )
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ExerciseTimer")
    guard let messenger = registrar?.messenger() else { return }
    let channel = FlutterMethodChannel(
      name: "app.mending/exercise_timer",
      binaryMessenger: messenger
    )
    let reminders = FlutterMethodChannel(
      name: "app.mending/reminders",
      binaryMessenger: messenger
    )
    reminders.setMethodCallHandler { call, result in
      if call.method == "allowed" {
        reminderPermission(result: result)
        return
      }
      if call.method == "requestPermission" {
        requestReminderPermission(result: result)
        return
      }
      if call.method == "openSettings" {
        openReminderSettings(result: result)
        return
      }
      if call.method == "schedule" {
        scheduleReminders(call: call, result: result)
        return
      }
      if call.method == "takeAction" {
        let action = pendingReminderAction
        pendingReminderAction = nil
        result(action)
        return
      }
      result(FlutterMethodNotImplemented)
    }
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
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["hold-done"])
        center.removeDeliveredNotifications(withIdentifiers: ["hold-done"])
        result(nil)
        return
      }
      if call.method == "listAlertSounds" {
        result([["uri": "", "title": "Default"]])
        return
      }
      if call.method == "playAlertSound" {
        AudioServicesPlayAlertSound(1007)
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
    content.title = "Exercise complete"
    content.body = name
    if sound {
      content.sound = .default
    }
    if #available(iOS 15.0, *) {
      content.interruptionLevel = .passive
    }
    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
    let request = UNNotificationRequest(identifier: "hold-done", content: content, trigger: trigger)
    UNUserNotificationCenter.current().add(request) { _ in
      DispatchQueue.main.async { result(true) }
    }
  }
}

private let reminderCategoryId = "mending-reminder"
private let reminderSnoozeAction = "snooze"
private let reminderOpenAction = "open"
private var pendingReminderAction: String?

private func registerReminderCategory() {
  let snooze = UNNotificationAction(
    identifier: reminderSnoozeAction,
    title: "Snooze",
    options: [.foreground]
  )
  let open = UNNotificationAction(
    identifier: reminderOpenAction,
    title: "Open",
    options: [.foreground]
  )
  let category = UNNotificationCategory(
    identifier: reminderCategoryId,
    actions: [snooze, open],
    intentIdentifiers: [],
    options: []
  )
  UNUserNotificationCenter.current().setNotificationCategories([category])
}

private func reminderPermission(result: @escaping FlutterResult) {
  UNUserNotificationCenter.current().getNotificationSettings { settings in
    let allowed = settings.authorizationStatus == .authorized
      || settings.authorizationStatus == .provisional
      || settings.authorizationStatus == .ephemeral
    DispatchQueue.main.async { result(allowed) }
  }
}

private func requestReminderPermission(result: @escaping FlutterResult) {
  UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
    DispatchQueue.main.async { result(granted) }
  }
}

private func openReminderSettings(result: @escaping FlutterResult) {
  DispatchQueue.main.async {
    if let url = URL(string: UIApplication.openSettingsURLString) {
      UIApplication.shared.open(url)
    }
    result(nil)
  }
}

private func scheduleReminders(call: FlutterMethodCall, result: @escaping FlutterResult) {
  let args = call.arguments as? [String: Any]
  let times = args?["times"] as? [[String: Any]] ?? []
  let raw = (args?["message"] as? String)?
    .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
  let message = raw.isEmpty ? "Train your MiMi?" : raw
  let center = UNUserNotificationCenter.current()
  center.getPendingNotificationRequests { pending in
    let stale = pending.map(\.identifier).filter { $0.hasPrefix("reminder-") }
    center.removePendingNotificationRequests(withIdentifiers: stale)
    let group = DispatchGroup()
    for entry in times {
      let id = entry["id"] as? String ?? ""
      let at = (entry["at"] as? NSNumber)?.doubleValue ?? 0
      let seconds = at / 1000.0 - Date().timeIntervalSince1970
      if seconds < 1 || id.isEmpty { continue }
      let content = UNMutableNotificationContent()
      content.title = message
      content.sound = .default
      content.categoryIdentifier = reminderCategoryId
      let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
      let request = UNNotificationRequest(
        identifier: "reminder-\(id)",
        content: content,
        trigger: trigger
      )
      group.enter()
      center.add(request) { _ in group.leave() }
    }
    group.notify(queue: .main) { result(nil) }
  }
}
