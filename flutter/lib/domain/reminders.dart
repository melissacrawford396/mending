import 'completion.dart';

/// How an old save chose its clock. New schedules use the reminder list.
enum ReminderCadence {
  /// Yesterday's first daytime exercise. Loaded as one daily reminder.
  matchYesterday,

  /// The saved days and times.
  chooseDays;

  static ReminderCadence parse(String? name) {
    for (final cadence in ReminderCadence.values) {
      if (cadence.name == name) return cadence;
    }
    return ReminderCadence.matchYesterday;
  }
}

/// Sunday through Saturday, as [DateTime.weekday] numbers.
const weekdayOrder = <int>[
  DateTime.sunday,
  DateTime.monday,
  DateTime.tuesday,
  DateTime.wednesday,
  DateTime.thursday,
  DateTime.friday,
  DateTime.saturday,
];

const weekdayBubbles = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

const weekdayNames = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

const allWeekdays = <int>{
  DateTime.monday,
  DateTime.tuesday,
  DateTime.wednesday,
  DateTime.thursday,
  DateTime.friday,
  DateTime.saturday,
  DateTime.sunday,
};

/// Shown when the saved message is blank.
const defaultReminderMessage = 'Train your MiMi?';

/// Minutes offered on the snooze screen, when they still land today.
const snoozeMinuteChoices = [20, 60];

const reminderLaunchSnooze = 'snooze';
const reminderLaunchOpen = 'open';

/// The notification title. A blank message keeps [defaultReminderMessage].
String reminderMessage(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return defaultReminderMessage;
  return trimmed;
}

/// One saved reminder. [weekdays] uses [DateTime.weekday].
class DayReminder {
  const DayReminder({
    required this.id,
    required this.weekdays,
    required this.hour,
    required this.minute,
    this.enabled = true,
  });

  /// Every day at 3:00 PM. New rows start as a copy of this.
  static const everyday = DayReminder(
    id: 'everyday',
    weekdays: allWeekdays,
    hour: 15,
    minute: 0,
  );

  final String id;
  final Set<int> weekdays;
  final int hour;
  final int minute;

  /// Off keeps the days and time, and does not schedule this reminder.
  final bool enabled;

  DayReminder copyWith({
    Set<int>? weekdays,
    int? hour,
    int? minute,
    bool? enabled,
  }) {
    return DayReminder(
      id: id,
      weekdays: weekdays ?? this.weekdays,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'days': [...weekdays]..sort(),
    'hour': hour,
    'minute': minute,
    'enabled': enabled,
  };

  factory DayReminder.fromJson(Map<String, dynamic> json) {
    final rawDays = json['days'];
    final days = <int>{
      if (rawDays is List)
        for (final day in rawDays)
          if (day is int && day >= DateTime.monday && day <= DateTime.sunday)
            day,
    };
    return DayReminder(
      id: json['id'] as String? ?? 'reminder',
      weekdays: rawDays is List ? days : allWeekdays,
      hour: _clock(json['hour'], 15, 23),
      minute: _clock(json['minute'], 0, 59),
      enabled: json['enabled'] as bool? ?? true,
    );
  }
}

var _nextReminder = 0;

/// A new id for a row added with Add new reminder.
String newReminderId() {
  _nextReminder += 1;
  return '${DateTime.now().microsecondsSinceEpoch}-$_nextReminder';
}

/// Starts as every day at 3:00 PM.
DayReminder freshReminder() {
  return DayReminder(
    id: newReminderId(),
    weekdays: allWeekdays,
    hour: DayReminder.everyday.hour,
    minute: DayReminder.everyday.minute,
  );
}

const _keepSnooze = Object();

class ReminderSettings {
  const ReminderSettings({
    this.enabled = true,
    this.cadence = ReminderCadence.chooseDays,
    this.custom = const [DayReminder.everyday],
    this.message = defaultReminderMessage,
    this.fallbackHour = 15,
    this.fallbackMinute = 0,
    this.snoozeAt,
  });

  static const standard = ReminderSettings();

  final bool enabled;
  final ReminderCadence cadence;

  /// The reminder rows. First open is every day at 3:00 PM.
  final List<DayReminder> custom;

  /// Notification title. Blank keeps [defaultReminderMessage].
  final String message;

  /// Kept so an old Default save still loads. The list uses [custom].
  final int fallbackHour;
  final int fallbackMinute;

  /// One extra alert later today, from Snooze.
  final DateTime? snoozeAt;

  ReminderSettings copyWith({
    bool? enabled,
    ReminderCadence? cadence,
    List<DayReminder>? custom,
    String? message,
    int? fallbackHour,
    int? fallbackMinute,
    Object? snoozeAt = _keepSnooze,
  }) {
    return ReminderSettings(
      enabled: enabled ?? this.enabled,
      cadence: cadence ?? this.cadence,
      custom: custom ?? this.custom,
      message: message ?? this.message,
      fallbackHour: fallbackHour ?? this.fallbackHour,
      fallbackMinute: fallbackMinute ?? this.fallbackMinute,
      snoozeAt: identical(snoozeAt, _keepSnooze)
          ? this.snoozeAt
          : snoozeAt as DateTime?,
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'cadence': cadence.name,
    'custom': [for (final row in custom) row.toJson()],
    'message': message,
    'fallbackHour': fallbackHour,
    'fallbackMinute': fallbackMinute,
    if (snoozeAt != null) 'snoozeAt': snoozeAt!.toUtc().toIso8601String(),
  };

  factory ReminderSettings.fromJson(Object? raw) {
    if (raw is! Map) return ReminderSettings.standard;
    final json = Map<String, dynamic>.from(raw);
    final cadence = ReminderCadence.parse(json['cadence'] as String?);
    final fallbackHour = _clock(json['fallbackHour'], 15, 23);
    final fallbackMinute = _clock(json['fallbackMinute'], 0, 59);
    return ReminderSettings(
      enabled: json['enabled'] as bool? ?? true,
      cadence: ReminderCadence.chooseDays,
      custom: _remindersFrom(json, cadence, fallbackHour, fallbackMinute),
      message: json['message'] as String? ?? defaultReminderMessage,
      fallbackHour: fallbackHour,
      fallbackMinute: fallbackMinute,
      snoozeAt: _snoozeFrom(json['snoozeAt']),
    );
  }
}

/// One upcoming notification.
class ScheduledReminder {
  const ScheduledReminder({required this.id, required this.at});

  final String id;
  final DateTime at;
}

/// How many local days to put on the phone. Refreshed whenever the app opens.
const reminderHorizon = 14;

/// iOS keeps 64 pending notifications. Leave room for the hold-done alert.
const reminderCap = 60;

/// The notifications to arm from [now]. Times that have already passed are left out.
List<ScheduledReminder> upcomingReminders({
  required ReminderSettings settings,
  required List<Completion> completions,
  required String user,
  required DateTime now,
  int days = reminderHorizon,
}) {
  if (!settings.enabled) return const [];
  final local = now.toLocal();
  final start = DateTime(local.year, local.month, local.day);
  final upcoming = <ScheduledReminder>[];
  for (var offset = 0; offset < days; offset++) {
    final day = DateTime(start.year, start.month, start.day + offset);
    if (exercisedOn(completions, user, day)) continue;
    for (final reminder in settings.custom) {
      if (!reminder.enabled || !reminder.weekdays.contains(day.weekday)) {
        continue;
      }
      final at = DateTime(
        day.year,
        day.month,
        day.day,
        reminder.hour,
        reminder.minute,
      );
      if (!at.isAfter(now)) continue;
      upcoming.add(
        ScheduledReminder(id: '${reminder.id}-${_dayKey(day)}', at: at),
      );
    }
  }
  final snooze = settings.snoozeAt?.toLocal();
  if (snooze != null &&
      snooze.isAfter(now) &&
      _sameDay(snooze, local) &&
      !exercisedOn(completions, user, local)) {
    upcoming.add(ScheduledReminder(id: 'snooze-${_dayKey(local)}', at: snooze));
  }
  upcoming.sort((a, b) => a.at.compareTo(b.at));
  if (upcoming.length > reminderCap) {
    return upcoming.sublist(0, reminderCap);
  }
  return upcoming;
}

/// True when [user] already logged an exercise on the local calendar day of [day].
bool exercisedOn(List<Completion> completions, String user, DateTime day) {
  final local = day.toLocal();
  for (final row in completions) {
    if (row.user != user) continue;
    if (_sameDay(row.completedAt.toLocal(), local)) return true;
  }
  return false;
}

/// [minutes] from [now], or null when that lands on another day.
DateTime? snoozeAfter(DateTime now, int minutes) {
  final at = now.add(Duration(minutes: minutes));
  if (!_sameDay(at.toLocal(), now.toLocal())) return null;
  return at;
}

/// The minute choices that still land today.
List<int> snoozeChoices(DateTime now) {
  return [
    for (final minutes in snoozeMinuteChoices)
      if (snoozeAfter(now, minutes) != null) minutes,
  ];
}

/// A clock time later on the same local day as [now].
DateTime? snoozeAtClock(DateTime now, int hour, int minute) {
  final local = now.toLocal();
  final at = DateTime(local.year, local.month, local.day, hour, minute);
  if (!at.isAfter(local)) return null;
  return at;
}

/// Drops a snooze that has passed, left today, or followed an exercise.
DateTime? keptSnooze({
  required DateTime? snoozeAt,
  required List<Completion> completions,
  required String user,
  required DateTime now,
}) {
  if (snoozeAt == null) return null;
  final local = now.toLocal();
  final at = snoozeAt.toLocal();
  if (!at.isAfter(local) || !_sameDay(at, local)) return null;
  if (exercisedOn(completions, user, local)) return null;
  return at;
}

List<DayReminder> _remindersFrom(
  Map<String, dynamic> json,
  ReminderCadence cadence,
  int fallbackHour,
  int fallbackMinute,
) {
  if (cadence != ReminderCadence.chooseDays) {
    return [
      DayReminder(
        id: DayReminder.everyday.id,
        weekdays: allWeekdays,
        hour: fallbackHour,
        minute: fallbackMinute,
      ),
    ];
  }
  final customRaw = json['custom'];
  if (customRaw is! List) return ReminderSettings.standard.custom;
  return [
    for (final row in customRaw)
      if (row is Map) DayReminder.fromJson(Map<String, dynamic>.from(row)),
  ];
}

DateTime? _snoozeFrom(Object? raw) {
  if (raw is! String || raw.isEmpty) return null;
  return DateTime.tryParse(raw);
}

bool _sameDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

String _dayKey(DateTime day) {
  final month = day.month.toString().padLeft(2, '0');
  final date = day.day.toString().padLeft(2, '0');
  return '${day.year}-$month-$date';
}

int _clock(Object? raw, int fallback, int max) {
  final value = raw is int ? raw : fallback;
  if (value < 0 || value > max) return fallback;
  return value;
}
