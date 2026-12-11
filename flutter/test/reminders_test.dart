import 'package:flutter_test/flutter_test.dart';
import 'package:mending/data/store.dart';
import 'package:mending/domain/completion.dart';
import 'package:mending/domain/my_exercise.dart';
import 'package:mending/domain/reminders.dart';

void main() {
  Completion at(DateTime time) {
    return Completion(
      user: currentUser,
      movementId: 'arch-roll',
      completedAt: time,
      sets: 1,
      reps: 1,
    );
  }

  test('a start snaps back to the half hour it sits in', () {
    final day = DateTime(2026, 12, 11);
    expect(
      automaticReminder([at(DateTime(2026, 12, 10, 15, 15))], day),
      DateTime(2026, 12, 11, 15),
    );
    expect(
      automaticReminder([at(DateTime(2026, 12, 10, 15, 59))], day),
      DateTime(2026, 12, 11, 15, 30),
    );
    expect(
      automaticReminder([at(DateTime(2026, 12, 10, 15))], day),
      DateTime(2026, 12, 11, 15),
    );
    expect(
      automaticReminder([at(DateTime(2026, 12, 10, 15, 30))], day),
      DateTime(2026, 12, 11, 15, 30),
    );
    expect(
      automaticReminder([at(DateTime(2026, 12, 10, 9))], day),
      DateTime(2026, 12, 11, 9),
    );
    expect(
      automaticReminder([at(DateTime(2026, 12, 10, 20, 59))], day),
      DateTime(2026, 12, 11, 20, 30),
    );
  });

  test('no daytime exercise the day before is 3:00 PM', () {
    final day = DateTime(2026, 12, 11);
    expect(automaticReminder(const [], day), DateTime(2026, 12, 11, 15));
    expect(
      automaticReminder([at(DateTime(2026, 12, 10, 22))], day),
      DateTime(2026, 12, 11, 15),
    );
    expect(
      automaticReminder([at(DateTime(2026, 12, 10, 7, 30))], day),
      DateTime(2026, 12, 11, 15),
    );
    expect(
      automaticReminder([
        at(DateTime(2026, 12, 10, 7, 30)),
        at(DateTime(2026, 12, 10, 22)),
      ], day),
      DateTime(2026, 12, 11, 15),
    );
  });

  test('an overnight first exercise is skipped for a later daytime one', () {
    expect(
      automaticReminder([
        at(DateTime(2026, 12, 10, 22)),
        at(DateTime(2026, 12, 10, 15, 15)),
      ], DateTime(2026, 12, 11)),
      DateTime(2026, 12, 11, 15),
    );
    expect(
      automaticReminder([
        at(DateTime(2026, 12, 10, 7, 30)),
        at(DateTime(2026, 12, 10, 16, 40)),
      ], DateTime(2026, 12, 11)),
      DateTime(2026, 12, 11, 16, 30),
    );
  });

  test('a time that has already passed today is skipped', () {
    final times = upcomingReminders(
      settings: ReminderSettings.standard,
      completions: [at(DateTime(2026, 12, 10, 15, 15))],
      now: DateTime(2026, 12, 11, 15, 10),
    );
    expect(
      times.map((row) => row.at),
      isNot(contains(DateTime(2026, 12, 11, 15))),
    );
    expect(times.first.at, DateTime(2026, 12, 12, 15));
  });

  test('match yesterday fills the next 14 days', () {
    final times = upcomingReminders(
      settings: ReminderSettings.standard,
      completions: const [],
      now: DateTime(2026, 12, 11, 8),
    );
    expect(times, hasLength(14));
    expect(times.first.at, DateTime(2026, 12, 11, 15));
    expect(times.last.at, DateTime(2026, 12, 24, 15));
  });

  test('a custom reminder keeps 10:00 PM and only the selected days', () {
    final times = upcomingReminders(
      settings: ReminderSettings(
        cadence: ReminderCadence.chooseDays,
        custom: const [
          DayReminder(
            id: 'nights',
            weekdays: {DateTime.monday, DateTime.wednesday},
            hour: 22,
            minute: 0,
          ),
        ],
      ),
      completions: [at(DateTime(2026, 12, 10, 15, 15))],
      now: DateTime(2026, 12, 11, 8),
    );
    expect(times.map((row) => row.at), [
      DateTime(2026, 12, 14, 22),
      DateTime(2026, 12, 16, 22),
      DateTime(2026, 12, 21, 22),
      DateTime(2026, 12, 23, 22),
    ]);
  });

  test('a chosen fallback replaces 3:00 PM', () {
    final times = upcomingReminders(
      settings: const ReminderSettings(fallbackHour: 10),
      completions: const [],
      now: DateTime(2026, 12, 11, 8),
    );
    expect(times.first.at, DateTime(2026, 12, 11, 10));
    expect(
      automaticReminder(
        [at(DateTime(2026, 12, 10, 22))],
        DateTime(2026, 12, 11),
        fallbackHour: 18,
        fallbackMinute: 30,
      ),
      DateTime(2026, 12, 11, 18, 30),
    );
  });

  test('an off custom reminder schedules nothing', () {
    expect(
      upcomingReminders(
        settings: const ReminderSettings(
          cadence: ReminderCadence.chooseDays,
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
        completions: const [],
        now: DateTime(2026, 12, 11, 8),
      ),
      isEmpty,
    );
  });

  test('reminders off, or a reminder with no days, schedules nothing', () {
    final now = DateTime(2026, 12, 11, 8);
    expect(
      upcomingReminders(
        settings: const ReminderSettings(enabled: false),
        completions: const [],
        now: now,
      ),
      isEmpty,
    );
    expect(
      upcomingReminders(
        settings: const ReminderSettings(
          cadence: ReminderCadence.chooseDays,
          custom: [DayReminder(id: 'none', weekdays: {}, hour: 15, minute: 0)],
        ),
        completions: const [],
        now: now,
      ),
      isEmpty,
    );
  });

  test('the stored custom default is every day at 3:00 PM', () {
    final row = ReminderSettings.standard.custom.single;
    expect(ReminderSettings.standard.enabled, isTrue);
    expect(ReminderSettings.standard.cadence, ReminderCadence.matchYesterday);
    expect(row.hour, 15);
    expect(row.minute, 0);
    expect(row.enabled, isTrue);
    expect(row.weekdays, allWeekdays);
    expect(ReminderSettings.standard.message, defaultReminderMessage);
    expect(reminderMessage('  '), defaultReminderMessage);
    expect(reminderMessage(' Hello '), 'Hello');
    expect(reminderDaysLabel(row.weekdays), 'Every day');
    expect(
      reminderDaysLabel({
        DateTime.monday,
        DateTime.tuesday,
        DateTime.wednesday,
        DateTime.thursday,
        DateTime.friday,
      }),
      'Mon, Tue, Wed, Thu, Fri',
    );

    final fresh = StoreData.fromJson(
      StoreData.empty.toJson()..remove('reminders'),
    );
    expect(fresh.reminders.custom.single.hour, 15);
    expect(fresh.reminders.custom.single.enabled, isTrue);
    expect(fresh.reminders.message, defaultReminderMessage);
    expect(fresh.reminders.custom.single.weekdays, allWeekdays);

    final saved = StoreData.empty.copyWith(
      reminders: const ReminderSettings(
        cadence: ReminderCadence.chooseDays,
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
