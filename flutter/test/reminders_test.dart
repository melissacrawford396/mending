import 'package:flutter_test/flutter_test.dart';
import 'package:mending/data/store.dart';
import 'package:mending/domain/completion.dart';
import 'package:mending/domain/profile.dart';
import 'package:mending/domain/reminders.dart';

void main() {
  Completion at(DateTime time, {String user = melissaProfileId}) {
    return Completion(
      user: user,
      movementId: 'arch-roll',
      completedAt: time,
      sets: 1,
      reps: 1,
    );
  }

  List<ScheduledReminder> upcoming({
    ReminderSettings settings = ReminderSettings.standard,
    List<Completion> completions = const [],
    String user = melissaProfileId,
    required DateTime now,
  }) {
    return upcomingReminders(
      settings: settings,
      completions: completions,
      user: user,
      now: now,
    );
  }

  test('a time that has already passed today is skipped', () {
    final times = upcoming(
      completions: [at(DateTime(2026, 12, 10, 15, 15))],
      now: DateTime(2026, 12, 11, 15, 10),
    );
    expect(
      times.map((row) => row.at),
      isNot(contains(DateTime(2026, 12, 11, 15))),
    );
    expect(times.first.at, DateTime(2026, 12, 12, 15));
  });

  test('the first-open list is every day at 3:00 PM', () {
    final times = upcoming(now: DateTime(2026, 12, 11, 8));
    expect(times, hasLength(14));
    expect(times.first.at, DateTime(2026, 12, 11, 15));
    expect(times.last.at, DateTime(2026, 12, 24, 15));
  });

  test('an edited time and extra rows keep those days and times', () {
    final times = upcoming(
      settings: const ReminderSettings(
        custom: [
          DayReminder(
            id: 'nights',
            weekdays: {DateTime.monday, DateTime.wednesday},
            hour: 22,
            minute: 0,
          ),
          DayReminder(
            id: 'morning',
            weekdays: {DateTime.friday},
            hour: 8,
            minute: 30,
          ),
        ],
      ),
      completions: [at(DateTime(2026, 12, 10, 15, 15))],
      now: DateTime(2026, 12, 11, 8),
    );
    expect(times.map((row) => row.at), [
      DateTime(2026, 12, 11, 8, 30),
      DateTime(2026, 12, 14, 22),
      DateTime(2026, 12, 16, 22),
      DateTime(2026, 12, 18, 8, 30),
      DateTime(2026, 12, 21, 22),
      DateTime(2026, 12, 23, 22),
    ]);
  });

  test('a completion today drops today and leaves later days', () {
    final times = upcoming(
      completions: [at(DateTime(2026, 12, 11, 10))],
      now: DateTime(2026, 12, 11, 8),
    );
    expect(
      times.map((row) => row.at),
      isNot(contains(DateTime(2026, 12, 11, 15))),
    );
    expect(times.first.at, DateTime(2026, 12, 12, 15));
    expect(times, hasLength(13));
  });

  test('a completion on another profile today still schedules today', () {
    final times = upcoming(
      completions: [at(DateTime(2026, 12, 11, 10), user: 'other')],
      now: DateTime(2026, 12, 11, 8),
    );
    expect(times.first.at, DateTime(2026, 12, 11, 15));
  });

  test('an off reminder, reminders off, or no days schedules nothing', () {
    final now = DateTime(2026, 12, 11, 8);
    expect(
      upcoming(
        settings: const ReminderSettings(
          custom: [
            DayReminder(
              id: 'off',
              weekdays: allWeekdays,
              hour: 15,
              minute: 0,
              enabled: false,
            ),
          ],
        ),
        now: now,
      ),
      isEmpty,
    );
    expect(
      upcoming(settings: const ReminderSettings(enabled: false), now: now),
      isEmpty,
    );
    expect(
      upcoming(
        settings: const ReminderSettings(
          custom: [DayReminder(id: 'none', weekdays: {}, hour: 15, minute: 0)],
        ),
        now: now,
      ),
      isEmpty,
    );
  });

  test('an old Default save loads as every day at the saved fallback time', () {
    final loaded = ReminderSettings.fromJson({
      'enabled': true,
      'cadence': 'matchYesterday',
      'fallbackHour': 10,
      'fallbackMinute': 30,
      'custom': [
        {
          'id': 'nights',
          'days': [DateTime.monday],
          'hour': 22,
          'minute': 0,
          'enabled': true,
        },
      ],
    });
    expect(loaded.custom, hasLength(1));
    expect(loaded.custom.single.hour, 10);
    expect(loaded.custom.single.minute, 30);
    expect(loaded.custom.single.weekdays, allWeekdays);
    expect(loaded.fallbackHour, 10);
    expect(loaded.cadence, ReminderCadence.chooseDays);
    final times = upcoming(settings: loaded, now: DateTime(2026, 12, 11, 8));
    expect(times.first.at, DateTime(2026, 12, 11, 10, 30));
  });

  test('an old Custom save keeps its rows', () {
    final loaded = ReminderSettings.fromJson({
      'enabled': true,
      'cadence': 'chooseDays',
      'custom': [
        {
          'id': 'nights',
          'days': [DateTime.saturday, DateTime.sunday],
          'hour': 22,
          'minute': 5,
          'enabled': false,
        },
      ],
    });
    expect(loaded.custom.single.id, 'nights');
    expect(loaded.custom.single.hour, 22);
    expect(loaded.custom.single.minute, 5);
    expect(loaded.custom.single.enabled, isFalse);
    expect(loaded.custom.single.weekdays, {
      DateTime.saturday,
      DateTime.sunday,
    });
  });

  test('a snooze later today is armed, and a completion today drops it', () {
    final now = DateTime(2026, 12, 11, 15, 10);
    final snooze = DateTime(2026, 12, 11, 15, 30);
    final armed = upcoming(
      settings: ReminderSettings(snoozeAt: snooze),
      completions: [at(DateTime(2026, 12, 10, 15))],
      now: now,
    );
    expect(armed.map((row) => row.at), contains(snooze));
    final skipped = upcoming(
      settings: ReminderSettings(snoozeAt: snooze),
      completions: [at(DateTime(2026, 12, 11, 15, 5))],
      now: now,
    );
    expect(skipped.map((row) => row.at), isNot(contains(snooze)));
    expect(
      keptSnooze(
        snoozeAt: snooze,
        completions: [at(DateTime(2026, 12, 11, 15, 5))],
        user: melissaProfileId,
        now: now,
      ),
      isNull,
    );
  });

  test('20 min and 60 min are offered only when they still land today', () {
    expect(snoozeChoices(DateTime(2026, 12, 11, 15)), [20, 60]);
    expect(snoozeChoices(DateTime(2026, 12, 11, 23, 10)), [20]);
    expect(snoozeChoices(DateTime(2026, 12, 11, 23, 50)), isEmpty);
    expect(
      snoozeAtClock(DateTime(2026, 12, 11, 15), 16, 0),
      DateTime(2026, 12, 11, 16),
    );
    expect(snoozeAtClock(DateTime(2026, 12, 11, 15), 14, 0), isNull);
  });

  test('the stored default is every day at 3:00 PM', () {
    final row = ReminderSettings.standard.custom.single;
    expect(ReminderSettings.standard.enabled, isTrue);
    expect(ReminderSettings.standard.cadence, ReminderCadence.chooseDays);
    expect(row.hour, 15);
    expect(row.minute, 0);
    expect(row.enabled, isTrue);
    expect(row.weekdays, allWeekdays);
    expect(ReminderSettings.standard.message, defaultReminderMessage);
    expect(reminderMessage('  '), defaultReminderMessage);
    expect(reminderMessage(' Hello '), 'Hello');

    final fresh = StoreData.fromJson(
      StoreData.empty.toJson()..remove('reminders'),
    );
    expect(fresh.reminders.custom.single.hour, 15);
    expect(fresh.reminders.custom.single.enabled, isTrue);
    expect(fresh.reminders.message, defaultReminderMessage);
    expect(fresh.reminders.custom.single.weekdays, allWeekdays);

    final saved = StoreData.empty.copyWith(
      reminders: const ReminderSettings(
        message: 'Come back',
        fallbackHour: 10,
        custom: [
          DayReminder(
            id: 'nights',
            weekdays: {DateTime.saturday, DateTime.sunday},
            hour: 22,
            minute: 5,
            enabled: false,
          ),
        ],
      ),
      reminderPrompted: true,
    );
    final again = StoreData.fromJson(saved.toJson());
    expect(again.reminderPrompted, isTrue);
    expect(again.reminders.cadence, ReminderCadence.chooseDays);
    expect(again.reminders.message, 'Come back');
    expect(again.reminders.fallbackHour, 10);
    expect(again.reminders.custom.single.enabled, isFalse);
    expect(again.reminders.custom.single.hour, 22);
    expect(again.reminders.custom.single.minute, 5);
    expect(
      reminderMessage(
        StoreData.fromJson(
          StoreData.empty
              .copyWith(reminders: const ReminderSettings(message: '   '))
              .toJson(),
        ).reminders.message,
      ),
      defaultReminderMessage,
    );
    expect(again.reminders.custom.single.weekdays, {
      DateTime.saturday,
      DateTime.sunday,
    });
  });
}
