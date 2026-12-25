import 'package:flutter/foundation.dart';

import '../data/buzz.dart';
import '../data/catalog.dart';
import '../data/custom_catalog.dart';
import '../data/exercise_timer.dart';
import '../data/reminders.dart';
import '../data/store.dart';
import '../domain/alert_mode.dart';
import '../domain/body_area.dart';
import '../domain/completion.dart';
import '../domain/hold_look.dart';
import '../domain/home_tab.dart';
import '../domain/effective.dart';
import '../domain/exercise_timer.dart';
import '../domain/exercise_bundle.dart';
import '../domain/movement_type.dart';
import '../domain/my_exercise.dart';
import '../domain/profile.dart';
import '../domain/reminders.dart';
import '../domain/review_prompt.dart' as prompt;
import '../domain/review_row.dart';
import '../domain/routine.dart';
import '../domain/tab_icon_size.dart';
import '../domain/text_size.dart';
import '../domain/weight_unit.dart';

class AppModel extends ChangeNotifier {
  AppModel({
    required this.store,
    required MovementCatalog catalog,
    CustomCatalogStore? customCatalog,
    DateTime Function()? now,
  }) : bundled = catalog,
       catalog = catalog,
       customCatalog = customCatalog ?? MemoryCustomCatalogStore(),
       now = now ?? DateTime.now;

  final MendingStore store;

  /// The catalog shipped with the app. Added exercises are merged onto it.
  final MovementCatalog bundled;

  /// Bundled movements plus exercises added on this device.
  MovementCatalog catalog;
  final CustomCatalogStore customCatalog;
  DateTime Function() now;

  List<MyExercise> exercises = [];
  List<Completion> completions = [];
  List<DeletedCompletion> deleted = [];
  List<DeletedCustomExercise> deletedExercises = [];
  List<ReviewRow> reviews = [];
  List<Routine> routines = [];
  List<Profile> profiles = const [melissaProfile];
  String activeProfileId = melissaProfileId;
  Map<String, List<HomeTab>> homeTabs = {};
  String? skippedReviewSession;
  var use24Hour = true;
  var darkMode = false;
  var weightUnit = WeightUnit.lb;
  var idleTimeout = true;
  var textSize = defaultTextSize;
  var tabIconSize = defaultTabIconSize;
  var alert = AlertMode.vibrate;
  var alertSound = '';
  var alertSoundTitle = 'Default';
  var exerciseTimer = true;
  var timerLockScreen = true;
  var timerStatusBar = true;
  var signedIn = true;
  var liabilityAgreed = false;
  HoldSettings hold = const HoldSettings();
  var reminders = ReminderSettings.standard;
  var reminderPrompted = false;

  /// `snooze` or `open` from an expanded MiMi alert. Empty when none is waiting.
  String? reminderLaunch;

  /// Set after a guided session, once its celebration closes, so Home can
  /// show the finished routine. Cleared by [clearJustCompleted].
  String? justCompletedId;

  Future<void> load() async {
    final data = await _loadSaved();
    await _repairLog(data);
    await _mergeCatalog();
    notifyListeners();
    await _armReminders();
  }

  /// Copies the saved phone settings, profiles, and exercises.
  Future<StoreData> _loadSaved() async {
    final data = await store.load();
    if (!data.initialized) {
      exercises = seedExercises(catalog);
      routines = [hipCircuitRoutine()];
      await store.saveRoutines(routines);
      await store.saveExercises(exercises);
    } else {
      exercises = data.exercises;
    }
    skippedReviewSession = data.skippedReviewSession;
    use24Hour = data.use24Hour;
    darkMode = data.darkMode;
    weightUnit = data.weightUnit;
    idleTimeout = data.idleTimeout;
    textSize = data.textSize;
    tabIconSize = data.tabIconSize;
    alert = data.alert;
    alertSound = data.alertSound;
    alertSoundTitle = data.alertSoundTitle;
    exerciseTimer = data.exerciseTimer;
    timerLockScreen = data.timerLockScreen;
    timerStatusBar = data.timerStatusBar;
    profiles = data.profiles;
    activeProfileId = data.activeProfileId;
    homeTabs = {
      for (final entry in data.homeTabs.entries)
        entry.key: List.of(entry.value),
    };
    signedIn = data.signedIn;
    liabilityAgreed = data.liabilityAgreed;
    hold = data.hold;
    reminders = data.reminders;
    reminderPrompted = data.reminderPrompted;
    if (data.initialized) routines = data.routines;
    return data;
  }

  /// Fills missing completion ids and drops trash that is past its week.
  Future<void> _repairLog(StoreData data) async {
    final completions = _withIds(data.completions);
    final deleted = keptDeleted([
      for (final row in data.deleted)
        DeletedCompletion(
          completion: _withId(row.completion),
          deletedAt: row.deletedAt,
        ),
    ], now());
    final reviews = List.of(data.reviews);
    final missingId =
        data.completions.any((row) => row.id.isEmpty) ||
        data.deleted.any((row) => row.completion.id.isEmpty);
    final purged = deleted.length != data.deleted.length;
    this.completions = completions;
    this.deleted = deleted;
    this.reviews = reviews;
    if (missingId || purged) {
      await store.saveLog(
        completions: completions,
        deleted: deleted,
        reviews: reviews,
      );
    }
  }

  /// Drops expired added exercises and merges the rest into the catalog.
  Future<void> _mergeCatalog() async {
    await customCatalog.purgeTrash(now());
    await _reloadCatalog();
  }

  Future<void> _armReminders() async {
    await promptForReminders();
    await refreshReminders();
  }

  Future<void> _reloadCatalog() async {
    final added = await customCatalog.load();
    catalog = bundled.mergeAdded(added.movements, added.visuals);
    deletedExercises = await customCatalog.loadTrash();
  }

  /// Bundled ids plus added exercises, including ones still in Trash.
  Set<String> takenMovementIds() {
    return {
      for (final movement in catalog.movements) movement.id,
      for (final row in deletedExercises) row.movement.id,
    };
  }

  /// True when [id] was added on this device and is not a bundled movement.
  bool isAddedExercise(String id) {
    return bundled.find(id) == null && catalog.find(id) != null;
  }

  /// Saves [movement] on this device and stars it. A thumbnail or video is
  /// copied into app storage.
  Future<void> addExercise(
    MovementType movement, {
    String? thumbnailPath,
    String? videoPath,
  }) async {
    await customCatalog.save(
      movement,
      thumbnailPath: thumbnailPath,
      videoPath: videoPath,
    );
    await _reloadCatalog();
    await setStarred(movement, true);
  }

  /// Moves an added exercise into Trash. A bundled id is left alone.
  Future<void> deleteExercise(String id) async {
    if (bundled.find(id) != null) return;
    final movement = catalog.find(id);
    if (movement == null) return;
    final exercise = findExercise(id) ?? MyExercise.from(movement);
    await customCatalog.moveToTrash(movement, exercise, now());
    exercises = [
      for (final row in exercises)
        if (row.movementId != id) row,
    ];
    await store.saveExercises(exercises);
    await _reloadCatalog();
    notifyListeners();
  }

  /// Puts a trashed exercise back, including its star and overrides.
  Future<void> restoreExercise(String id) async {
    final exercise = await customCatalog.restore(id);
    if (exercise == null) return;
    final next = [...exercises];
    final index = next.indexWhere(
      (row) =>
          row.user == exercise.user && row.movementId == exercise.movementId,
    );
    if (index < 0) {
      next.add(exercise);
    } else {
      next[index] = exercise;
    }
    exercises = next;
    await store.saveExercises(exercises);
    await _reloadCatalog();
    notifyListeners();
  }

  /// Zip of exercises added on this device, for the import script.
  Future<Uint8List> addedExercisesZip() async {
    final added = await customCatalog.load();
    return exerciseBundleZip(
      movements: added.movements,
      media: await customCatalog.exportMedia(),
    );
  }

  /// Different local days that have a completion.
  int daysLogged() {
    final days = <String>{
      for (final row in completions)
        if (row.user == activeProfileId) prompt.sessionKeyFor(row.completedAt),
    };
    return days.length;
  }

  Future<void> setUse24Hour(bool value) => _saveSettings(use24Hour: value);

  Future<void> setDarkMode(bool value) => _saveSettings(darkMode: value);

  Future<void> setWeightUnit(WeightUnit value) =>
      _saveSettings(weightUnit: value);

  Future<void> cycleWeightUnit() => setWeightUnit(weightUnit.next);

  Future<void> setIdleTimeout(bool value) => _saveSettings(idleTimeout: value);

  Future<void> setTextSize(int value) =>
      _saveSettings(textSize: clampTextSize(value));

  Future<void> setTabIconSize(int value) =>
      _saveSettings(tabIconSize: clampTabIconSize(value));

  Future<void> setAlert(AlertMode value) => _saveSettings(alert: value);

  Future<void> cycleAlert() => setAlert(alert.next);

  Future<void> setAlertSound({required String uri, required String title}) =>
      _saveSettings(alertSound: uri, alertSoundTitle: title);

  Future<void> setExerciseTimer(bool value) async {
    if (!value) await stopExerciseTimer();
    await _saveSettings(exerciseTimer: value);
  }

  Future<void> setTimerLockScreen(bool value) async {
    await _saveSettings(timerLockScreen: value);
    await applyExerciseTimerSurfaces(
      lockScreen: timerLockScreen,
      statusBar: timerStatusBar,
    );
  }

  Future<void> setTimerStatusBar(bool value) async {
    await _saveSettings(timerStatusBar: value);
    await applyExerciseTimerSurfaces(
      lockScreen: timerLockScreen,
      statusBar: timerStatusBar,
    );
  }

  /// Colors in use for a finished hold, including theme defaults.
  HoldLook get look => HoldLook.resolve(hold, dark: darkMode);

  Future<void> setHold(HoldSettings value) {
    hold = value;
    return _saveSettings();
  }

  Future<void> signOut() => _saveSettings(signedIn: false);

  /// Opens [id] and signs in. An unknown id keeps the profile that is open.
  Future<void> signInAs(String id) async {
    if (profiles.any((profile) => profile.id == id)) {
      activeProfileId = id;
      await store.saveProfiles(profiles: profiles, activeProfileId: id);
    }
    await _saveSettings(signedIn: true);
    await refreshReminders();
  }

  Profile get activeProfile {
    for (final profile in profiles) {
      if (profile.id == activeProfileId) return profile;
    }
    return profiles.first;
  }

  /// Routines that belong to the open profile.
  List<Routine> get ownRoutines => [
    for (final routine in routines)
      if (routine.profileId == activeProfileId) routine,
  ];

  /// Home tabs for the open profile. A missing save is Main, Warmup, Cooldown.
  List<HomeTab> get ownHomeTabs => tabsForProfile(homeTabs, activeProfileId);

  HomeTab? findHomeTab(String id) {
    for (final tab in ownHomeTabs) {
      if (tab.id == id) return tab;
    }
    return null;
  }

  String homeTabLabel(String kind) => tabForKind(ownHomeTabs, kind).name;

  Future<void> switchProfile(String id) async {
    if (id == activeProfileId) return;
    if (!profiles.any((profile) => profile.id == id)) return;
    activeProfileId = id;
    await store.saveProfiles(profiles: profiles, activeProfileId: id);
    notifyListeners();
    await refreshReminders();
  }

  /// Adds a person, starts them on the chosen routines, and opens that profile.
  /// Their list does not copy anyone else's routines.
  Future<void> addProfile({
    required String name,
    bool hipCircuit = false,
    bool absOfSteel = false,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final profile = Profile(id: newProfileId(), name: trimmed);
    profiles = [...profiles, profile];
    activeProfileId = profile.id;
    final added = <Routine>[
      if (hipCircuit) starterHipCircuit(profile.id),
      if (absOfSteel) starterAbsOfSteel(profile.id),
    ];
    if (added.isNotEmpty) {
      routines = [...routines, ...added];
      await store.saveRoutines(routines);
    }
    await store.saveProfiles(profiles: profiles, activeProfileId: profile.id);
    homeTabs = {...homeTabs, profile.id: defaultHomeTabs()};
    await store.saveHomeTabs(homeTabs);
    notifyListeners();
    await refreshReminders();
  }

  Future<void> agreeToLiability() async {
    await _saveSettings(liabilityAgreed: true);
    await promptForReminders();
    await refreshReminders();
  }

  Future<void> setReminders(ReminderSettings value) async {
    reminders = value;
    await _saveSettings();
    await promptForReminders();
    await refreshReminders();
  }

  /// Asks once, after the waiver, the first time reminders are on.
  Future<void> promptForReminders() async {
    if (!reminders.enabled || !liabilityAgreed || reminderPrompted) return;
    final granted = await requestReminderPermission();
    if (granted == null) return;
    reminderPrompted = true;
    await _saveSettings();
  }

  /// Replaces the phone's upcoming reminder notifications.
  Future<void> refreshReminders() async {
    await _dropStaleSnooze();
    await replaceReminders(
      upcomingReminders(
        settings: reminders,
        completions: completions,
        user: activeProfileId,
        now: now(),
      ),
      reminders.message,
    );
  }

  /// Saves one extra alert later today, then arms it.
  Future<void> setReminderSnooze(DateTime at) async {
    reminders = reminders.copyWith(snoozeAt: at);
    await _saveSettings();
    await refreshReminders();
  }

  /// Reads Snooze or Open from the alert that opened the app.
  Future<void> readReminderLaunch() async {
    final action = await takeReminderAction();
    if (action == reminderLaunchSnooze || action == reminderLaunchOpen) {
      setReminderLaunch(action);
    }
  }

  void setReminderLaunch(String? action) {
    reminderLaunch = action;
    notifyListeners();
  }

  void clearReminderLaunch() {
    if (reminderLaunch == null) return;
    reminderLaunch = null;
    notifyListeners();
  }

  Future<void> _dropStaleSnooze() async {
    final kept = keptSnooze(
      snoozeAt: reminders.snoozeAt,
      completions: completions,
      user: activeProfileId,
      now: now(),
    );
    if (kept == reminders.snoozeAt) return;
    reminders = reminders.copyWith(snoozeAt: kept);
    await _saveSettings();
  }

  Future<bool> remindersAllowed() => reminderNotificationsAllowed();

  Future<void> openReminderSettingsPage() => openReminderSettings();

  Future<bool> showTimer(PhoneTimer? timer) => showExerciseTimer(timer);

  Future<TimerCapabilities> timerCapabilities() => exerciseTimerCapabilities();

  Future<bool> askTimerPermission() => requestExerciseTimerPermission();

  Future<void> openTimerSettings() => openExerciseTimerSettings();

  Future<bool> armHoldAlert({
    required DateTime endsAt,
    required String name,
    required bool vibrate,
    required bool sound,
    required String soundUri,
  }) {
    return scheduleHoldAlert(
      endsAt: endsAt,
      name: name,
      vibrate: vibrate,
      sound: sound,
      soundUri: soundUri,
    );
  }

  Future<void> clearHoldAlert() => cancelHoldAlert();

  Future<List<AlertSound>> alertSounds() => listAlertSounds();

  Future<void> playSound(String uri) => playAlertSound(uri);

  Future<void> stopSound() => stopAlertSound();

  Future<void> buzz() => buzzPhone();

  Future<void> _saveSettings({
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
  }) async {
    this.use24Hour = use24Hour ?? this.use24Hour;
    this.darkMode = darkMode ?? this.darkMode;
    this.weightUnit = weightUnit ?? this.weightUnit;
    this.idleTimeout = idleTimeout ?? this.idleTimeout;
    this.textSize = textSize ?? this.textSize;
    this.tabIconSize = tabIconSize ?? this.tabIconSize;
    this.alert = alert ?? this.alert;
    this.alertSound = alertSound ?? this.alertSound;
    this.alertSoundTitle = alertSoundTitle ?? this.alertSoundTitle;
    this.exerciseTimer = exerciseTimer ?? this.exerciseTimer;
    this.timerLockScreen = timerLockScreen ?? this.timerLockScreen;
    this.timerStatusBar = timerStatusBar ?? this.timerStatusBar;
    this.signedIn = signedIn ?? this.signedIn;
    this.liabilityAgreed = liabilityAgreed ?? this.liabilityAgreed;
    await store.saveSettings(
      use24Hour: this.use24Hour,
      darkMode: this.darkMode,
      weightUnit: this.weightUnit,
      idleTimeout: this.idleTimeout,
      textSize: this.textSize,
      tabIconSize: this.tabIconSize,
      alert: this.alert,
      alertSound: this.alertSound,
      alertSoundTitle: this.alertSoundTitle,
      exerciseTimer: this.exerciseTimer,
      timerLockScreen: this.timerLockScreen,
      timerStatusBar: this.timerStatusBar,
      signedIn: this.signedIn,
      liabilityAgreed: this.liabilityAgreed,
      hold: hold,
      reminders: reminders,
      reminderPrompted: reminderPrompted,
    );
    notifyListeners();
  }

  Completion _withId(Completion row) {
    return row.id.isEmpty ? row.copyWith(id: newCompletionId()) : row;
  }

  List<Completion> _withIds(List<Completion> rows) {
    return [for (final row in rows) _withId(row)];
  }

  MyExercise? findExercise(String movementId) {
    for (final exercise in exercises) {
      if (exercise.user == activeProfileId &&
          exercise.movementId == movementId) {
        return exercise;
      }
    }
    return null;
  }

  prompt.PendingReview? pendingReview() {
    return prompt.pendingReview(
      now: now(),
      user: activeProfileId,
      completions: completions,
      reviews: reviews,
      skippedSessionKey: skippedReviewSession,
      areaOf: (id) {
        final movement = catalog.find(id);
        if (movement == null) return BodyArea.other;
        return effectiveArea(movement, findExercise(id));
      },
    );
  }

  Future<void> setStarred(MovementType movement, bool starred) async {
    await updateExercise(
      movement,
      (row) =>
          row.copyWith(starred: starred, passed: starred ? false : row.passed),
    );
  }

  /// Grey this exercise and keep it at the bottom of the exercise lists.
  Future<void> setHidden(MovementType movement, bool hidden) async {
    await updateExercise(movement, (row) => row.copyWith(hidden: hidden));
  }

  /// Picks the body part this exercise applies to. The catalog part clears it.
  Future<void> setArea(MovementType movement, BodyArea area) async {
    await updateExercise(
      movement,
      (row) => row.copyWith(areaOverride: area == movement.area ? null : area),
    );
  }

  /// Marks that this person does not want [movement]. Passing clears the star.
  Future<void> setPassed(MovementType movement, bool passed) async {
    await updateExercise(
      movement,
      (row) =>
          row.copyWith(passed: passed, starred: passed ? false : row.starred),
    );
  }

  Future<void> updateExercise(
    MovementType movement,
    MyExercise Function(MyExercise current) change,
  ) async {
    final current =
        findExercise(movement.id) ??
        MyExercise.from(movement, user: activeProfileId);
    await _saveExercise(change(current));
  }

  Future<void> complete({
    required String movementId,
    required int sets,
    required int reps,
    List<int>? setReps,
    SlotSide? side,
    double? weight,
  }) async {
    final row = Completion(
      id: newCompletionId(),
      user: activeProfileId,
      movementId: movementId,
      completedAt: now(),
      sets: sets,
      reps: reps,
      setReps: setReps,
      side: side,
      weight: keptWeight(weight),
    );
    await store.appendCompletion(row);
    completions = [...completions, row];
    notifyListeners();
    await _dropStaleSnooze();
    await refreshReminders();
  }

  Future<void> updateCompletion(Completion next) async {
    Completion? previous;
    for (final row in completions) {
      if (row.id == next.id) previous = row;
    }
    final prior = previous;
    if (prior == null) return;
    await _writeLog(
      completions: [
        for (final row in completions)
          if (row.id == next.id)
            next.copyWith(weight: keptWeight(next.weight))
          else
            row,
      ],
      reviews: [
        for (final review in reviews)
          if (review.user == prior.user &&
              review.movementId == prior.movementId &&
              review.exercisedAt.isAtSameMomentAs(prior.completedAt))
            review.copyWith(exercisedAt: next.completedAt)
          else
            review,
      ],
    );
  }

  /// Replaces this person's sessions on [dayKey] with [next]. Removed sessions
  /// go to Trash. Sessions that come back are taken out of Trash.
  Future<void> setDayCompletions(String dayKey, List<Completion> next) async {
    bool onDay(Completion row) {
      return row.user == activeProfileId &&
          prompt.sessionKeyFor(row.completedAt) == dayKey;
    }

    final previous = [
      for (final row in completions)
        if (onDay(row)) row,
    ];
    final previousById = {for (final row in previous) row.id: row};
    final nextIds = {for (final row in next) row.id};
    final removed = [
      for (final row in previous)
        if (!nextIds.contains(row.id)) row,
    ];
    await _writeLog(
      completions: [
        for (final row in completions)
          if (!onDay(row)) row,
        ...next,
      ],
      deleted: [
        for (final item in deleted)
          if (!nextIds.contains(item.completion.id)) item,
        for (final row in removed)
          DeletedCompletion(completion: row, deletedAt: now()),
      ],
      reviews: [
        for (final review in reviews)
          _reviewAfterMove(review, previousById, next),
      ],
    );
  }

  ReviewRow _reviewAfterMove(
    ReviewRow review,
    Map<String, Completion> previousById,
    List<Completion> next,
  ) {
    for (final row in next) {
      final prior = previousById[row.id];
      if (prior == null) continue;
      if (review.user == prior.user &&
          review.movementId == prior.movementId &&
          review.exercisedAt.isAtSameMomentAs(prior.completedAt) &&
          !row.completedAt.isAtSameMomentAs(prior.completedAt)) {
        return review.copyWith(exercisedAt: row.completedAt);
      }
    }
    return review;
  }

  Future<void> deleteCompletion(String id) async {
    Completion? target;
    for (final row in completions) {
      if (row.id == id) target = row;
    }
    final row = target;
    if (row == null) return;
    await _writeLog(
      completions: [
        for (final item in completions)
          if (item.id != id) item,
      ],
      deleted: [
        ...deleted,
        DeletedCompletion(completion: row, deletedAt: now()),
      ],
    );
  }

  Future<void> restoreCompletion(String id) async {
    DeletedCompletion? target;
    for (final row in deleted) {
      if (row.completion.id == id) target = row;
    }
    final row = target;
    if (row == null) return;
    await _writeLog(
      completions: [...completions, row.completion],
      deleted: [
        for (final item in deleted)
          if (item.completion.id != id) item,
      ],
    );
  }

  /// Drops sessions that have been in Trash for more than 7 days.
  Future<void> purgeDeleted() async {
    final kept = keptDeleted(deleted, now());
    if (kept.length == deleted.length) return;
    await _writeLog(deleted: kept);
  }

  Future<void> _writeLog({
    List<Completion>? completions,
    List<DeletedCompletion>? deleted,
    List<ReviewRow>? reviews,
  }) async {
    final nextCompletions = completions ?? this.completions;
    final nextDeleted = deleted ?? this.deleted;
    final nextReviews = reviews ?? this.reviews;
    await store.saveLog(
      completions: nextCompletions,
      deleted: nextDeleted,
      reviews: nextReviews,
    );
    this.completions = nextCompletions;
    this.deleted = nextDeleted;
    this.reviews = nextReviews;
    notifyListeners();
    await _dropStaleSnooze();
    await refreshReminders();
  }

  void showArrival(String movementId) {
    justCompletedId = movementId;
    notifyListeners();
  }

  void clearJustCompleted() {
    if (justCompletedId == null) return;
    justCompletedId = null;
    notifyListeners();
  }

  Future<void> addReviews(List<ReviewRow> rows) async {
    if (rows.isEmpty) return;
    await store.appendReviews(rows);
    reviews = [...reviews, ...rows];
    notifyListeners();
  }

  Future<void> skipReview(String sessionKey) async {
    await store.setSkippedReviewSession(sessionKey);
    skippedReviewSession = sessionKey;
    notifyListeners();
  }

  Routine? findRoutine(String id) {
    for (final routine in routines) {
      if (routine.id == id) return routine;
    }
    return null;
  }

  Iterable<String> get _ownNames => [
    for (final routine in ownRoutines) routine.name,
  ];

  Future<Routine> createRoutine({String? kind}) async {
    final tabs = ownHomeTabs;
    final tabId = kind != null && tabs.any((tab) => tab.id == kind)
        ? kind
        : tabs.first.id;
    final routine = Routine(
      id: newRoutineId(),
      name: nextRoutineName(_ownNames),
      profileId: activeProfileId,
      kind: tabId,
    );
    await _saveRoutines([...routines, routine]);
    return routine;
  }

  Future<void> renameRoutine(String id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    await _changeRoutine(id, (routine) => routine.copyWith(name: trimmed));
  }

  Future<void> deleteRoutine(String id) async {
    await _saveRoutines([
      for (final routine in routines)
        if (routine.id != id) routine,
    ]);
  }

  /// A new routine with the same steps and a numbered name. It has not been played.
  Future<Routine?> copyRoutine(String id) async {
    final current = findRoutine(id);
    if (current == null) return null;
    final copy = Routine(
      id: newRoutineId(),
      name: copiedRoutineName(current.name, _ownNames),
      profileId: current.profileId,
      sets: current.sets,
      kind: current.kind,
      frequencyDays: current.frequencyDays,
      frequencyPerDay: current.frequencyPerDay,
      slots: [for (final slot in current.slots) copiedSlot(slot)],
    );
    await _saveRoutines([...routines, copy]);
    return copy;
  }

  Future<void> recordRoutinePlay(String id) async {
    await _changeRoutine(id, (routine) {
      return routine.copyWith(playedAt: [...routine.playedAt, now()]);
    });
  }

  Future<void> setRoutineSets(String id, int sets) async {
    await _changeRoutine(
      id,
      (routine) => routine.copyWith(sets: sets < 1 ? 1 : sets),
    );
  }

  Future<void> setRoutineKind(String id, String kind) async {
    if (!ownHomeTabs.any((tab) => tab.id == kind)) return;
    await _changeRoutine(id, (routine) => routine.copyWith(kind: kind));
  }

  /// Puts [id] at [index] in [kind]'s order and sets that tab. [index] equal
  /// to the tab's length puts it last. Skips the write when nothing changed.
  Future<void> moveRoutine(String id, String kind, int index) async {
    if (!ownHomeTabs.any((tab) => tab.id == kind)) return;
    final mine = ownRoutines;
    final nextMine = placeRoutine(mine, id, kind, index);
    if (nextMine.length == mine.length) {
      var same = true;
      for (var i = 0; i < nextMine.length; i++) {
        if (nextMine[i].id != mine[i].id || nextMine[i].kind != mine[i].kind) {
          same = false;
          break;
        }
      }
      if (same) return;
    }
    final next = <Routine>[];
    var at = 0;
    for (final routine in routines) {
      if (routine.profileId == activeProfileId) {
        next.add(nextMine[at]);
        at++;
      } else {
        next.add(routine);
      }
    }
    await _saveRoutines(next);
  }

  Future<HomeTab?> addHomeTab(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    await _ensureHomeTabs();
    final tab = HomeTab(id: newHomeTabId(), name: trimmed);
    homeTabs = {
      ...homeTabs,
      activeProfileId: [...ownHomeTabs, tab],
    };
    await store.saveHomeTabs(homeTabs);
    notifyListeners();
    return tab;
  }

  Future<void> renameHomeTab(String id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    await _ensureHomeTabs();
    homeTabs = {
      ...homeTabs,
      activeProfileId: [
        for (final tab in ownHomeTabs)
          if (tab.id == id) tab.copyWith(name: trimmed) else tab,
      ],
    };
    await store.saveHomeTabs(homeTabs);
    notifyListeners();
  }

  Future<void> reorderHomeTabs(List<HomeTab> tabs) async {
    if (tabs.isEmpty) return;
    final current = {for (final tab in ownHomeTabs) tab.id};
    if (tabs.length != current.length) return;
    if (tabs.any((tab) => !current.contains(tab.id))) return;
    homeTabs = {...homeTabs, activeProfileId: List.of(tabs)};
    await store.saveHomeTabs(homeTabs);
    notifyListeners();
  }

  /// Removes [id] and moves its routines to [moveTo]. The last tab stays.
  Future<void> deleteHomeTab(String id, {required String moveTo}) async {
    final tabs = ownHomeTabs;
    if (tabs.length < 2) return;
    if (!tabs.any((tab) => tab.id == id)) return;
    if (id == moveTo || !tabs.any((tab) => tab.id == moveTo)) return;
    await _ensureHomeTabs();
    await _saveRoutines([
      for (final routine in routines)
        if (routine.profileId == activeProfileId && routine.kind == id)
          routine.copyWith(kind: moveTo)
        else
          routine,
    ]);
    homeTabs = {
      ...homeTabs,
      activeProfileId: [
        for (final tab in ownHomeTabs)
          if (tab.id != id) tab,
      ],
    };
    await store.saveHomeTabs(homeTabs);
    notifyListeners();
  }

  Future<void> _ensureHomeTabs() async {
    if (homeTabs[activeProfileId]?.isNotEmpty ?? false) return;
    homeTabs = {...homeTabs, activeProfileId: defaultHomeTabs()};
    await store.saveHomeTabs(homeTabs);
  }

  Future<void> setRoutineFrequency(
    String id, {
    required int days,
    required int perDay,
  }) async {
    final safePerDay = perDay.clamp(1, 3);
    await _changeRoutine(
      id,
      (routine) => routine.copyWith(
        frequencyPerDay: safePerDay,
        frequencyDays: safePerDay > 1 ? 1 : days.clamp(1, 7),
      ),
    );
  }

  Future<void> addExerciseSlot(String id, String movementId) async {
    await _changeRoutine(id, (routine) {
      return routine.copyWith(
        slots: [
          ...routine.slots,
          RoutineSlot.exercise(id: newRoutineSlotId(), movementId: movementId),
        ],
      );
    });
  }

  Future<void> addRestSlot(String id) async {
    await _changeRoutine(id, (routine) {
      return routine.copyWith(
        slots: [
          ...routine.slots,
          RoutineSlot.rest(id: newRoutineSlotId()),
        ],
      );
    });
  }

  Future<void> setSlotCount(String id, String slotId, int count) async {
    if (count < 1) return;
    await _changeRoutine(id, (routine) {
      return routine.copyWith(
        slots: [
          for (final slot in routine.slots)
            if (slot.id == slotId && !slot.isRest)
              slot.copyWith(count: count)
            else
              slot,
        ],
      );
    });
  }

  Future<void> setRestSeconds(String id, String slotId, int seconds) async {
    final next = seconds < minRestSeconds ? minRestSeconds : seconds;
    await _changeRoutine(id, (routine) {
      return routine.copyWith(
        slots: [
          for (final slot in routine.slots)
            if (slot.id == slotId && slot.isRest)
              slot.copyWith(seconds: next)
            else
              slot,
        ],
      );
    });
  }

  Future<void> removeSlots(String id, Iterable<String> slotIds) async {
    final drop = slotIds.toSet();
    if (drop.isEmpty) return;
    await _changeRoutine(id, (routine) {
      return routine.copyWith(
        slots: [
          for (final slot in routine.slots)
            if (!drop.contains(slot.id)) slot,
        ],
      );
    });
  }

  Future<void> reorderSlots(String id, List<RoutineSlot> slots) async {
    await _changeRoutine(id, (routine) => routine.copyWith(slots: slots));
  }

  Future<void> _changeRoutine(
    String id,
    Routine Function(Routine) change,
  ) async {
    final current = findRoutine(id);
    if (current == null) return;
    await _saveRoutines([
      for (final routine in routines)
        if (routine.id == id) change(routine) else routine,
    ]);
  }

  Future<void> _saveRoutines(List<Routine> next) async {
    routines = next;
    await store.saveRoutines(routines);
    notifyListeners();
  }

  Future<void> _saveExercise(MyExercise exercise) async {
    final next = [...exercises];
    final index = next.indexWhere(
      (row) =>
          row.user == exercise.user && row.movementId == exercise.movementId,
    );
    if (index < 0) {
      next.add(exercise);
    } else {
      next[index] = exercise;
    }
    exercises = next;
    await store.saveExercises(exercises);
    notifyListeners();
  }
}
