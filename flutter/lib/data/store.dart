import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/alert_mode.dart';
import '../domain/tab_icon_size.dart';
import '../domain/text_size.dart';
import '../domain/completion.dart';
import '../domain/hold_look.dart';
import '../domain/home_tab.dart';
import '../domain/my_exercise.dart';
import '../domain/profile.dart';
import '../domain/review_row.dart';
import '../domain/reminders.dart';
import '../domain/routine.dart';
import '../domain/weight_unit.dart';

const _keep = Object();

/// Local snapshot. New sessions are appended. Edits and deletes rewrite the log.
class StoreData {
  const StoreData({
    required this.initialized,
    required this.exercises,
    required this.completions,
    this.deleted = const [],
    required this.reviews,
    required this.skippedReviewSession,
    this.routines = const [],
    this.use24Hour = true,
    this.darkMode = false,
    this.weightUnit = WeightUnit.lb,
    this.idleTimeout = true,
    this.textSize = defaultTextSize,
    this.tabIconSize = defaultTabIconSize,
    this.alert = AlertMode.vibrate,
    this.alertSound = '',
    this.alertSoundTitle = 'Default',
    this.exerciseTimer = true,
    this.timerLockScreen = true,
    this.timerStatusBar = true,
    this.signedIn = true,
    this.liabilityAgreed = false,
    this.hold = const HoldSettings(),
    this.reminders = ReminderSettings.standard,
    this.reminderPrompted = false,
    this.profiles = const [melissaProfile],
    this.activeProfileId = melissaProfileId,
    this.homeTabs = const {},
  });

  static const empty = StoreData(
    initialized: false,
    exercises: [],
    completions: [],
    reviews: [],
    skippedReviewSession: null,
  );

  final bool initialized;
  final List<MyExercise> exercises;
  final List<Completion> completions;
  final List<DeletedCompletion> deleted;
  final List<ReviewRow> reviews;
  final String? skippedReviewSession;
  final List<Routine> routines;
  final bool use24Hour;
  final bool darkMode;

  /// Pounds or kilograms for typed and shown weights.
  final WeightUnit weightUnit;

  /// Ask if a session step runs too long. Default is on.
  final bool idleTimeout;

  /// Index into [textSizeScales].
  final int textSize;

  /// Index into [tabIconScales].
  final int tabIconSize;

  /// Buzz, chime, or stay quiet when a hold finishes.
  final AlertMode alert;

  /// Notification sound already on the phone. Empty uses the default.
  final String alertSound;

  final String alertSoundTitle;

  /// Count outside the app while an exercise is running.
  final bool exerciseTimer;

  /// Show that timer on the Lock Screen.
  final bool timerLockScreen;

  /// Show that timer in the status bar, on phones that can.
  final bool timerStatusBar;
  final bool signedIn;

  /// Saved when the first-open waiver is accepted. Nothing clears it.
  final bool liabilityAgreed;

  /// Blink speeds and any chosen colors for a finished hold.
  final HoldSettings hold;

  /// When to ask the person to come back and train.
  final ReminderSettings reminders;

  /// The notification prompt has already been shown for reminders.
  final bool reminderPrompted;

  /// People saved on this phone, and which one is open.
  final List<Profile> profiles;
  final String activeProfileId;

  /// Home tabs for each profile. A missing profile uses Main, Warmup, Cooldown.
  final Map<String, List<HomeTab>> homeTabs;

  StoreData copyWith({
    bool? initialized,
    List<MyExercise>? exercises,
    List<Completion>? completions,
    List<DeletedCompletion>? deleted,
    List<ReviewRow>? reviews,
    List<Routine>? routines,
    Object? skippedReviewSession = _keep,
    bool? use24Hour,
    bool? darkMode,
    WeightUnit? weightUnit,
    bool? idleTimeout,
    int? textSize,
    int? tabIconSize,
    AlertMode? alert,
    String? alertSound,
    String? alertSoundTitle,
    bool? exerciseTimer,
    bool? timerLockScreen,
    bool? timerStatusBar,
    bool? signedIn,
    bool? liabilityAgreed,
    HoldSettings? hold,
    ReminderSettings? reminders,
    bool? reminderPrompted,
    List<Profile>? profiles,
    String? activeProfileId,
    Map<String, List<HomeTab>>? homeTabs,
  }) {
    return StoreData(
      initialized: initialized ?? this.initialized,
      exercises: exercises ?? this.exercises,
      completions: completions ?? this.completions,
      deleted: deleted ?? this.deleted,
      reviews: reviews ?? this.reviews,
      routines: routines ?? this.routines,
      skippedReviewSession: identical(skippedReviewSession, _keep)
          ? this.skippedReviewSession
          : skippedReviewSession as String?,
      use24Hour: use24Hour ?? this.use24Hour,
      darkMode: darkMode ?? this.darkMode,
      weightUnit: weightUnit ?? this.weightUnit,
      idleTimeout: idleTimeout ?? this.idleTimeout,
      textSize: textSize ?? this.textSize,
      tabIconSize: tabIconSize ?? this.tabIconSize,
      alert: alert ?? this.alert,
      alertSound: alertSound ?? this.alertSound,
      alertSoundTitle: alertSoundTitle ?? this.alertSoundTitle,
      exerciseTimer: exerciseTimer ?? this.exerciseTimer,
      timerLockScreen: timerLockScreen ?? this.timerLockScreen,
      timerStatusBar: timerStatusBar ?? this.timerStatusBar,
      signedIn: signedIn ?? this.signedIn,
      liabilityAgreed: liabilityAgreed ?? this.liabilityAgreed,
      hold: hold ?? this.hold,
      reminders: reminders ?? this.reminders,
      reminderPrompted: reminderPrompted ?? this.reminderPrompted,
      profiles: profiles ?? this.profiles,
      activeProfileId: activeProfileId ?? this.activeProfileId,
      homeTabs: homeTabs ?? this.homeTabs,
    );
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': storeSchemaVersion,
    'initialized': initialized,
    'exercises': [for (final row in exercises) row.toJson()],
    'completions': [for (final row in completions) row.toJson()],
    'deleted': [for (final row in deleted) row.toJson()],
    'reviews': [for (final row in reviews) row.toJson()],
    'routines': [for (final row in routines) row.toJson()],
    'skippedReviewSession': skippedReviewSession,
    'use24Hour': use24Hour,
    'darkMode': darkMode,
    'weightUnit': weightUnit.name,
    'idleTimeout': idleTimeout,
    'textSize': textSize,
    'tabIconSize': tabIconSize,
    'vibrate': alert.buzzes,
    'alert': alert.name,
    'alertSound': alertSound,
    'alertSoundTitle': alertSoundTitle,
    'exerciseTimer': exerciseTimer,
    'timerLockScreen': timerLockScreen,
    'timerStatusBar': timerStatusBar,
    'signedIn': signedIn,
    'liabilityAgreed': liabilityAgreed,
    'hold': hold.toJson(),
    'reminders': reminders.toJson(),
    'reminderPrompted': reminderPrompted,
    'profiles': [for (final profile in profiles) profile.toJson()],
    'activeProfileId': activeProfileId,
    'homeTabs': homeTabsToJson(homeTabs),
  };

  factory StoreData.fromJson(Map<String, dynamic> raw) {
    final json = _migrate(raw);
    final profiles = _profiles(json['profiles']);
    return StoreData(
      initialized: json['initialized'] as bool? ?? false,
      exercises: _rows(json['exercises'], MyExercise.fromJson),
      completions: _rows(json['completions'], Completion.fromJson),
      deleted: _rows(json['deleted'], DeletedCompletion.fromJson),
      reviews: _rows(json['reviews'], ReviewRow.fromJson),
      routines: _rows(json['routines'], Routine.fromJson),
      skippedReviewSession: json['skippedReviewSession'] as String?,
      use24Hour: json['use24Hour'] as bool? ?? true,
      darkMode: json['darkMode'] as bool? ?? false,
      weightUnit: WeightUnit.parse(json['weightUnit']),
      idleTimeout: json['idleTimeout'] as bool? ?? true,
      textSize: textSizeFromJson(json['textSize']),
      tabIconSize: tabIconSizeFromJson(json['tabIconSize']),
      alert: AlertMode.parse(
        json['alert'] as String?,
        vibrate: json['vibrate'] as bool? ?? true,
      ),
      alertSound: json['alertSound'] as String? ?? '',
      alertSoundTitle: json['alertSoundTitle'] as String? ?? 'Default',
      exerciseTimer: json['exerciseTimer'] as bool? ?? true,
      timerLockScreen: json['timerLockScreen'] as bool? ?? true,
      timerStatusBar: json['timerStatusBar'] as bool? ?? true,
      signedIn: json['signedIn'] as bool? ?? true,
      liabilityAgreed: json['liabilityAgreed'] as bool? ?? false,
      hold: HoldSettings.fromJson(json['hold']),
      reminders: ReminderSettings.fromJson(json['reminders']),
      reminderPrompted: json['reminderPrompted'] as bool? ?? false,
      profiles: profiles,
      activeProfileId: _activeProfile(json['activeProfileId'], profiles),
      homeTabs: homeTabsFromJson(json['homeTabs']),
    );
  }
}

/// A missing or empty list is the one profile that already existed.
List<Profile> _profiles(Object? raw) {
  final rows = <Profile>[];
  for (final row in raw is List ? raw : const []) {
    if (row is! Map) continue;
    final id = row['id'];
    final name = row['name'];
    if (id is! String || id.isEmpty) continue;
    if (name is! String || name.trim().isEmpty) continue;
    if (rows.any((profile) => profile.id == id)) continue;
    rows.add(Profile(id: id, name: name.trim()));
  }
  if (rows.isEmpty) return const [melissaProfile];
  return rows;
}

String _activeProfile(Object? raw, List<Profile> profiles) {
  if (raw is String && profiles.any((profile) => profile.id == raw)) return raw;
  return profiles.first.id;
}

/// Layout written by this build. Bump it and add a step to [_migrate] when a
/// saved field is renamed or changes meaning. Added fields only need a default
/// in their `fromJson`.
const storeSchemaVersion = 4;

Map<String, dynamic> _migrate(Map<String, dynamic> json) {
  var data = json;
  if ((data['schemaVersion'] as int? ?? 1) < 2) data = _namesToIds(data);
  if ((data['schemaVersion'] as int? ?? 1) < 3) data = _addHipCircuit(data);
  if ((data['schemaVersion'] as int? ?? 1) < 4) data = _dropOldBoth(data);
  return data;
}

/// Version 3 used "both" for left, then right, and that was the default.
/// Drop it once. A both saved after this means both sides at the same time.
Map<String, dynamic> _dropOldBoth(Map<String, dynamic> json) {
  final raw = json['routines'];
  if (raw is! List) return {...json, 'schemaVersion': 4};
  final routines = <Object?>[];
  for (final row in raw) {
    if (row is! Map) {
      routines.add(row);
      continue;
    }
    final routine = Map<String, dynamic>.from(row);
    final slots = routine['slots'];
    if (slots is List) {
      routine['slots'] = [
        for (final slot in slots)
          if (slot is Map && slot['side'] == 'both')
            (Map<String, dynamic>.from(slot)..remove('side'))
          else
            slot,
      ];
    }
    routines.add(routine);
  }
  return {...json, 'schemaVersion': 4, 'routines': routines};
}

/// Version 2 stored the hip moves as one movement. A slot on that id becomes
/// the eight-move walk. A save with no such slot gains the Hip circuit routine.
Map<String, dynamic> _addHipCircuit(Map<String, dynamic> json) {
  final raw = json['routines'];
  final routines = <Map<String, dynamic>>[];
  var replaced = false;
  if (raw is List) {
    for (final row in raw) {
      if (row is! Map) continue;
      final routine = Map<String, dynamic>.from(row);
      final slots = routine['slots'];
      if (slots is List) {
        final next = <Object?>[];
        for (final slot in slots) {
          final movementId = slot is Map ? slot['movementId'] : null;
          if (movementId == 'hip-circuit') {
            replaced = true;
            next.addAll([
              for (final piece in hipCircuitSlots(freshIds: true))
                piece.toJson(),
            ]);
          } else {
            next.add(slot);
          }
        }
        routine['slots'] = next;
      }
      routines.add(routine);
    }
  }
  final present = routines.any((row) => row['id'] == hipCircuitRoutineId);
  if (!replaced && !present) routines.add(hipCircuitRoutine().toJson());
  return {...json, 'schemaVersion': 3, 'routines': routines};
}

/// Version 1 joined rows on the display name. Only these five existed then.
const _v1Ids = {
  'Arch roll': 'arch-roll',
  'Toe flex': 'toe-flex',
  'Small shoulder circles': 'small-shoulder-circles',
  'Large arm circles': 'large-arm-circles',
  'Ankle stretch': 'ankle-stretch',
};

Map<String, dynamic> _namesToIds(Map<String, dynamic> json) {
  List<Map<String, dynamic>> rename(String table, String oldField) {
    return [
      for (final row in json[table] as List? ?? const [])
        if (row case final Map<String, dynamic> row)
          {
            for (final entry in row.entries)
              if (entry.key != oldField) entry.key: entry.value,
            'movementId': _v1Ids[row[oldField]] ?? row[oldField],
          },
    ];
  }

  return {
    ...json,
    'schemaVersion': 2,
    'exercises': rename('exercises', 'movementName'),
    'completions': rename('completions', 'exerciseName'),
    'reviews': rename('reviews', 'exerciseName'),
  };
}

/// A row this build cannot read is skipped so the rest still loads. It is
/// dropped from storage on the next write.
List<T> _rows<T>(Object? raw, T Function(Map<String, dynamic>) parse) {
  final rows = <T>[];
  for (final row in raw is List ? raw : const []) {
    try {
      rows.add(parse(row as Map<String, dynamic>));
    } on Object {
      continue;
    }
  }
  return rows;
}

abstract class MendingStore {
  Future<StoreData> load();
  Future<void> saveExercises(List<MyExercise> exercises);
  Future<void> saveRoutines(List<Routine> routines);
  Future<void> appendCompletion(Completion row);
  Future<void> appendReviews(List<ReviewRow> rows);
  Future<void> setSkippedReviewSession(String sessionKey);

  /// Replaces the log in one write. Exercises and the skip flag stay as they are.
  Future<void> saveLog({
    required List<Completion> completions,
    required List<DeletedCompletion> deleted,
    required List<ReviewRow> reviews,
  });

  Future<void> saveSettings({
    required bool use24Hour,
    required bool darkMode,
    required WeightUnit weightUnit,
    required bool idleTimeout,
    required int textSize,
    required int tabIconSize,
    required AlertMode alert,
    required String alertSound,
    required String alertSoundTitle,
    required bool exerciseTimer,
    required bool timerLockScreen,
    required bool timerStatusBar,
    required bool signedIn,
    required bool liabilityAgreed,
    required HoldSettings hold,
    required ReminderSettings reminders,
    required bool reminderPrompted,
  });

  Future<void> saveProfiles({
    required List<Profile> profiles,
    required String activeProfileId,
  });

  Future<void> saveHomeTabs(Map<String, List<HomeTab>> homeTabs);
}

/// In-memory store for tests and the first frame before prefs load.
class MemoryMendingStore implements MendingStore {
  MemoryMendingStore([StoreData? initial])
    : _cache = initial ?? StoreData.empty;

  StoreData _cache;
  var _loaded = false;

  @override
  Future<StoreData> load() async {
    _loaded = true;
    return _copy(_cache);
  }

  @override
  Future<void> saveExercises(List<MyExercise> exercises) async {
    _guard();
    _cache = _cache.copyWith(initialized: true, exercises: List.of(exercises));
  }

  @override
  Future<void> saveRoutines(List<Routine> routines) async {
    _guard();
    _cache = _cache.copyWith(routines: List.of(routines));
  }

  @override
  Future<void> appendCompletion(Completion row) async {
    _guard();
    _cache = _cache.copyWith(completions: [..._cache.completions, row]);
  }

  @override
  Future<void> appendReviews(List<ReviewRow> rows) async {
    _guard();
    if (rows.isEmpty) return;
    _cache = _cache.copyWith(reviews: [..._cache.reviews, ...rows]);
  }

  @override
  Future<void> setSkippedReviewSession(String sessionKey) async {
    _guard();
    _cache = _cache.copyWith(skippedReviewSession: sessionKey);
  }

  @override
  Future<void> saveLog({
    required List<Completion> completions,
    required List<DeletedCompletion> deleted,
    required List<ReviewRow> reviews,
  }) async {
    _guard();
    _cache = _cache.copyWith(
      completions: List.of(completions),
      deleted: List.of(deleted),
      reviews: List.of(reviews),
    );
  }

  @override
  Future<void> saveSettings({
    required bool use24Hour,
    required bool darkMode,
    required WeightUnit weightUnit,
    required bool idleTimeout,
    required int textSize,
    required int tabIconSize,
    required AlertMode alert,
    required String alertSound,
    required String alertSoundTitle,
    required bool exerciseTimer,
    required bool timerLockScreen,
    required bool timerStatusBar,
    required bool signedIn,
    required bool liabilityAgreed,
    required HoldSettings hold,
    required ReminderSettings reminders,
    required bool reminderPrompted,
  }) async {
    _guard();
    _cache = _cache.copyWith(
      use24Hour: use24Hour,
      darkMode: darkMode,
      weightUnit: weightUnit,
      idleTimeout: idleTimeout,
      textSize: textSize,
      tabIconSize: tabIconSize,
      alert: alert,
      alertSound: alertSound,
      alertSoundTitle: alertSoundTitle,
      exerciseTimer: exerciseTimer,
      timerLockScreen: timerLockScreen,
      timerStatusBar: timerStatusBar,
      signedIn: signedIn,
      liabilityAgreed: liabilityAgreed,
      hold: hold,
      reminders: reminders,
      reminderPrompted: reminderPrompted,
    );
  }

  @override
  Future<void> saveProfiles({
    required List<Profile> profiles,
    required String activeProfileId,
  }) async {
    _guard();
    _cache = _cache.copyWith(
      profiles: List.of(profiles),
      activeProfileId: activeProfileId,
    );
  }

  @override
  Future<void> saveHomeTabs(Map<String, List<HomeTab>> homeTabs) async {
    _guard();
    _cache = _cache.copyWith(homeTabs: _copyHomeTabs(homeTabs));
  }

  void _guard() {
    if (!_loaded) {
      throw StateError('Call load before writing the store');
    }
  }
}

Map<String, List<HomeTab>> _copyHomeTabs(Map<String, List<HomeTab>> homeTabs) {
  return {
    for (final entry in homeTabs.entries) entry.key: List.of(entry.value),
  };
}

StoreData _copy(StoreData data) {
  return StoreData(
    initialized: data.initialized,
    exercises: List.of(data.exercises),
    completions: List.of(data.completions),
    deleted: List.of(data.deleted),
    reviews: List.of(data.reviews),
    routines: List.of(data.routines),
    skippedReviewSession: data.skippedReviewSession,
    use24Hour: data.use24Hour,
    darkMode: data.darkMode,
    weightUnit: data.weightUnit,
    idleTimeout: data.idleTimeout,
    textSize: data.textSize,
    tabIconSize: data.tabIconSize,
    alert: data.alert,
    alertSound: data.alertSound,
    alertSoundTitle: data.alertSoundTitle,
    exerciseTimer: data.exerciseTimer,
    timerLockScreen: data.timerLockScreen,
    timerStatusBar: data.timerStatusBar,
    signedIn: data.signedIn,
    liabilityAgreed: data.liabilityAgreed,
    hold: data.hold,
    reminders: data.reminders,
    reminderPrompted: data.reminderPrompted,
    profiles: List.of(data.profiles),
    activeProfileId: data.activeProfileId,
    homeTabs: _copyHomeTabs(data.homeTabs),
  );
}

/// Rewrites one document. New sessions are appended. Edits replace the log.
class PrefsMendingStore implements MendingStore {
  PrefsMendingStore({this._preferences});

  static const _key = 'mending.v1';

  SharedPreferences? _preferences;
  StoreData _cache = StoreData.empty;
  var _loaded = false;

  Future<SharedPreferences> _prefs() async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  @override
  Future<StoreData> load() async {
    final prefs = await _prefs();
    final raw = prefs.getString(_key);
    _cache = raw == null
        ? StoreData.empty
        : StoreData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    _loaded = true;
    return _copy(_cache);
  }

  @override
  Future<void> saveExercises(List<MyExercise> exercises) async {
    _guard();
    _cache = _cache.copyWith(initialized: true, exercises: List.of(exercises));
    await _write();
  }

  @override
  Future<void> saveRoutines(List<Routine> routines) async {
    _guard();
    _cache = _cache.copyWith(routines: List.of(routines));
    await _write();
  }

  @override
  Future<void> appendCompletion(Completion row) async {
    _guard();
    _cache = _cache.copyWith(completions: [..._cache.completions, row]);
    await _write();
  }

  @override
  Future<void> appendReviews(List<ReviewRow> rows) async {
    _guard();
    if (rows.isEmpty) return;
    _cache = _cache.copyWith(reviews: [..._cache.reviews, ...rows]);
    await _write();
  }

  @override
  Future<void> setSkippedReviewSession(String sessionKey) async {
    _guard();
    _cache = _cache.copyWith(skippedReviewSession: sessionKey);
    await _write();
  }

  @override
  Future<void> saveLog({
    required List<Completion> completions,
    required List<DeletedCompletion> deleted,
    required List<ReviewRow> reviews,
  }) async {
    _guard();
    _cache = _cache.copyWith(
      completions: List.of(completions),
      deleted: List.of(deleted),
      reviews: List.of(reviews),
    );
    await _write();
  }

  @override
  Future<void> saveSettings({
    required bool use24Hour,
    required bool darkMode,
    required WeightUnit weightUnit,
    required bool idleTimeout,
    required int textSize,
    required int tabIconSize,
    required AlertMode alert,
    required String alertSound,
    required String alertSoundTitle,
    required bool exerciseTimer,
    required bool timerLockScreen,
    required bool timerStatusBar,
    required bool signedIn,
    required bool liabilityAgreed,
    required HoldSettings hold,
    required ReminderSettings reminders,
    required bool reminderPrompted,
  }) async {
    _guard();
    _cache = _cache.copyWith(
      use24Hour: use24Hour,
      darkMode: darkMode,
      weightUnit: weightUnit,
      idleTimeout: idleTimeout,
      textSize: textSize,
      tabIconSize: tabIconSize,
      alert: alert,
      alertSound: alertSound,
      alertSoundTitle: alertSoundTitle,
      exerciseTimer: exerciseTimer,
      timerLockScreen: timerLockScreen,
      timerStatusBar: timerStatusBar,
      signedIn: signedIn,
      liabilityAgreed: liabilityAgreed,
      hold: hold,
      reminders: reminders,
      reminderPrompted: reminderPrompted,
    );
    await _write();
  }

  @override
  Future<void> saveProfiles({
    required List<Profile> profiles,
    required String activeProfileId,
  }) async {
    _guard();
    _cache = _cache.copyWith(
      profiles: List.of(profiles),
      activeProfileId: activeProfileId,
    );
    await _write();
  }

  @override
  Future<void> saveHomeTabs(Map<String, List<HomeTab>> homeTabs) async {
    _guard();
    _cache = _cache.copyWith(homeTabs: _copyHomeTabs(homeTabs));
    await _write();
  }

  Future<void> _write() async {
    final prefs = await _prefs();
    await prefs.setString(_key, jsonEncode(_cache.toJson()));
  }

  void _guard() {
    if (!_loaded) {
      throw StateError('Call load before writing the store');
    }
  }
}
