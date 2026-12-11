import 'completion.dart';

/// How a reminder picks its clock.
enum ReminderCadence {
  /// Yesterday's first daytime exercise, snapped to the half hour.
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

const weekdayBubbles = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];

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

/// 9:00 PM through 8:59 AM. 9:00 AM is the first time that can be used.
bool quietHours(DateTime time) {
  final local = time.toLocal();
  return local.hour < 9 || local.hour >= 21;
}

/// Back to the half hour the time sits in.
///
/// Minutes 00–29 stay on the hour. Minutes 30–59 move to :30.
/// 3:15 PM becomes 3:00 PM. 3:59 PM becomes 3:30 PM.
DateTime snapHalfHour(DateTime time) {
  final local = time.toLocal();
  final minute = local.minute < 30 ? 0 : 30;
  return DateTime(local.year, local.month, local.day, local.hour, minute);
}

/// Shown when the saved message is blank.
const defaultReminderMessage = 'Train your MiMi?';

/// The notification title. A blank message keeps [defaultReminderMessage].
String reminderMessage(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return defaultReminderMessage;
  return trimmed;
}

/// One saved custom reminder. [weekdays] uses [DateTime.weekday].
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

class ReminderSettings {
  const ReminderSettings({
    this.enabled = true,
    this.cadence = ReminderCadence.matchYesterday,
    this.custom = const [DayReminder.everyday],
    this.message = defaultReminderMessage,
    this.fallbackHour = 15,
    this.fallbackMinute = 0,
  });

  static const standard = ReminderSettings();

  final bool enabled;
  final ReminderCadence cadence;

  /// Kept even while [cadence] is [ReminderCadence.matchYesterday].
  final List<DayReminder> custom;

  /// Notification title. Blank keeps [defaultReminderMessage].
  final String message;

  /// Used when yesterday has no exercise outside quiet hours.
  final int fallbackHour;
  final int fallbackMinute;

  ReminderSettings copyWith({
    bool? enabled,
    ReminderCadence? cadence,
    List<DayReminder>? custom,
    String? message,
    int? fallbackHour,
    int? fallbackMinute,
  }) {
    return ReminderSettings(
      enabled: enabled ?? this.enabled,
      cadence: cadence ?? this.cadence,
      custom: custom ?? this.custom,
      message: message ?? this.message,
      fallbackHour: fallbackHour ?? this.fallbackHour,
      fallbackMinute: fallbackMinute ?? this.fallbackMinute,
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'cadence': cadence.name,
    'custom': [for (final row in custom) row.toJson()],
    'message': message,
    'fallbackHour': fallbackHour,
    'fallbackMinute': fallbackMinute,
  };

  factory ReminderSettings.fromJson(Object? raw) {
    if (raw is! Map) return ReminderSettings.standard;
    final json = Map<String, dynamic>.from(raw);
    final customRaw = json['custom'];
    return ReminderSettings(
      enabled: json['enabled'] as bool? ?? true,
      cadence: ReminderCadence.parse(json['cadence'] as String?),
      custom: customRaw is List
          ? [
              for (final row in customRaw)
                if (row is Map)
                  DayReminder.fromJson(Map<String, dynamic>.from(row)),
            ]
          : ReminderSettings.standard.custom,
      message: json['message'] as String? ?? defaultReminderMessage,
      fallbackHour: _clock(json['fallbackHour'], 15, 23),
      fallbackMinute: _clock(json['fallbackMinute'], 0, 59),
    );
  }
}

/// One upcoming notification.
class ScheduledReminder {
  const ScheduledReminder({required this.id, required this.at});

  final String id;
  final DateTime at;
}

/// Clock for [day] from the previous local day's first exercise outside
/// quiet hours, snapped to the half hour. [fallbackHour] and [fallbackMinute]
/// when that day has none.
DateTime automaticReminder(
  List<Completion> completions,
  DateTime day, {
  int fallbackHour = 15,
  int fallbackMinute = 0,
}) {
  final local = day.toLocal();
  final date = DateTime(local.year, local.month, local.day);
  final previous = date.subtract(const Duration(days: 1));
  DateTime? earliest;
  for (final row in completions) {
    final at = row.completedAt.toLocal();
    if (!_sameDay(at, previous) || quietHours(at)) continue;
    if (earliest == null || at.isBefore(earliest)) earliest = at;
  }
  if (earliest == null) {
    return DateTime(
      date.year,
      date.month,
      date.day,
      fallbackHour,
      fallbackMinute,
    );
  }
  final snapped = snapHalfHour(earliest);
  return DateTime(
    date.year,
    date.month,
    date.day,
    snapped.hour,
    snapped.minute,
  );
}

/// How many local days to put on the phone. Refreshed whenever the app opens.
const reminderHorizon = 14;

/// iOS keeps 64 pending notifications. Leave room for the hold-done alert.
const reminderCap = 60;

/// The notifications to arm from [now]. Times that have already passed are left out.
List<ScheduledReminder> upcomingReminders({
  required ReminderSettings settings,
  required List<Completion> completions,
  required DateTime now,
  int days = reminderHorizon,
}) {
  if (!settings.enabled) return const [];
  final local = now.toLocal();
  final start = DateTime(local.year, local.month, local.day);
  final upcoming = <ScheduledReminder>[];
  for (var offset = 0; offset < days; offset++) {
    final day = DateTime(start.year, start.month, start.day + offset);
    if (settings.cadence == ReminderCadence.matchYesterday) {
      final at = automaticReminder(
        completions,
        day,
        fallbackHour: settings.fallbackHour,
        fallbackMinute: settings.fallbackMinute,
      );
      if (!at.isAfter(now)) continue;
      upcoming.add(ScheduledReminder(id: 'auto-${_dayKey(day)}', at: at));
      continue;
    }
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
  upcoming.sort((a, b) => a.at.compareTo(b.at));
  if (upcoming.length > reminderCap) {
    return upcoming.sublist(0, reminderCap);
  }
  return upcoming;
}

/// "Every day", or the selected names in Sunday-first order.
String reminderDaysLabel(Set<int> weekdays) {
  if (weekdays.containsAll(allWeekdays)) return 'Every day';
  final names = <String>[
    for (var index = 0; index < weekdayOrder.length; index++)
      if (weekdays.contains(weekdayOrder[index])) weekdayNames[index],
  ];
  if (names.isEmpty) return 'No days';
  return names.join(', ');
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
