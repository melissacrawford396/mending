import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../domain/effective.dart';
import '../domain/movement_type.dart';
import '../domain/readiness.dart';
import '../domain/routine.dart';
import '../state/mending_scope.dart';
import 'body_area_icon.dart';
import 'celebration_page.dart';
import 'collapsing_title_bar.dart';
import 'movement_page.dart';
import 'note.dart';
import 'pick_exercise_page.dart';
import 'session_page.dart';
import 'slot_length_page.dart';
import 'theme.dart';

/// The time editor route on the Home tab navigator.
const slotMenuRouteName = 'slot-menu';

/// Ring around every row while choosing a subset to play.
const _pickRing = Color(0xFF163A7A);

class RoutineEditPage extends StatefulWidget {
  const RoutineEditPage({super.key, required this.routineId});

  final String routineId;

  @override
  State<RoutineEditPage> createState() => _RoutineEditPageState();
}

class _RoutineEditPageState extends State<RoutineEditPage> {
  final _name = TextEditingController();
  final _undo = <List<RoutineSlot>>[];
  final _redo = <List<RoutineSlot>>[];
  var _named = false;
  var _playing = false;
  var _picking = false;
  var _editing = false;
  final _playPick = <String>{};
  final _selected = <String>{};
  var _dragging = <String>{};
  var _flashed = <String>{};
  Timer? _flashTimer;
  int? _overIndex;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_named) return;
    final routine = MendingScope.of(context).findRoutine(widget.routineId);
    if (routine == null) return;
    _name.text = routine.name;
    _named = true;
  }

  @override
  void initState() {
    super.initState();
    _name.addListener(_onName);
  }

  void _onName() {
    if (!mounted || !_named) return;
    setState(() {});
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _name.removeListener(_onName);
    _name.dispose();
    super.dispose();
  }

  void _flash(Iterable<String> ids) {
    _flashTimer?.cancel();
    setState(() => _flashed = ids.toSet());
    _flashTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() => _flashed = {});
    });
  }

  Future<void> _rename() async {
    if (!mounted) return;
    await MendingScope.of(context).renameRoutine(widget.routineId, _name.text);
  }

  Future<void> _editName() async {
    final next = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final field = TextEditingController(text: _name.text);
        final ink = context.mending.ink;
        return AlertDialog(
          content: TextField(
            key: const Key('routine-name'),
            controller: field,
            autofocus: true,
            maxLines: null,
            textCapitalization: TextCapitalization.words,
            style: TextStyle(
              color: ink,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
            decoration: const InputDecoration(hintText: 'Name'),
          ),
          actions: [
            OutlinedButton(
              key: const Key('routine-name-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: _outlineStyle(ink),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              key: const Key('routine-name-save'),
              onPressed: () => Navigator.of(dialogContext).pop(field.text),
              style: _outlineStyle(ink),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    if (next == null || !mounted) return;
    final trimmed = next.trim();
    if (trimmed.isEmpty) return;
    _name.text = trimmed;
    await _rename();
  }

  Future<void> _deleteRoutine() async {
    if (!await _askDelete(message: 'Delete this routine?')) return;
    if (!mounted) return;
    await MendingScope.of(context).deleteRoutine(widget.routineId);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _copyRoutine() async {
    await _rename();
    if (!mounted) return;
    final copy = await MendingScope.of(context).copyRoutine(widget.routineId);
    if (!mounted || copy == null) return;
    showNote(context, 'Copied as ${copy.name}');
  }

  List<String> _movingIds(List<RoutineSlot> slots, String id) {
    if (_selected.contains(id) && _selected.length > 1) {
      return [
        for (final slot in slots)
          if (_selected.contains(slot.id)) slot.id,
      ];
    }
    return [id];
  }

  bool _sameSlots(List<RoutineSlot> a, List<RoutineSlot> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          a[i].movementId != b[i].movementId ||
          a[i].count != b[i].count ||
          a[i].seconds != b[i].seconds ||
          a[i].side != b[i].side ||
          a[i].timed != b[i].timed) {
        return false;
      }
    }
    return true;
  }

  Future<void> _commit(List<RoutineSlot> next) async {
    if (!mounted) return;
    final model = MendingScope.of(context);
    final routine = model.findRoutine(widget.routineId);
    if (routine == null || _sameSlots(routine.slots, next)) return;
    setState(() {
      _undo.add(List<RoutineSlot>.of(routine.slots));
      _redo.clear();
    });
    await model.reorderSlots(widget.routineId, next);
  }

  Future<void> _restore(List<RoutineSlot> slots) async {
    if (!mounted) return;
    final model = MendingScope.of(context);
    await model.reorderSlots(widget.routineId, slots);
  }

  Future<void> _undoEdit() async {
    if (_undo.isEmpty || !mounted) return;
    final model = MendingScope.of(context);
    final routine = model.findRoutine(widget.routineId);
    if (routine == null) return;
    final previous = _undo.removeLast();
    setState(() => _redo.add(List<RoutineSlot>.of(routine.slots)));
    await _restore(previous);
  }

  Future<void> _redoEdit() async {
    if (_redo.isEmpty || !mounted) return;
    final model = MendingScope.of(context);
    final routine = model.findRoutine(widget.routineId);
    if (routine == null) return;
    final next = _redo.removeLast();
    setState(() => _undo.add(List<RoutineSlot>.of(routine.slots)));
    await _restore(next);
  }

  Future<void> _drop(String id, int overIndex) async {
    final model = MendingScope.of(context);
    final routine = model.findRoutine(widget.routineId);
    if (routine == null) return;
    final next = placeSlots(
      routine.slots,
      _movingIds(routine.slots, id),
      overIndex,
    );
    setState(() {
      _dragging = {};
      _overIndex = null;
    });
    await _commit(next);
  }

  Future<void> _addExercise() async {
    await _rename();
    if (!mounted) return;
    final movementIds = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute<List<String>>(builder: (_) => const PickExercisePage()),
    );
    if (!mounted || movementIds == null || movementIds.isEmpty) return;
    final model = MendingScope.of(context);
    final routine = model.findRoutine(widget.routineId);
    if (routine == null) return;
    await _commit([
      ...routine.slots,
      for (final movementId in movementIds)
        RoutineSlot.exercise(id: newRoutineSlotId(), movementId: movementId),
    ]);
  }

  Future<void> _addRest() async {
    await _rename();
    if (!mounted) return;
    final routine = MendingScope.of(context).findRoutine(widget.routineId);
    if (routine == null) return;
    await _commit([...routine.slots, RoutineSlot.rest(id: newRoutineSlotId())]);
  }

  RoutineSlot _duplicate(RoutineSlot slot) {
    if (slot.isRest) {
      return RoutineSlot.rest(
        id: newRoutineSlotId(),
        seconds: slot.restSeconds,
      );
    }
    return RoutineSlot.exercise(
      id: newRoutineSlotId(),
      movementId: slot.movementId!,
      count: slot.count,
      side: slot.side,
      timed: slot.timed,
    );
  }

  Future<void> _copySelected() async {
    final routine = MendingScope.of(context).findRoutine(widget.routineId);
    if (routine == null || _selected.isEmpty) return;
    final copies = [
      for (final slot in routine.slots)
        if (_selected.contains(slot.id)) _duplicate(slot),
    ];
    await _commit([...routine.slots, ...copies]);
    if (mounted) _flash([for (final copy in copies) copy.id]);
  }

  bool _countsReps(RoutineSlot slot) {
    if (slot.isRest || slot.movementId == null) return false;
    final model = MendingScope.of(context);
    final movement = model.catalog.find(slot.movementId!);
    if (movement == null) return false;
    final timed =
        slot.timed ?? effectiveTimed(movement, model.findExercise(movement.id));
    return !timed;
  }

  Future<void> _editSelected() async {
    final routine = MendingScope.of(context).findRoutine(widget.routineId);
    if (routine == null || _selected.isEmpty) return;
    final times = <int>[];
    final reps = <int>[];
    var sawExercise = false;
    var sidesMatch = true;
    SlotSide? sharedSide;
    var hasRest = false;
    for (final slot in routine.slots) {
      if (!_selected.contains(slot.id)) continue;
      final bounds = _bounds(slot);
      if (bounds == null) continue;
      if (slot.isRest) hasRest = true;
      if (slot.isRest || !_countsReps(slot)) {
        times.add(bounds.value);
      } else {
        reps.add(bounds.value);
      }
      if (slot.isRest) continue;
      if (!sawExercise) {
        sharedSide = slot.side;
        sawExercise = true;
      } else if (sharedSide != slot.side) {
        sidesMatch = false;
      }
    }
    if (times.isEmpty && reps.isEmpty) return;
    final chosen = await showDialog<_GroupEdit>(
      context: context,
      builder: (_) => _SelectionEditDialog(
        timeStart: times.isEmpty ? minHoldSeconds : _lowest(times),
        repStart: reps.isEmpty ? 1 : _lowest(reps),
        timeMax: hasRest ? 60 * 60 : maxHoldSeconds,
        initialTimed: times.isNotEmpty && reps.isNotEmpty ? null : reps.isEmpty,
        initialSide: sidesMatch && sawExercise ? sharedSide : null,
        showSide: sawExercise,
      ),
    );
    if (chosen == null || !mounted) return;
    final current = MendingScope.of(context).findRoutine(widget.routineId);
    if (current == null) return;
    await _commit([
      for (final slot in current.slots)
        if (_selected.contains(slot.id)) _applyGroup(slot, chosen) else slot,
    ]);
  }

  RoutineSlot _applyGroup(RoutineSlot slot, _GroupEdit edit) {
    if (slot.isRest) {
      if (edit.timed != true || edit.length == null) return slot;
      final bounds = _bounds(slot);
      if (bounds == null) return slot;
      return slot.copyWith(seconds: edit.length!.clamp(bounds.min, bounds.max));
    }
    var next = slot;
    if (edit.timed != null && edit.length != null) {
      final timed = edit.timed!;
      final count = edit.length!.clamp(
        timed ? minHoldSeconds : 1,
        timed ? maxHoldSeconds : maxReps,
      );
      next = next.copyWith(count: count, timed: timed);
    }
    if (edit.applySide) next = next.copyWith(side: edit.side);
    return next;
  }

  _SlotBounds? _bounds(RoutineSlot slot) {
    final model = MendingScope.of(context);
    if (slot.isRest) {
      return _SlotBounds(
        value: slot.restSeconds,
        min: minRestSeconds,
        max: 60 * 60,
        step: restStepSeconds,
        label: '${slot.restSeconds}s',
      );
    }
    final movement = slot.movementId == null
        ? null
        : model.catalog.find(slot.movementId!);
    if (movement == null) return null;
    final exercise = model.findExercise(movement.id);
    final timed = slot.timed ?? effectiveTimed(movement, exercise);
    final value = slot.count ?? effectiveReps(movement, exercise);
    return _SlotBounds(
      value: value,
      min: timed ? minHoldSeconds : 1,
      max: timed ? maxHoldSeconds : maxReps,
      step: timed ? holdStepSeconds : 1,
      label: routineSlotLength(slot, movement, exercise),
    );
  }

  Future<void> _writeSlot(String slotId, RoutineSlot next) async {
    final routine = MendingScope.of(context).findRoutine(widget.routineId);
    if (routine == null) return;
    await _commit([
      for (final item in routine.slots)
        if (item.id != slotId) item else next,
    ]);
  }

  Future<void> _openRow(String slotId, Rect anchor) async {
    await showGeneralDialog<void>(
      context: context,
      useRootNavigator: false,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: const Color(0x42000000),
      routeSettings: const RouteSettings(name: slotMenuRouteName),
      pageBuilder: (sheetContext, _, _) {
        return _AnchoredSlotEditor(
          anchorTop: anchor.top,
          child: _SlotSheet(
            routineId: widget.routineId,
            slotId: slotId,
            boundsFor: _bounds,
            onApply: (next) {
              Navigator.of(sheetContext).pop();
              unawaited(_writeSlot(slotId, next));
            },
            onInfo: (movement) {
              Navigator.of(sheetContext).push(
                MaterialPageRoute<void>(
                  builder: (_) => MovementPage(movement: movement),
                ),
              );
            },
            onDelete: () async {
              final model = MendingScope.of(context);
              final routine = model.findRoutine(widget.routineId);
              RoutineSlot? slot;
              if (routine != null) {
                for (final item in routine.slots) {
                  if (item.id == slotId) slot = item;
                }
              }
              if (slot == null) return;
              final message = slot.isRest
                  ? 'Delete this rest?'
                  : 'Delete this exercise?';
              if (!await _askDelete(message: message)) return;
              if (!sheetContext.mounted || !mounted) return;
              Navigator.of(sheetContext).pop();
              setState(() => _selected.remove(slotId));
              final current = MendingScope.of(
                context,
              ).findRoutine(widget.routineId);
              if (current == null) return;
              await _commit([
                for (final item in current.slots)
                  if (item.id != slotId) item,
              ]);
            },
          ),
        );
      },
    );
  }

  Future<bool> _askDelete({
    String message = 'Delete the selected rows?',
  }) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) {
        final ink = context.mending.ink;
        return AlertDialog(
          content: Text(message),
          actions: [
            OutlinedButton(
              key: const Key('delete-cancel'),
              onPressed: () => Navigator.of(context).pop(false),
              style: _outlineStyle(ink),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              key: const Key('delete-confirm'),
              onPressed: () => Navigator.of(context).pop(true),
              style: _outlineStyle(ink),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    return yes == true;
  }

  Future<void> _deleteSelected() async {
    if (_selected.isEmpty) return;
    if (!await _askDelete()) return;
    if (!mounted) return;
    final routine = MendingScope.of(context).findRoutine(widget.routineId);
    if (routine == null) return;
    final drop = Set<String>.of(_selected);
    setState(() => _selected.clear());
    await _commit([
      for (final slot in routine.slots)
        if (!drop.contains(slot.id)) slot,
    ]);
  }

  Future<void> _nudge(int direction) async {
    final routine = MendingScope.of(context).findRoutine(widget.routineId);
    if (routine == null || _selected.isEmpty) return;
    final slots = routine.slots;
    final picked = <int>[];
    for (var i = 0; i < slots.length; i++) {
      if (_selected.contains(slots[i].id)) picked.add(i);
    }
    if (picked.isEmpty) return;
    final first = picked.first;
    final last = picked.last;
    if (direction < 0 && first == 0) return;
    if (direction > 0 && last >= slots.length - 1) return;
    final overIndex = direction < 0 ? first - 1 : last + 2;
    await _commit(
      placeSlots(slots, [
        for (final slot in slots)
          if (_selected.contains(slot.id)) slot.id,
      ], overIndex),
    );
  }

  List<RoutineSlot> _playSlots(Routine routine) {
    if (!_picking) return routine.slots;
    return [
      for (final slot in routine.slots)
        if (_playPick.contains(slot.id)) slot,
    ];
  }

  bool _canPlay(Routine routine) =>
      _playSlots(routine).any((slot) => !slot.isRest);

  void _closeEditing() {
    setState(() {
      _editing = false;
      _selected.clear();
    });
  }

  void _togglePicking() {
    setState(() {
      if (_picking) {
        _picking = false;
        _playPick.clear();
        return;
      }
      _picking = true;
      _playPick
        ..clear()
        ..addAll(_selected);
    });
  }

  void _togglePlayPick(String id) {
    setState(() {
      if (!_playPick.add(id)) _playPick.remove(id);
    });
  }

  Future<void> _play(Routine routine) async {
    final slots = List<RoutineSlot>.of(_playSlots(routine));
    if (_playing || !slots.any((slot) => !slot.isRest)) return;
    final model = MendingScope.of(context);
    setState(() => _playing = true);
    final steps = routinePlaySteps(
      slots: slots,
      rounds: routine.sets,
      movementFor: model.catalog.find,
      exerciseFor: (movement) => model.findExercise(movement.id),
    );
    if (!mounted) return;
    if (steps.isEmpty) {
      setState(() => _playing = false);
      return;
    }
    final result = await Navigator.of(context).push<SessionStepResult>(
      MaterialPageRoute<SessionStepResult>(
        settings: const RouteSettings(name: sessionRouteName),
        builder: (_) => SessionPage.routine(
          steps: steps,
          routineName: routine.name,
          routineId: routine.id,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _playing = false);
    if (result == null) return;
    await MendingScope.of(context).recordRoutinePlay(routine.id);
    if (!mounted) return;
    await Navigator.of(context).push(
      celebrationRoute(
        movementId: result.movementId,
        movementName: routine.name,
        setReps: result.setReps,
        arrivalId: routine.id,
      ),
    );
  }

  void _toggleSelected(String id) {
    setState(() {
      if (!_selected.add(id)) _selected.remove(id);
    });
  }

  void _selectEvery(Routine routine) {
    setState(() {
      _selected
        ..clear()
        ..addAll([for (final slot in routine.slots) slot.id]);
    });
  }

  Widget _selectAllButton(Color ink, Routine routine, {Key? key}) {
    return OutlinedButton(
      key: key,
      onPressed: () => _selectEvery(routine),
      style: _outlineStyle(ink).copyWith(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 12),
        ),
        minimumSize: const WidgetStatePropertyAll(Size(0, 32)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      child: const Text('Select All'),
    );
  }

  Widget _timeLine({
    required Color ink,
    required String total,
    required Routine routine,
  }) {
    final time = Text.rich(
      TextSpan(
        text: 'Time: ',
        style: TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w400),
        children: [
          TextSpan(
            text: total,
            style: TextStyle(color: context.mending.blue),
          ),
        ],
      ),
      key: const Key('routine-total'),
      textAlign: TextAlign.center,
    );
    if (!_editing) {
      return Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: time,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxSide = constraints.maxWidth * 0.4;
          Widget side(Widget button, {required bool clear}) {
            final fitted = FittedBox(fit: BoxFit.scaleDown, child: button);
            return ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxSide),
              child: clear ? _ClearCard(child: fitted) : fitted,
            );
          }

          return Row(
            children: [
              side(
                _selectAllButton(ink, routine, key: const Key('select-all')),
                clear: true,
              ),
              Expanded(
                child: FittedBox(fit: BoxFit.scaleDown, child: time),
              ),
              IgnorePointer(
                child: Opacity(
                  opacity: 0,
                  child: side(_selectAllButton(ink, routine), clear: false),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _cooldownRow(BuildContext context, Routine routine) {
    final ink = context.mending.ink;
    final cooldown = Frequency(
      days: routine.frequencyPerDay > 1 ? 1 : routine.frequencyDays,
      perDay: routine.frequencyPerDay,
    );
    final model = MendingScope.of(context);
    void setStep(int step) {
      final next = Frequency.atStep(step);
      model.setRoutineFrequency(
        widget.routineId,
        days: next.days,
        perDay: next.perDay,
      );
    }

    final label = TextStyle(
      color: ink,
      fontSize: 20,
      fontWeight: FontWeight.w800,
    );
    return Row(
      children: [
        Text(
          'Frequency:',
          style: TextStyle(
            color: ink,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: _ChoiceChip<int>(
            tooltip: 'Frequency',
            value: cooldown.step,
            label: cooldown.frequency,
            labelKey: const Key('routine-cooldown'),
            style: label,
            ink: ink,
            onSelected: setStep,
            items: [
              for (var step = 0; step <= Frequency.lastStep; step++)
                PopupMenuItem(
                  key: Key('routine-cooldown-$step'),
                  value: step,
                  child: Text(Frequency.atStep(step).frequency, style: label),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kindRow(BuildContext context, Routine routine) {
    final ink = context.mending.ink;
    final model = MendingScope.of(context);
    final label = TextStyle(
      color: ink,
      fontSize: 20,
      fontWeight: FontWeight.w800,
    );
    return Row(
      children: [
        Text(
          'Type:',
          style: TextStyle(
            color: ink,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: _ChoiceChip<RoutineKind>(
            buttonKey: const Key('routine-kind'),
            tooltip: 'Type',
            value: routine.kind,
            label: routine.kind.label,
            style: label,
            ink: ink,
            onSelected: (kind) => model.setRoutineKind(widget.routineId, kind),
            items: [
              for (final kind in RoutineKind.values)
                PopupMenuItem(
                  key: Key('routine-kind-${kind.name}'),
                  value: kind,
                  child: Text(kind.label, style: label),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _addRow(Color ink) {
    return Opacity(
      opacity: _picking ? 0.4 : 1,
      child: IgnorePointer(
        ignoring: _picking,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Expanded(
                child: _AddButton(
                  buttonKey: const Key('add-routine-slot'),
                  onPressed: _addExercise,
                  icon: Icons.add,
                  label: 'Add exercise',
                  ink: ink,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _AddButton(
                  buttonKey: const Key('add-routine-rest'),
                  onPressed: _addRest,
                  icon: Icons.bedtime_rounded,
                  label: 'Add rest',
                  ink: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final routine = model.findRoutine(widget.routineId);
    if (routine == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final ink = context.mending.ink;
    final total = _totalClock(
      routineDurationSeconds(
        slots: routine.slots,
        rounds: routine.sets,
        movementFor: model.catalog.find,
        exerciseFor: (movement) => model.findExercise(movement.id),
      ),
    );
    final hasExercise = routine.slots.any((slot) => !slot.isRest);
    final picked = [
      for (var i = 0; i < routine.slots.length; i++)
        if (_selected.contains(routine.slots[i].id)) i,
    ];
    final canUp = picked.isNotEmpty && picked.first > 0;
    final canDown = picked.isNotEmpty && picked.last < routine.slots.length - 1;
    final hasSelection = picked.isNotEmpty;
    final floatingChip = !_editing && !_picking;
    final listBottom = _editing
        ? MediaQuery.paddingOf(context).bottom + 160
        : floatingChip
        ? MediaQuery.paddingOf(context).bottom + 80
        : 24.0;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) unawaited(_rename());
      },
      child: Scaffold(
        extendBody: floatingChip || _editing,
        body: NotificationListener<ScrollNotification>(
          onNotification: (_) {
            _RenderEditBarrier.markDirty();
            return false;
          },
          child: Stack(
            children: [
              CustomScrollView(
                key: const Key('routine-edit-list'),
                slivers: [
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: CollapsingTitleDelegate(
                      text: _name.text,
                      style: _routineTitleStyle(context, ink),
                      textScaler: MediaQuery.textScalerOf(context),
                      screenWidth: MediaQuery.sizeOf(context).width,
                      topInset: MediaQuery.paddingOf(context).top,
                      background: context.mending.paper,
                      trailingWidth: 40,
                      title: GestureDetector(
                        key: const Key('routine-title'),
                        onTap: _editName,
                        behavior: HitTestBehavior.opaque,
                        child: Text(
                          _name.text.isEmpty ? 'Name' : _name.text,
                          style: _routineTitleStyle(context, ink),
                          strutStyle: exerciseTitleStrut(
                            _routineTitleStyle(context, ink),
                          ),
                        ),
                      ),
                      trailingBuilder: (line) => PopupMenuButton<String>(
                        key: const Key('routine-menu'),
                        tooltip: 'More',
                        icon: Icon(
                          Icons.more_vert,
                          size: line < 24 ? line : 24,
                        ),
                        style: IconButton.styleFrom(
                          fixedSize: Size(40, line),
                          minimumSize: Size(40, line),
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          side: BorderSide(color: ink.withValues(alpha: 0.45)),
                          shape: const CircleBorder(),
                        ),
                        onSelected: (value) {
                          if (value == 'subset') _togglePicking();
                          if (value == 'delete') unawaited(_deleteRoutine());
                          if (value == 'copy') unawaited(_copyRoutine());
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            key: const Key('routine-play-subset'),
                            value: 'subset',
                            child: Text(
                              _picking ? 'Stop choosing' : 'Play subset',
                            ),
                          ),
                          const PopupMenuItem(
                            key: Key('routine-delete'),
                            value: 'delete',
                            child: Text('Delete routine'),
                          ),
                          const PopupMenuItem(
                            key: Key('routine-copy'),
                            value: 'copy',
                            child: Text('Copy routine'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!_picking && hasExercise) ...[
                              _playButton(routine),
                              const SizedBox(height: 12),
                            ],
                            if (!_picking)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        'Rounds:',
                                        style: TextStyle(
                                          color: ink,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        '${routine.sets}',
                                        key: const Key('routine-sets'),
                                        style: TextStyle(
                                          color: ink,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      _CircleButton(
                                        buttonKey: const Key(
                                          'routine-sets-remove',
                                        ),
                                        tooltip: 'Fewer rounds',
                                        icon: Icons.remove,
                                        compact: true,
                                        onPressed: routine.sets <= 1
                                            ? null
                                            : () => model.setRoutineSets(
                                                widget.routineId,
                                                routine.sets - 1,
                                              ),
                                      ),
                                      const SizedBox(width: 12),
                                      _CircleButton(
                                        buttonKey: const Key(
                                          'routine-sets-add',
                                        ),
                                        tooltip: 'More rounds',
                                        icon: Icons.add,
                                        compact: true,
                                        onPressed: routine.sets >= 99
                                            ? null
                                            : () => model.setRoutineSets(
                                                widget.routineId,
                                                routine.sets + 1,
                                              ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  _cooldownRow(context, routine),
                                  const SizedBox(height: 8),
                                  _kindRow(context, routine),
                                ],
                              ),
                          ],
                        ),
                      ]),
                    ),
                  ),
                  if (_picking && hasExercise)
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _PinnedAddRow(
                        background: context.mending.paper,
                        height: 72,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                          child: _playButton(routine, caption: 'Play subset'),
                        ),
                      ),
                    ),
                  if (!_picking)
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _PinnedAddRow(
                        height: _addRowHeight(context) + 16,
                        child: _addRow(ink),
                      ),
                    ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, listBottom),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        if (_picking) const Divider(height: 16, thickness: 1),
                        _timeLine(ink: ink, total: total, routine: routine),
                        for (
                          var index = 0;
                          index < routine.slots.length;
                          index++
                        )
                          _dragRow(routine, index),
                        _endTarget(routine),
                      ]),
                    ),
                  ),
                ],
              ),
              if (_editing)
                Positioned.fill(child: _EditBarrier(onTap: _closeEditing)),
            ],
          ),
        ),
        bottomNavigationBar: _editing
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Center(
                      child: _EditChip(
                        buttonKey: const Key('edit-multiple-close'),
                        label: 'Close',
                        ink: ink,
                        onPressed: _closeEditing,
                      ),
                    ),
                  ),
                  Material(
                    color: context.mending.surface,
                    elevation: 0,
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                        child: _selectionTools(
                          hasSelection: hasSelection,
                          canUp: canUp,
                          canDown: canDown,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : Material(
                type: floatingChip
                    ? MaterialType.transparency
                    : MaterialType.canvas,
                elevation: 0,
                color: floatingChip
                    ? Colors.transparent
                    : context.mending.surface,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
                    child: _bottomActions(ink: ink),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _bottomActions({required Color ink}) {
    if (_picking) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          OutlinedButton(
            key: const Key('exit-subset-play'),
            onPressed: _togglePicking,
            style: OutlinedButton.styleFrom(
              foregroundColor: ink,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Exit subset play'),
          ),
        ],
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _EditChip(
          buttonKey: const Key('edit-multiple'),
          label: 'Edit Multiple',
          ink: ink,
          onPressed: () => setState(() => _editing = true),
        ),
      ],
    );
  }

  Widget _selectionTools({
    required bool hasSelection,
    required bool canUp,
    required bool canDown,
  }) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        const gapSum = 6.0 + 16 + 6 + 16 + 20 + 20;
        final fitted = (constraints.maxWidth - gapSum) / 7;
        var edge = 48 * scale;
        if (fitted.isFinite && edge > fitted) edge = fitted;
        if (edge < 24) edge = 24;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _CircleButton(
              buttonKey: const Key('selection-undo'),
              tooltip: 'Undo',
              icon: Icons.undo,
              size: edge,
              onPressed: _undo.isEmpty ? null : _undoEdit,
            ),
            const SizedBox(width: 6),
            _CircleButton(
              buttonKey: const Key('selection-redo'),
              tooltip: 'Redo',
              icon: Icons.redo,
              size: edge,
              onPressed: _redo.isEmpty ? null : _redoEdit,
            ),
            const SizedBox(width: 16),
            _CircleButton(
              buttonKey: const Key('selection-up'),
              tooltip: hasSelection ? 'Move up' : 'Tap the box on a row first.',
              icon: Icons.arrow_upward,
              size: edge,
              tapShowsTooltip: !hasSelection,
              onPressed: !hasSelection
                  ? () {}
                  : canUp
                  ? () => _nudge(-1)
                  : null,
            ),
            const SizedBox(width: 6),
            _CircleButton(
              buttonKey: const Key('selection-down'),
              tooltip: hasSelection
                  ? 'Move down'
                  : 'Tap the box on a row first.',
              icon: Icons.arrow_downward,
              size: edge,
              tapShowsTooltip: !hasSelection,
              onPressed: !hasSelection
                  ? () {}
                  : canDown
                  ? () => _nudge(1)
                  : null,
            ),
            const SizedBox(width: 16),
            _CircleButton(
              buttonKey: const Key('selection-delete'),
              tooltip: hasSelection ? 'Delete' : 'Tap the box on a row first.',
              icon: Icons.delete_outline,
              size: edge,
              tapShowsTooltip: !hasSelection,
              onPressed: !hasSelection ? () {} : _deleteSelected,
            ),
            const SizedBox(width: 20),
            _CircleButton(
              buttonKey: const Key('selection-copy'),
              tooltip: hasSelection ? 'Copy' : 'Tap the box on a row first.',
              icon: Icons.copy_outlined,
              size: edge,
              tapShowsTooltip: !hasSelection,
              onPressed: !hasSelection ? () {} : _copySelected,
            ),
            const SizedBox(width: 20),
            _CircleButton(
              buttonKey: const Key('selection-edit'),
              tooltip: hasSelection ? 'Edit' : 'Tap the box on a row first.',
              icon: Icons.edit_outlined,
              size: edge,
              tapShowsTooltip: !hasSelection,
              onPressed: !hasSelection
                  ? () {}
                  : () => unawaited(_editSelected()),
            ),
          ],
        );
      },
    );
  }

  TextStyle _routineTitleStyle(BuildContext context, Color ink) {
    return TextStyle(
      color: ink,
      fontSize: exerciseTitleSize(MediaQuery.sizeOf(context).width),
      fontWeight: FontWeight.w800,
      height: 1.2,
    );
  }

  Widget _playButton(Routine routine, {String caption = 'Play'}) {
    final label = MediaQuery.textScalerOf(context).scale(17);
    final height = label + 28;
    return SizedBox(
      height: height < 52 ? 52 : height,
      width: double.infinity,
      child: FilledButton(
        key: const Key('routine-play'),
        onPressed: _playing || !_canPlay(routine) ? null : () => _play(routine),
        style: FilledButton.styleFrom(
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        child: Text(caption),
      ),
    );
  }

  Widget _dragRow(Routine routine, int index) {
    final slot = routine.slots[index];
    final moving = _movingIds(routine.slots, slot.id);
    return DragTarget<String>(
      onMove: (_) {
        if (_overIndex != index) setState(() => _overIndex = index);
      },
      onAcceptWithDetails: (details) {
        unawaited(_drop(details.data, index));
      },
      builder: (context, _, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_overIndex == index)
              const SizedBox(height: 8, child: _InsertBar()),
            LongPressDraggable<String>(
              key: ValueKey('drag-${slot.id}'),
              maxSimultaneousDrags: _picking ? 0 : 1,
              delay: const Duration(milliseconds: 150),
              data: slot.id,
              dragAnchorStrategy: pointerDragAnchorStrategy,
              feedback: FractionalTranslation(
                translation: const Offset(-0.5, -0.5),
                child: _DragBadge(count: moving.length),
              ),
              childWhenDragging: Opacity(
                opacity: 0.35,
                child: _slotTile(routine, slot, index),
              ),
              onDragStarted: () {
                setState(() => _dragging = moving.toSet());
              },
              onDragEnd: (_) {
                if (_dragging.isEmpty) return;
                setState(() {
                  _dragging = {};
                  _overIndex = null;
                });
              },
              child: Opacity(
                opacity: _dragging.contains(slot.id) ? 0.35 : 1,
                child: _slotTile(routine, slot, index),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _endTarget(Routine routine) {
    final index = routine.slots.length;
    return DragTarget<String>(
      onMove: (_) {
        if (_overIndex != index) setState(() => _overIndex = index);
      },
      onAcceptWithDetails: (details) {
        unawaited(_drop(details.data, index));
      },
      builder: (context, _, _) {
        return SizedBox(
          height: 28,
          child: _overIndex == index
              ? const _InsertBar()
              : const SizedBox.shrink(),
        );
      },
    );
  }

  Widget _slotTile(Routine routine, RoutineSlot slot, int index) {
    final model = MendingScope.of(context);
    final ink = context.mending.ink;
    final movement = slot.movementId == null
        ? null
        : model.catalog.find(slot.movementId!);
    final title = slot.isRest ? 'Rest' : movement?.name ?? 'Exercise';
    final length = routineSlotLength(
      slot,
      movement,
      movement == null ? null : model.findExercise(movement.id),
    );
    final flashed = _flashed.contains(slot.id);
    final picked = _picking && _playPick.contains(slot.id);
    final showSelect = _editing || _picking;
    final waiting =
        movement != null &&
        !isReady(
          model.now(),
          completionTimes(
            model.completions,
            model.activeProfileId,
            movement.id,
          ),
          Frequency(
            days: routine.frequencyPerDay > 1 ? 1 : routine.frequencyDays,
            perDay: routine.frequencyPerDay,
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _ClearCard(
        child: AnimatedContainer(
          key: Key('routine-slot-$index'),
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: picked
                ? context.mending.blue.withValues(alpha: 0.45)
                : flashed
                ? context.mending.blue.withValues(alpha: 0.35)
                : context.mending.surface,
            borderRadius: BorderRadius.circular(16),
            border: _picking ? Border.all(color: _pickRing, width: 2.5) : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: BorderRadius.circular(16),
            child: Builder(
              builder: (rowContext) {
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    if (_picking) {
                      _togglePlayPick(slot.id);
                      return;
                    }
                    if (_editing) {
                      _toggleSelected(slot.id);
                      return;
                    }
                    final rowBox = rowContext.findRenderObject() as RenderBox;
                    final navBox =
                        Navigator.of(rowContext).context.findRenderObject()
                            as RenderBox;
                    final origin = navBox.globalToLocal(
                      rowBox.localToGlobal(Offset.zero),
                    );
                    _openRow(slot.id, origin & rowBox.size);
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 10, 20, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (waiting)
                          Padding(
                            key: Key('slot-done-$index'),
                            padding: const EdgeInsets.only(left: 2, right: 6),
                            child: const Text(
                              '⏱️',
                              style: TextStyle(fontSize: 20),
                            ),
                          )
                        else if (!showSelect)
                          const _DragGrip(),
                        if (showSelect)
                          IconButton(
                            key: Key('slot-select-$index'),
                            tooltip: 'Select',
                            onPressed: () => _picking
                                ? _togglePlayPick(slot.id)
                                : _toggleSelected(slot.id),
                            style: IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(28, 28),
                              maximumSize: const Size(28, 28),
                              iconSize: 24,
                            ),
                            icon: Icon(
                              (_picking ? _playPick : _selected).contains(
                                    slot.id,
                                  )
                                  ? Icons.check_box
                                  : Icons.check_box_outline_blank,
                              size: 24,
                              color: ink,
                            ),
                          ),
                        const SizedBox(width: 8),
                        if (slot.isRest)
                          Icon(
                            Icons.bedtime_rounded,
                            color: context.mending.blue,
                            size: 32,
                          )
                        else if (movement != null)
                          BodyAreaIcon(
                            area: effectiveArea(
                              movement,
                              model.findExercise(movement.id),
                            ),
                            size: 40,
                          )
                        else
                          Icon(Icons.accessibility_new, color: ink),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ink,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (slot.side == SlotSide.left ||
                            slot.side == SlotSide.right) ...[
                          _SideBadge(_listSide(slot.side!)),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          length,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Height of the add buttons inside the floating pill.
double _addRowHeight(BuildContext context) {
  return heightShare(
    context,
    phoneShare: 0.06,
    wideShare: 0.03,
    min: 44,
    max: 64,
  );
}

class _PinnedAddRow extends SliverPersistentHeaderDelegate {
  _PinnedAddRow({this.background, required this.height, required this.child});

  /// Painted across the row. Null leaves the list visible beside the child.
  final Color? background;
  final double height;
  final Widget child;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final body = SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: child,
      ),
    );
    final color = background;
    if (color == null) return body;
    return ColoredBox(color: color, child: body);
  }

  @override
  bool shouldRebuild(_PinnedAddRow oldDelegate) =>
      background != oldDelegate.background ||
      height != oldDelegate.height ||
      child != oldDelegate.child;
}

class _AddButton extends StatelessWidget {
  const _AddButton({
    required this.buttonKey,
    required this.onPressed,
    required this.icon,
    required this.label,
    required this.ink,
  });

  final Key buttonKey;
  final VoidCallback onPressed;
  final IconData icon;
  final String label;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final height = _addRowHeight(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final font = (height * 0.30 / scale).clamp(13.0, 22.0);
    return OutlinedButton(
      key: buttonKey,
      onPressed: onPressed,
      style: _outlineStyle(ink).copyWith(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 8),
        ),
        backgroundColor: WidgetStatePropertyAll(context.mending.paper),
        minimumSize: WidgetStatePropertyAll(Size(0, height)),
        maximumSize: WidgetStatePropertyAll(Size(double.infinity, height)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        textStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: font, fontWeight: FontWeight.w700),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: (height * 0.36).clamp(16.0, 28.0)),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              style: TextStyle(fontSize: font, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlotBounds {
  const _SlotBounds({
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.label,
  });

  final int value;
  final int min;
  final int max;
  final int step;
  final String label;
}

/// A card as tall as its contents, whose top starts at the tapped row.
class _AnchoredSlotEditor extends StatelessWidget {
  const _AnchoredSlotEditor({required this.anchorTop, required this.child});

  final double anchorTop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final media = MediaQuery.sizeOf(context);
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : media.width;
        final fullHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : media.height;
        const topLimit = 16.0;
        final bottomLimit = fullHeight - 16;
        return SizedBox(
          width: width,
          height: fullHeight,
          child: CustomSingleChildLayout(
            delegate: _SlotAnchorDelegate(
              anchorTop: anchorTop,
              topLimit: topLimit,
              bottomLimit: bottomLimit,
              maxHeight: bottomLimit - topLimit,
            ),
            child: Material(
              color: context.mending.paper,
              elevation: 8,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class _SlotAnchorDelegate extends SingleChildLayoutDelegate {
  const _SlotAnchorDelegate({
    required this.anchorTop,
    required this.topLimit,
    required this.bottomLimit,
    required this.maxHeight,
  });

  final double anchorTop;
  final double topLimit;
  final double bottomLimit;
  final double maxHeight;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final width = constraints.maxWidth - 32;
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: maxHeight,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    var top = anchorTop;
    if (top + childSize.height > bottomLimit) {
      top = bottomLimit - childSize.height;
    }
    if (top < topLimit) top = topLimit;
    return Offset(16, top);
  }

  @override
  bool shouldRelayout(_SlotAnchorDelegate oldDelegate) {
    return anchorTop != oldDelegate.anchorTop ||
        topLimit != oldDelegate.topLimit ||
        bottomLimit != oldDelegate.bottomLimit ||
        maxHeight != oldDelegate.maxHeight;
  }
}

class _SlotSheet extends StatefulWidget {
  const _SlotSheet({
    required this.routineId,
    required this.slotId,
    required this.boundsFor,
    required this.onApply,
    required this.onDelete,
    required this.onInfo,
  });

  final String routineId;
  final String slotId;
  final _SlotBounds? Function(RoutineSlot slot) boundsFor;
  final ValueChanged<RoutineSlot> onApply;
  final VoidCallback onDelete;
  final ValueChanged<MovementType> onInfo;

  @override
  State<_SlotSheet> createState() => _SlotSheetState();
}

class _SlotSheetState extends State<_SlotSheet> {
  RoutineSlot? _draft;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _draft ??= _saved();
  }

  RoutineSlot? _saved() {
    final routine = MendingScope.of(context).findRoutine(widget.routineId);
    if (routine == null) return null;
    for (final item in routine.slots) {
      if (item.id == widget.slotId) return item;
    }
    return null;
  }

  void _step(int direction) {
    final slot = _draft;
    if (slot == null) return;
    final bounds = widget.boundsFor(slot);
    if (bounds == null) return;
    final value = (bounds.value + direction * bounds.step).clamp(
      bounds.min,
      bounds.max,
    );
    if (value == bounds.value) return;
    setState(() {
      _draft = slot.isRest
          ? slot.copyWith(seconds: value)
          : slot.copyWith(count: value);
    });
  }

  void _setTimed(bool timed) {
    final slot = _draft;
    if (slot == null || slot.isRest) return;
    final bounds = widget.boundsFor(slot);
    if (bounds == null) return;
    final model = MendingScope.of(context);
    final movement = model.catalog.find(slot.movementId!);
    if (movement == null) return;
    final current =
        slot.timed ?? effectiveTimed(movement, model.findExercise(movement.id));
    if (current == timed && slot.timed != null) return;
    final converted = timed
        ? ((bounds.value / holdStepSeconds).round() * holdStepSeconds).clamp(
            minHoldSeconds,
            maxHoldSeconds,
          )
        : bounds.value.clamp(1, maxReps);
    setState(() {
      _draft = slot.copyWith(count: converted, timed: timed);
    });
  }

  void _setSide(SlotSide side) {
    final slot = _draft;
    if (slot == null || slot.isRest) return;
    setState(() {
      _draft = slot.copyWith(side: slot.side == side ? null : side);
    });
  }

  Future<void> _typeValue() async {
    final slot = _draft;
    if (slot == null) return;
    final bounds = widget.boundsFor(slot);
    if (bounds == null) return;
    final model = MendingScope.of(context);
    final movement = slot.movementId == null
        ? null
        : model.catalog.find(slot.movementId!);
    final timed =
        slot.isRest ||
        (movement != null &&
            (slot.timed ??
                effectiveTimed(movement, model.findExercise(movement.id))));
    final ink = context.mending.ink;
    final next = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        final field = TextEditingController(text: '${bounds.value}');
        return AlertDialog(
          content: TextField(
            key: const Key('slot-duration-field'),
            controller: field,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              hintText: timed ? '90 or 1:30' : 'Reps',
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: _outlineStyle(ink),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              key: const Key('slot-duration-save'),
              onPressed: () {
                final parsed = parseSlotTime(field.text);
                Navigator.of(dialogContext).pop(parsed);
              },
              style: _outlineStyle(ink),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    if (next == null || !mounted) return;
    final value = next.clamp(bounds.min, bounds.max);
    if (value == bounds.value) return;
    setState(() {
      _draft = slot.isRest
          ? slot.copyWith(seconds: value)
          : slot.copyWith(count: value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final slot = _draft;
    final model = MendingScope.of(context);
    final bounds = slot == null ? null : widget.boundsFor(slot);
    final movement = slot?.movementId == null
        ? null
        : model.catalog.find(slot!.movementId!);
    final exercise = movement == null ? null : model.findExercise(movement.id);
    final timed =
        slot != null &&
        !slot.isRest &&
        movement != null &&
        (slot.timed ?? effectiveTimed(movement, exercise));
    final ink = context.mending.ink;
    final title = slot == null
        ? 'Exercise'
        : slot.isRest
        ? 'Rest'
        : movement?.name ?? 'Exercise';
    final seconds = bounds?.value;
    final counting = movement != null && !timed;
    final lengthLabel = counting ? 'Reps' : 'Duration';
    final lengthValue = seconds == null
        ? ''
        : counting
        ? '$seconds'
        : _minutesAndSeconds(seconds);
    final titleStyle = TextStyle(
      color: ink,
      fontSize: 22,
      fontWeight: FontWeight.w800,
    );
    final lineStyle = TextStyle(
      color: ink,
      fontSize: 22,
      fontWeight: FontWeight.w700,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: titleStyle,
                      ),
                    ),
                    if (movement != null) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        key: const Key('slot-info'),
                        tooltip: 'Exercise info',
                        onPressed: () => widget.onInfo(movement),
                        style: IconButton.styleFrom(
                          foregroundColor: ink,
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.info_outline, size: 28),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                key: const Key('slot-close'),
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                style: IconButton.styleFrom(
                  foregroundColor: ink,
                  side: BorderSide(color: ink.withValues(alpha: 0.45)),
                  shape: const CircleBorder(),
                  fixedSize: const Size.square(36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: EdgeInsets.zero,
                ),
                icon: const Icon(Icons.close, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _DottedRule(color: ink.withValues(alpha: 0.35)),
          if (movement != null) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                Text('Type', style: lineStyle),
                const SizedBox(width: 8),
                Expanded(
                  child: _DurationTypeButton(
                    buttonKey: const Key('slot-type-time'),
                    label: 'Time',
                    selected: timed,
                    ink: ink,
                    onPressed: () => _setTimed(true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DurationTypeButton(
                    buttonKey: const Key('slot-type-reps'),
                    label: 'Reps',
                    selected: !timed,
                    ink: ink,
                    onPressed: () => _setTimed(false),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Text(lengthLabel, style: lineStyle),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final fitted = _stepperSlotWidth(context, lineStyle);
              final maxSlot = constraints.maxWidth - 128;
              final width = maxSlot < fitted ? maxSlot : fitted;
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _HoldStep(
                    buttonKey: const Key('slot-duration-remove'),
                    tooltip: 'Less',
                    icon: Icons.remove,
                    onStep: bounds == null || bounds.value <= bounds.min
                        ? null
                        : () => _step(-1),
                  ),
                  SizedBox(
                    width: width < 0 ? 0 : width,
                    child: Center(
                      child: GestureDetector(
                        key: const Key('slot-duration'),
                        onTap: bounds == null ? null : _typeValue,
                        child: Text(
                          lengthValue,
                          textAlign: TextAlign.center,
                          style: lineStyle,
                        ),
                      ),
                    ),
                  ),
                  _HoldStep(
                    buttonKey: const Key('slot-duration-add'),
                    tooltip: 'More',
                    icon: Icons.add,
                    onStep: bounds == null || bounds.value >= bounds.max
                        ? null
                        : () => _step(1),
                  ),
                ],
              );
            },
          ),
          if (slot != null && !slot.isRest) ...[
            const SizedBox(height: 20),
            Text('Which Side?', style: lineStyle),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final choice in SlotSide.values) ...[
                  if (choice != SlotSide.both) const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      key: Key('slot-side-${choice.name}'),
                      onPressed: () => _setSide(choice),
                      style: _outlineStyle(ink).copyWith(
                        minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
                        padding: const WidgetStatePropertyAll(
                          EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        textStyle: const WidgetStatePropertyAll(
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        side: WidgetStatePropertyAll(
                          BorderSide(
                            color: slot.side == choice
                                ? context.mending.blue
                                : ink.withValues(alpha: 0.45),
                            width: slot.side == choice ? 4 : 1,
                          ),
                        ),
                      ),
                      child: Text(choice.label, maxLines: 1, softWrap: false),
                    ),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 40),
          Row(
            children: [
              IconButton(
                key: const Key('slot-delete'),
                tooltip: 'Delete',
                onPressed: widget.onDelete,
                style: IconButton.styleFrom(
                  foregroundColor: ink,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                ),
                icon: const Icon(Icons.delete_outline, size: 24),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  key: const Key('slot-cancel'),
                  onPressed: () => Navigator.of(context).pop(),
                  style: _outlineStyle(ink).copyWith(
                    minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    textStyle: const WidgetStatePropertyAll(
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  key: const Key('slot-apply'),
                  onPressed: () {
                    final current = _draft;
                    if (current == null) return;
                    widget.onApply(current);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: context.mending.blue,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                    minimumSize: const Size(0, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Apply'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DottedRule extends StatelessWidget {
  const _DottedRule({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      child: CustomPaint(painter: _DottedRulePainter(color)),
    );
  }
}

class _DottedRulePainter extends CustomPainter {
  const _DottedRulePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.butt;
    const dash = 8.0;
    const gap = 6.0;
    final y = size.height / 2;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, y), Offset(x + dash, y), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(_DottedRulePainter oldDelegate) =>
      color != oldDelegate.color;
}

/// "0 m, 35 s" or "1 m, 30 s" on the routine time line.
String _totalClock(int seconds) {
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return '$minutes m, $rest s';
}

/// Light letter on a dark square. Both uses the same fill and grows wider.
class _SideBadge extends StatelessWidget {
  const _SideBadge(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final edge = MediaQuery.textScalerOf(context).scale(22);
    final mark = Text(
      label,
      maxLines: 1,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1,
      ),
    );
    return ColoredBox(
      key: Key('side-badge-$label'),
      color: _pickRing,
      child: label.length == 1
          ? SizedBox.square(
              dimension: edge,
              child: Center(child: mark),
            )
          : SizedBox(
              height: edge,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: edge * 0.25),
                child: Center(child: mark),
              ),
            ),
    );
  }
}

/// Side letter on a routine row. Both keeps the word.
String _listSide(SlotSide side) => switch (side) {
  SlotSide.left => 'L',
  SlotSide.right => 'R',
  SlotSide.both => 'Both',
};

/// Width between the minus and plus buttons. It fits "0 m, 30 s" with 24px
/// of padding on each side, and stays that size for reps.
double _stepperSlotWidth(BuildContext context, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: '0 m, 30 s', style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final width = painter.width + 48;
  painter.dispose();
  return width;
}

int _lowest(List<int> values) {
  var low = values.first;
  for (final value in values) {
    if (value < low) low = value;
  }
  return low;
}

/// A draft for every selected row. Null [timed] leaves each row's length alone.
class _GroupEdit {
  const _GroupEdit({
    this.timed,
    this.length,
    this.side,
    this.applySide = false,
  });

  final bool? timed;
  final int? length;
  final SlotSide? side;
  final bool applySide;
}

/// Type, length, and side for the selected rows. Nothing is written here.
class _SelectionEditDialog extends StatefulWidget {
  const _SelectionEditDialog({
    required this.timeStart,
    required this.repStart,
    required this.timeMax,
    required this.initialTimed,
    required this.initialSide,
    required this.showSide,
  });

  final int timeStart;
  final int repStart;
  final int timeMax;
  final bool? initialTimed;
  final SlotSide? initialSide;
  final bool showSide;

  @override
  State<_SelectionEditDialog> createState() => _SelectionEditDialogState();
}

class _SelectionEditDialogState extends State<_SelectionEditDialog> {
  bool? _timed;
  late int _value;
  SlotSide? _side;
  var _applySide = false;

  @override
  void initState() {
    super.initState();
    _timed = widget.initialTimed;
    _value = _timed == false ? widget.repStart : widget.timeStart;
    if (widget.initialSide != null) {
      _side = widget.initialSide;
      _applySide = true;
    }
  }

  void _chooseType(bool timed) {
    setState(() {
      _timed = timed;
      _value = timed ? widget.timeStart : widget.repStart;
    });
  }

  void _move(int direction) {
    final timed = _timed != false;
    final min = timed ? minHoldSeconds : 1;
    final max = timed ? widget.timeMax : maxReps;
    final step = timed ? holdStepSeconds : 1;
    final next = (_value + direction * step).clamp(min, max);
    if (next == _value) return;
    setState(() => _value = next);
  }

  Future<void> _apply() async {
    if (_timed == null && !_applySide) {
      Navigator.of(context).pop();
      return;
    }
    final ink = context.mending.ink;
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          content: const Text('This changes every selected exercise.'),
          actions: [
            OutlinedButton(
              key: const Key('selection-edit-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              style: _outlineStyle(ink),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              key: const Key('selection-edit-confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: _outlineStyle(ink),
              child: const Text('Change'),
            ),
          ],
        );
      },
    );
    if (yes != true || !mounted) return;
    Navigator.of(context).pop(
      _GroupEdit(
        timed: _timed,
        length: _timed == null ? null : _value,
        side: _side,
        applySide: _applySide,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    final lineStyle = TextStyle(
      color: ink,
      fontSize: 22,
      fontWeight: FontWeight.w700,
    );
    final timed = _timed == true;
    final counting = _timed == false;
    final shown = counting ? '$_value' : _minutesAndSeconds(_value);
    final min = counting ? 1 : minHoldSeconds;
    final max = counting ? maxReps : widget.timeMax;
    return Dialog(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Type', style: lineStyle),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _DurationTypeButton(
                    buttonKey: const Key('selection-type-time'),
                    label: 'Time',
                    selected: timed,
                    ink: ink,
                    onPressed: () => _chooseType(true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DurationTypeButton(
                    buttonKey: const Key('selection-type-reps'),
                    label: 'Reps',
                    selected: counting,
                    ink: ink,
                    onPressed: () => _chooseType(false),
                  ),
                ),
              ],
            ),
            if (_timed != null) ...[
              const SizedBox(height: 20),
              Text(counting ? 'Reps' : 'Duration', style: lineStyle),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final slot = _stepperSlotWidth(context, lineStyle);
                  final maxSlot = constraints.maxWidth - 128;
                  final width = maxSlot < slot ? maxSlot : slot;
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _HoldStep(
                        buttonKey: const Key('selection-duration-remove'),
                        tooltip: 'Less',
                        icon: Icons.remove,
                        onStep: _value <= min ? null : () => _move(-1),
                      ),
                      SizedBox(
                        width: width < 0 ? 0 : width,
                        child: Center(
                          child: Text(
                            shown,
                            key: const Key('selection-duration'),
                            textAlign: TextAlign.center,
                            style: lineStyle,
                          ),
                        ),
                      ),
                      _HoldStep(
                        buttonKey: const Key('selection-duration-add'),
                        tooltip: 'More',
                        icon: Icons.add,
                        onStep: _value >= max ? null : () => _move(1),
                      ),
                    ],
                  );
                },
              ),
            ],
            if (widget.showSide) ...[
              const SizedBox(height: 20),
              Text('Which Side?', style: lineStyle),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final choice in SlotSide.values) ...[
                    if (choice != SlotSide.both) const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        key: Key('selection-side-${choice.name}'),
                        onPressed: () => setState(() {
                          if (_applySide && _side == choice) {
                            _applySide = false;
                            _side = null;
                          } else {
                            _applySide = true;
                            _side = choice;
                          }
                        }),
                        style: _outlineStyle(ink).copyWith(
                          minimumSize: const WidgetStatePropertyAll(
                            Size(0, 40),
                          ),
                          padding: const WidgetStatePropertyAll(
                            EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          textStyle: const WidgetStatePropertyAll(
                            TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          side: WidgetStatePropertyAll(
                            BorderSide(
                              color: _applySide && _side == choice
                                  ? context.mending.blue
                                  : ink.withValues(alpha: 0.45),
                              width: _applySide && _side == choice ? 4 : 1,
                            ),
                          ),
                        ),
                        child: Text(choice.label, maxLines: 1, softWrap: false),
                      ),
                    ),
                  ],
                ],
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('selection-duration-cancel'),
                    onPressed: () => Navigator.of(context).pop(),
                    style: _outlineStyle(ink).copyWith(
                      minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      textStyle: const WidgetStatePropertyAll(
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    key: const Key('selection-duration-apply'),
                    onPressed: _apply,
                    style: FilledButton.styleFrom(
                      backgroundColor: context.mending.blue,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      minimumSize: const Size(0, 40),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      textStyle: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('Apply'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "0 m, 45 s" or "1 m, 30 s".
String _minutesAndSeconds(int seconds) {
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return '$minutes m, $rest s';
}

class _DurationTypeButton extends StatelessWidget {
  const _DurationTypeButton({
    required this.buttonKey,
    required this.label,
    required this.selected,
    required this.ink,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final bool selected;
  final Color ink;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      key: buttonKey,
      onPressed: onPressed,
      style: _outlineStyle(ink).copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        side: WidgetStatePropertyAll(
          BorderSide(
            color: selected
                ? context.mending.blue
                : ink.withValues(alpha: 0.45),
            width: selected ? 4 : 1,
          ),
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Minus and plus that keep stepping while they are held.
class _HoldStep extends StatefulWidget {
  const _HoldStep({
    required this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.onStep,
  });

  final Key buttonKey;
  final String tooltip;
  final IconData icon;
  final VoidCallback? onStep;

  @override
  State<_HoldStep> createState() => _HoldStepState();
}

class _HoldStepState extends State<_HoldStep> {
  Timer? _delay;
  Timer? _repeat;

  void _start() {
    widget.onStep?.call();
    _delay = Timer(const Duration(milliseconds: 400), () {
      _repeat = Timer.periodic(const Duration(milliseconds: 110), (_) {
        if (widget.onStep == null) {
          _stop();
          return;
        }
        widget.onStep!();
      });
    });
  }

  void _stop() {
    _delay?.cancel();
    _repeat?.cancel();
    _delay = null;
    _repeat = null;
  }

  @override
  void didUpdateWidget(_HoldStep oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onStep == null) _stop();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onStep != null;
    final ink = context.mending.ink;
    return Tooltip(
      message: widget.tooltip,
      child: Listener(
        onPointerDown: enabled ? (_) => _start() : null,
        onPointerUp: (_) => _stop(),
        onPointerCancel: (_) => _stop(),
        child: Container(
          key: widget.buttonKey,
          width: 64,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: ink.withValues(alpha: enabled ? 0.45 : 0.2),
            ),
          ),
          child: Icon(
            widget.icon,
            size: 24,
            color: enabled ? ink : ink.withValues(alpha: 0.3),
          ),
        ),
      ),
    );
  }
}

class _ChoiceChip<T> extends StatelessWidget {
  const _ChoiceChip({
    super.key,
    this.buttonKey,
    required this.tooltip,
    required this.value,
    required this.label,
    this.labelKey,
    required this.style,
    required this.ink,
    required this.items,
    required this.onSelected,
  });

  final Key? buttonKey;
  final String tooltip;
  final T value;
  final String label;
  final Key? labelKey;
  final TextStyle style;
  final Color ink;
  final List<PopupMenuEntry<T>> items;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      key: buttonKey,
      tooltip: tooltip,
      initialValue: value,
      color: context.mending.paper,
      padding: EdgeInsets.zero,
      onSelected: onSelected,
      itemBuilder: (context) => items,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: StadiumBorder(
            side: BorderSide(color: ink.withValues(alpha: 0.45)),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  key: labelKey,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style,
                ),
              ),
              Icon(Icons.arrow_drop_down_rounded, color: ink, size: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditChip extends StatelessWidget {
  const _EditChip({
    required this.buttonKey,
    required this.label,
    required this.ink,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final Color ink;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      key: buttonKey,
      onPressed: onPressed,
      style: _outlineStyle(ink).copyWith(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        ),
        minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
        backgroundColor: WidgetStatePropertyAll(context.mending.surface),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
    );
  }
}

ButtonStyle _outlineStyle(Color ink) {
  return OutlinedButton.styleFrom(
    foregroundColor: ink,
    side: BorderSide(color: ink.withValues(alpha: 0.45)),
    shape: const StadiumBorder(),
  );
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.compact = false,
    this.size,
    this.tapShowsTooltip = false,
  });

  final Key buttonKey;
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool compact;
  final double? size;
  final bool tapShowsTooltip;

  @override
  Widget build(BuildContext context) {
    final edge = size ?? (compact ? 32.0 : 40.0);
    final iconSize = size == null ? (compact ? 18.0 : 24.0) : edge * 0.5;
    final button = IconButton(
      key: buttonKey,
      tooltip: tapShowsTooltip ? null : tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        side: BorderSide(color: context.mending.ink.withValues(alpha: 0.45)),
        shape: const CircleBorder(),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: size == null
            ? EdgeInsets.all(compact ? 4 : 8)
            : EdgeInsets.zero,
        fixedSize: size == null ? null : Size.square(edge),
        minimumSize: Size.square(edge),
        maximumSize: size == null ? null : Size.square(edge),
        iconSize: iconSize,
      ),
      icon: Icon(icon, size: iconSize),
    );
    if (!tapShowsTooltip) return button;
    return Tooltip(
      message: tooltip,
      triggerMode: TooltipTriggerMode.tap,
      child: button,
    );
  }
}

class _DragGrip extends StatelessWidget {
  const _DragGrip();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, right: 6),
      child: Icon(
        Icons.drag_indicator,
        size: 22,
        color: context.mending.ink.withValues(alpha: 0.45),
      ),
    );
  }
}

const _cardRadius = Radius.circular(16);

/// A row the edit barrier leaves full color and tappable.
class _ClearCard extends SingleChildRenderObjectWidget {
  const _ClearCard({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderClearCard();
}

class _RenderClearCard extends RenderProxyBox {
  static final Set<_RenderClearCard> active = <_RenderClearCard>{};

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    active.add(this);
    _RenderEditBarrier.markDirty();
  }

  @override
  void detach() {
    active.remove(this);
    _RenderEditBarrier.markDirty();
    super.detach();
  }
}

/// Grey over the page while several rows are edited. Card bounds stay clear.
class _EditBarrier extends StatelessWidget {
  const _EditBarrier({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.deferToChild,
      child: const _BarrierFill(),
    );
  }
}

class _BarrierFill extends LeafRenderObjectWidget {
  const _BarrierFill();

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEditBarrier();
}

class _RenderEditBarrier extends RenderBox {
  static final Set<_RenderEditBarrier> _active = <_RenderEditBarrier>{};

  static void markDirty() {
    for (final barrier in _active) {
      if (barrier.attached) barrier.markNeedsPaint();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _active.add(this);
  }

  @override
  void detach() {
    _active.remove(this);
    super.detach();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
  }

  Rect? _cardRect(_RenderClearCard card) {
    if (!card.attached || !card.hasSize || card.size.isEmpty) return null;
    final rect = card.localToGlobal(Offset.zero) & card.size;
    final hole = globalToLocal(rect.topLeft) & rect.size;
    if (!hole.overlaps(Offset.zero & size)) return null;
    return hole;
  }

  bool _covers(Offset position) {
    for (final card in _RenderClearCard.active) {
      final rect = _cardRect(card);
      if (rect == null) continue;
      final hole = RRect.fromRectAndRadius(rect, _cardRadius);
      if (hole.contains(position)) return false;
    }
    return true;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position) || !_covers(position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final path = Path()..addRect(offset & size);
    for (final card in _RenderClearCard.active) {
      final rect = _cardRect(card);
      if (rect == null) continue;
      path.addRRect(RRect.fromRectAndRadius(rect.shift(offset), _cardRadius));
    }
    path.fillType = PathFillType.evenOdd;
    context.canvas.drawPath(path, Paint()..color = const Color(0x42000000));
  }
}

class _DragBadge extends StatelessWidget {
  const _DragBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.mending.blue,
      shape: const CircleBorder(),
      elevation: 6,
      child: SizedBox(
        width: 56,
        height: 56,
        child: Center(
          child: Text(
            '$count',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _InsertBar extends StatelessWidget {
  const _InsertBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.mending.blue,
          borderRadius: BorderRadius.circular(2),
        ),
        child: const SizedBox(height: 3),
      ),
    );
  }
}
