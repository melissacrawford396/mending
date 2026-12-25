import 'dart:io';

import 'package:flutter/services.dart';

import '../domain/reminders.dart';

const _channel = MethodChannel('app.mending/reminders');

/// Replaces every upcoming reminder. Tests can swap this.
Future<void> Function(List<ScheduledReminder> times, String message)
replaceReminders = _replaceReminders;

/// Null when this device does not show reminders, or the call could not ask.
/// False when the person denied the prompt.
Future<bool?> Function() requestReminderPermission = _requestReminderPermission;

Future<bool> Function() reminderNotificationsAllowed =
    _reminderNotificationsAllowed;

Future<void> Function() openReminderSettings = _openReminderSettings;

/// `snooze` or `open` when an expanded alert opened the app. Tests can swap this.
Future<String?> Function() takeReminderAction = _takeReminderAction;

Future<void> _replaceReminders(
  List<ScheduledReminder> times,
  String message,
) async {
  if (!Platform.isAndroid && !Platform.isIOS) return;
  try {
    await _channel.invokeMethod<void>('schedule', {
      'message': reminderMessage(message),
      'times': [
        for (final time in times)
          {'id': time.id, 'at': time.at.millisecondsSinceEpoch},
      ],
    });
  } on MissingPluginException {
    return;
  } on PlatformException {
    return;
  }
}

Future<bool?> _requestReminderPermission() async {
  if (!Platform.isAndroid && !Platform.isIOS) return null;
  try {
    return await _channel.invokeMethod<bool>('requestPermission');
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

Future<bool> _reminderNotificationsAllowed() async {
  if (!Platform.isAndroid && !Platform.isIOS) return true;
  try {
    return await _channel.invokeMethod<bool>('allowed') ?? false;
  } on MissingPluginException {
    return true;
  } on PlatformException {
    return false;
  }
}

Future<void> _openReminderSettings() async {
  if (!Platform.isAndroid && !Platform.isIOS) return;
  try {
    await _channel.invokeMethod<void>('openSettings');
  } on MissingPluginException {
    return;
  } on PlatformException {
    return;
  }
}

Future<String?> _takeReminderAction() async {
  if (!Platform.isAndroid && !Platform.isIOS) return null;
  try {
    return await _channel.invokeMethod<String>('takeAction');
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}
