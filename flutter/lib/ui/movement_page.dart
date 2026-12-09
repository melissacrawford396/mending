import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/body_area.dart';
import '../domain/effective.dart';
import '../domain/movement_type.dart';
import '../domain/my_exercise.dart';
import '../domain/readiness.dart';
import '../state/app_model.dart';
import '../state/mending_scope.dart';
import 'celebration_page.dart';
import 'body_area_icon.dart';
import 'collapsing_title_bar.dart';
import 'count_pips.dart';
import 'movement_visual_view.dart';
import 'note.dart';
import 'session_page.dart';
import 'theme.dart';

Future<void> _confirmDeleteExercise(
  BuildContext context,
  MovementType movement,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Delete this exercise?'),
      content: const Text('You can restore it from Trash for 7 days.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  await MendingScope.of(context).deleteExercise(movement.id);
  if (!context.mounted) return;
  Navigator.of(context).pop();
}

Future<void> _pickBodyPart(
  BuildContext context,
  AppModel model,
  MovementType movement,
  MyExercise exercise,
) async {
  final current = effectiveArea(movement, exercise);
  final picked = await showDialog<BodyArea>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Body part'),
      content: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.sizeOf(dialogContext).height * 0.5,
        child: ListView(
          children: [
            for (final area in BodyArea.values)
              ListTile(
                key: Key('body-area-${area.name}'),
                title: Text(area.label),
                trailing: area == current ? const Icon(Icons.check) : null,
                onTap: () => Navigator.of(dialogContext).pop(area),
              ),
          ],
        ),
      ),
    ),
  );
  if (picked == null) return;
  await model.setArea(movement, picked);
}

const _menuSlot = 40.0;
const _iconSlot = 28.0;
const _trailGap = 4.0;

class MovementPage extends StatelessWidget {
  const MovementPage({super.key, required this.movement});

  final MovementType movement;

  int? _override(int value, int defaultValue) =>
      value == defaultValue ? null : value;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final exercise =
        model.findExercise(movement.id) ?? MyExercise.from(movement);
    final sets = effectiveSets(movement, exercise);
    final reps = effectiveReps(movement, exercise);
    final timed = effectiveTimed(movement, exercise);
    final rest = effectiveRest(movement, exercise);
    final cooldown = effectiveFrequency(movement, exercise);
    final defaults = effectiveFrequency(movement, null);
    final completed = completionTimes(
      model.completions,
      currentUser,
      movement.id,
    );
    final customized =
        exercise.setsOverride != null ||
        exercise.repsOverride != null ||
        exercise.timedOverride != null ||
        exercise.restOverride != null ||
        exercise.frequencyOverride != null ||
        exercise.perDayOverride != null ||
        exercise.gapHoursOverride != null;

    void update(MyExercise Function(MyExercise row) change) =>
        model.updateExercise(movement, change);

    Future<void> revertDefaults() async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: const Text(
            'Are you sure you want to apply defaults for this exercise?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              key: const Key('revert-defaults-confirm'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Revert'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
      update(
        (row) => row.copyWith(
          setsOverride: null,
          repsOverride: null,
          timedOverride: null,
          restOverride: null,
          frequencyOverride: null,
          perDayOverride: null,
          gapHoursOverride: null,
        ),
      );
    }

    void setTimed(bool value) {
      final converted = value
          ? ((reps / holdStepSeconds).round() * holdStepSeconds).clamp(
              minHoldSeconds,
              maxHoldSeconds,
            )
          : reps.clamp(1, maxReps);
      update(
        (row) => row.copyWith(
          timedOverride: value == movement.timed ? null : value,
          repsOverride: _override(converted, movement.defaultReps),
        ),
      );
    }

    void setCooldown(int step) {
      final next = Frequency.atStep(step);
      final isDefault =
          next.perDay == defaults.perDay && next.days == defaults.days;
      update(
        (row) => row.copyWith(
          perDayOverride: isDefault ? null : next.perDay,
          frequencyOverride: isDefault ? null : next.days,
          gapHoursOverride: null,
        ),
      );
    }

    final area = effectiveArea(movement, exercise);
    final width = MediaQuery.sizeOf(context).width;
    final titleStyle = TextStyle(
      color: context.mending.ink,
      fontSize: exerciseTitleSize(width),
      fontWeight: FontWeight.w800,
      height: 1.2,
    );
    final canDelete = model.isAddedExercise(movement.id);
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverPersistentHeader(
            pinned: true,
            delegate: CollapsingTitleDelegate(
              text: movement.name,
              style: titleStyle,
              textScaler: MediaQuery.textScalerOf(context),
              screenWidth: width,
              topInset: MediaQuery.paddingOf(context).top,
              background: context.mending.paper,
              trailingWidth: _iconSlot + _trailGap + _menuSlot,
              title: Text(
                movement.name,
                key: const Key('exercise-title'),
                style: titleStyle,
                strutStyle: exerciseTitleStrut(titleStyle),
              ),
              trailingBuilder: (line) => Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _LiveCooldownIcon(
                    area: area,
                    size: line < _iconSlot ? line : _iconSlot,
                    completedTimes: completed,
                    cooldown: cooldown,
                    now: model.now,
                  ),
                  const SizedBox(width: _trailGap),
                  _ExerciseMenu(
                    line: line,
                    customized: customized,
                    hidden: exercise.hidden,
                    canDelete: canDelete,
                    onSelected: (value) {
                      switch (value) {
                        case 'revert':
                          unawaited(revertDefaults());
                        case 'area':
                          unawaited(
                            _pickBodyPart(context, model, movement, exercise),
                          );
                        case 'hide':
                          unawaited(
                            model.setHidden(movement, !exercise.hidden),
                          );
                        case 'delete':
                          unawaited(_confirmDeleteExercise(context, movement));
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                MovementVisualView(
                  visual: model.catalog.visualFor(movement.id),
                  corner: IconButton(
                    key: const Key('exercise-star'),
                    tooltip: exercise.starred ? 'Unstar' : 'Star',
                    style: IconButton.styleFrom(
                      backgroundColor: context.mending.paper,
                      side: BorderSide(
                        color: context.mending.ink.withValues(alpha: 0.45),
                      ),
                      shape: const CircleBorder(),
                    ),
                    onPressed: () {
                      final next = !exercise.starred;
                      model.setStarred(movement, next);
                      showStarNote(context, next);
                    },
                    icon: Icon(
                      exercise.starred
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: exercise.starred
                          ? context.mending.blue
                          : context.mending.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  key: const Key('start-exercise'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: sessionRouteName),
                      builder: (_) => SessionPage(
                        movement: movement,
                        sets: sets,
                        reps: reps,
                        restSeconds: rest,
                        timed: timed,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Start exercise'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    textStyle: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  area.label,
                  style: TextStyle(
                    color: context.mending.blue,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                _CountRow(
                  label: 'Sets',
                  value: CountPips(
                    count: sets,
                    shape: PipShape.circle,
                    color: context.mending.ink,
                  ),
                  canRemove: sets > 1,
                  canAdd: sets < setCap(movement),
                  addKey: const Key('sets-add'),
                  onChanged: (delta) => update(
                    (row) => row.copyWith(
                      setsOverride: _override(
                        sets + delta,
                        movement.defaultSets,
                      ),
                    ),
                  ),
                ),
                SwitchListTile(
                  key: const Key('exercise-timed'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Time',
                    style: TextStyle(
                      color: context.mending.ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    timed ? 'Hold for a set time' : 'Count each rep',
                    style: TextStyle(
                      color: context.mending.ink.withValues(alpha: 0.72),
                    ),
                  ),
                  value: timed,
                  onChanged: setTimed,
                ),
                _CountRow(
                  label: timed ? 'Hold' : 'Reps',
                  value: timed
                      ? _ValueText(restLabel(reps))
                      : CountPips(
                          count: reps,
                          shape: PipShape.triangle,
                          color: context.mending.ink,
                        ),
                  canRemove: timed ? reps > minHoldSeconds : reps > 1,
                  canAdd: timed ? reps < maxHoldSeconds : reps < maxReps,
                  addKey: const Key('reps-add'),
                  onChanged: (delta) => update(
                    (row) => row.copyWith(
                      repsOverride: _override(
                        timed
                            ? (reps + delta * holdStepSeconds).clamp(
                                minHoldSeconds,
                                maxHoldSeconds,
                              )
                            : reps + delta,
                        movement.defaultReps,
                      ),
                    ),
                  ),
                ),
                _CountRow(
                  label: 'Rest',
                  value: _ValueText(restLabel(rest)),
                  canRemove: rest > 0,
                  canAdd: rest < maxRestSeconds,
                  addKey: const Key('rest-add'),
                  onChanged: (delta) => update(
                    (row) => row.copyWith(
                      restOverride: _override(
                        (rest + delta * 5).clamp(0, maxRestSeconds),
                        movement.defaultRestSeconds,
                      ),
                    ),
                  ),
                ),
                _CountRow(
                  label: 'Frequency',
                  value: _ValueText(cooldown.frequency),
                  canRemove: cooldown.step > 0,
                  canAdd: cooldown.step < Frequency.lastStep,
                  addKey: const Key('cooldown-add'),
                  removeKey: const Key('cooldown-remove'),
                  onChanged: (delta) => setCooldown(cooldown.step + delta),
                ),
                _CountRow(
                  label: 'Gap',
                  value: _ValueText('${cooldown.gapHours} h apart'),
                  canRemove: cooldown.gapHours > 1,
                  canAdd:
                      cooldown.gapHours <
                      maxGapHoursFor(cooldown.days, cooldown.perDay),
                  addKey: const Key('gap-add'),
                  onChanged: (delta) => update(
                    (row) => row.copyWith(
                      gapHoursOverride: _override(
                        cooldown.gapHours + delta,
                        Frequency(
                          days: cooldown.days,
                          perDay: cooldown.perDay,
                        ).gapHours,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Description',
                  style: TextStyle(
                    color: context.mending.ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  movement.description,
                  style: TextStyle(
                    color: context.mending.ink,
                    height: 1.4,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: () => _markDone(
                    context,
                    model,
                    sets: sets,
                    reps: reps,
                    seconds: timed,
                  ),
                  child: const Text('Mark done'),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _markDone(
    BuildContext context,
    AppModel model, {
    required int sets,
    required int reps,
    required bool seconds,
  }) async {
    final result = await showModalBottomSheet<_DoneInput>(
      context: context,
      showDragHandle: true,
      builder: (context) => _MarkDoneSheet(
        movementName: movement.name,
        sets: sets,
        reps: reps,
        seconds: seconds,
        maxSets: setCap(movement),
      ),
    );
    if (result == null || !context.mounted) return;
    await model.complete(
      movementId: movement.id,
      sets: result.sets,
      reps: result.reps,
    );
    if (!context.mounted) return;
    await Navigator.of(context).push(
      celebrationRoute(
        movementId: movement.id,
        movementName: movement.name,
        setReps: List<int>.filled(result.sets, result.reps),
      ),
    );
  }
}

class _ValueText extends StatelessWidget {
  const _ValueText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: context.mending.ink, fontSize: 16),
    );
  }
}

/// Label, a picture of the value, and a compact -/+ pair on the right.
class _CountRow extends StatelessWidget {
  const _CountRow({
    required this.label,
    required this.value,
    required this.canRemove,
    required this.canAdd,
    required this.onChanged,
    required this.addKey,
    this.removeKey,
  });

  final String label;
  final Widget value;
  final bool canRemove;
  final bool canAdd;
  final ValueChanged<int> onChanged;
  final Key addKey;
  final Key? removeKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 108,
            child: Text(
              label,
              style: TextStyle(
                color: context.mending.ink,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Align(alignment: Alignment.centerLeft, child: value),
          ),
          const SizedBox(width: 8),
          IconButton(
            key: removeKey,
            visualDensity: VisualDensity.compact,
            onPressed: canRemove ? () => onChanged(-1) : null,
            icon: const Icon(Icons.remove),
          ),
          IconButton(
            key: addKey,
            visualDensity: VisualDensity.compact,
            onPressed: canAdd ? () => onChanged(1) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}

class _ExerciseMenu extends StatelessWidget {
  const _ExerciseMenu({
    required this.line,
    required this.customized,
    required this.hidden,
    required this.canDelete,
    required this.onSelected,
  });

  final double line;
  final bool customized;
  final bool hidden;
  final bool canDelete;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    return PopupMenuButton<String>(
      key: const Key('exercise-menu'),
      tooltip: 'More',
      icon: Icon(Icons.more_vert, size: line < 24 ? line : 24),
      style: IconButton.styleFrom(
        fixedSize: Size(_menuSlot, line),
        minimumSize: Size(_menuSlot, line),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        side: BorderSide(color: ink.withValues(alpha: 0.45)),
        shape: const CircleBorder(),
      ),
      onSelected: onSelected,
      itemBuilder: (context) => [
        if (customized)
          const PopupMenuItem(
            key: Key('revert-defaults'),
            value: 'revert',
            child: Text('Revert to default settings'),
          ),
        const PopupMenuItem(
          key: Key('change-body-part'),
          value: 'area',
          child: Text('Change body part'),
        ),
        PopupMenuItem(
          key: const Key('hide-exercise'),
          value: 'hide',
          child: Row(
            children: [
              const Expanded(child: Text('Hide exercise')),
              if (hidden) const Icon(Icons.check),
            ],
          ),
        ),
        if (canDelete)
          const PopupMenuItem(
            key: Key('delete-exercise'),
            value: 'delete',
            child: Text('Delete'),
          ),
      ],
    );
  }
}

/// Body icon that advances the cooldown clock while this page is open.
class _LiveCooldownIcon extends StatefulWidget {
  const _LiveCooldownIcon({
    required this.area,
    required this.size,
    required this.completedTimes,
    required this.cooldown,
    required this.now,
  });

  final BodyArea area;
  final double size;
  final List<DateTime> completedTimes;
  final Frequency cooldown;
  final DateTime Function() now;

  @override
  State<_LiveCooldownIcon> createState() => _LiveCooldownIconState();
}

class _LiveCooldownIconState extends State<_LiveCooldownIcon> {
  Timer? _ticker;

  double get _reveal => frequencyProgress(
    now: widget.now(),
    completedTimes: widget.completedTimes,
    cooldown: widget.cooldown,
  );

  @override
  void initState() {
    super.initState();
    _ensureTicker();
  }

  @override
  void didUpdateWidget(_LiveCooldownIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ensureTicker();
  }

  void _ensureTicker() {
    if (_reveal >= 1) {
      _ticker?.cancel();
      _ticker = null;
      return;
    }
    _ticker ??= Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      setState(_ensureTicker);
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BodyAreaIcon(area: widget.area, size: widget.size, reveal: _reveal);
  }
}

class _DoneInput {
  const _DoneInput({required this.sets, required this.reps});

  final int sets;
  final int reps;
}

class _MarkDoneSheet extends StatefulWidget {
  const _MarkDoneSheet({
    required this.movementName,
    required this.sets,
    required this.reps,
    required this.seconds,
    required this.maxSets,
  });

  final String movementName;
  final int sets;
  final int reps;
  final bool seconds;
  final int maxSets;

  @override
  State<_MarkDoneSheet> createState() => _MarkDoneSheetState();
}

class _MarkDoneSheetState extends State<_MarkDoneSheet> {
  late int sets = widget.sets;
  late int reps = widget.reps;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Mark ${widget.movementName} done',
            style: TextStyle(
              color: context.mending.ink,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          _SheetCount(
            label: 'Sets',
            value: sets,
            max: widget.maxSets,
            onChanged: (value) => setState(() => sets = value),
          ),
          _SheetCount(
            label: widget.seconds ? 'Hold' : 'Reps',
            value: reps,
            min: widget.seconds ? minHoldSeconds : 1,
            max: widget.seconds ? maxHoldSeconds : maxReps,
            step: widget.seconds ? holdStepSeconds : 1,
            seconds: widget.seconds,
            onChanged: (value) => setState(() => reps = value),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(_DoneInput(sets: sets, reps: reps)),
              child: const Text('Done'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetCount extends StatelessWidget {
  const _SheetCount({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
    this.min = 1,
    this.step = 1,
    this.seconds = false,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final int step;
  final bool seconds;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: context.mending.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        IconButton(
          onPressed: value > min ? () => onChanged(value - step) : null,
          icon: const Icon(Icons.remove),
        ),
        Text(
          seconds ? restLabel(value) : '$value',
          style: TextStyle(color: context.mending.ink, fontSize: 16),
        ),
        IconButton(
          onPressed: value + step <= max ? () => onChanged(value + step) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}
