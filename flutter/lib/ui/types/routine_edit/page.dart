import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../../domain/effective.dart';
import '../../../domain/movement_type.dart';
import '../../../domain/readiness.dart';
import '../../../domain/routine.dart';
import '../../../domain/session_plan.dart';
import '../../../domain/undo_stack.dart';
import '../../../domain/weight_unit.dart';
import '../../../state/mending_scope.dart';
import '../../confirm_delete.dart';
import '../../outline_controls.dart';
import '../../exercise_length_controls.dart';
import '../../body_area_icon.dart';
import '../../collapsing_title_bar.dart';
import '../../movement_page.dart';
import '../../note.dart';
import '../../pick_exercise_page.dart';
import '../../session_host.dart';
import '../../session_page.dart';
import '../../theme.dart';
import 'configs.dart';

part 'routine_slot_sheet.dart';
part 'routine_selection_dialog.dart';
part 'routine_edit_barrier.dart';

/// The time editor route on the Home tab navigator.
const slotMenuRouteName = 'slot-menu';

/// The routine editor. Celebration reopens this if a tab switch popped it.
const routineEditRouteName = 'routine-edit';

/// Ring around every row while choosing a subset to play.
const _pickRing = palettePickRing;

class RoutineEditPage extends StatefulWidget {
  const RoutineEditPage({super.key, required this.routineId});

  final String routineId;

  @override
  State<RoutineEditPage> createState() => _RoutineEditPageState();
}

class _RoutineEditPageState extends State<RoutineEditPage> {
  final _name = TextEditingController();
  final _edits = UndoStack<RoutineSlot>();
  var _named = false;
  var _playing = false;
  var _picking = false;
  var _editing = false;
  List<String>? _pendingAdds;
  int? _insertAt;
  final _playPick = <String>{};
  final _selected = <String>{};
  var _dragging = <String>{};
  var _flashed = <String>{};
  Timer? _flashTimer;
  int? _overIndex;

  bool get _placing => _pendingAdds != null;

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
              style: stadiumOutline(ink),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              key: const Key('routine-name-save'),
              onPressed: () => Navigator.of(dialogContext).pop(field.text),
              style: stadiumOutline(ink),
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
          a[i].timed != b[i].timed ||
          a[i].weight != b[i].weight ||
          a[i].sets != b[i].sets) {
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
    setState(() => _edits.remember(routine.slots));
    await model.reorderSlots(widget.routineId, next);
  }

  Future<void> _restore(List<RoutineSlot> slots) async {
    if (!mounted) return;
    final model = MendingScope.of(context);
    await model.reorderSlots(widget.routineId, slots);
  }

  Future<void> _undoEdit() async {
    if (!_edits.canUndo || !mounted) return;
    final model = MendingScope.of(context);
    final routine = model.findRoutine(widget.routineId);
    if (routine == null) return;
    final previous = _edits.undo(routine.slots);
    if (previous == null) return;
    setState(() {});
    await _restore(previous);
  }

  Future<void> _redoEdit() async {
    if (!_edits.canRedo || !mounted) return;
    final model = MendingScope.of(context);
    final routine = model.findRoutine(widget.routineId);
    if (routine == null) return;
    final next = _edits.redo(routine.slots);
    if (next == null) return;
    setState(() {});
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
      MaterialPageRoute<List<String>>(
        builder: (_) => const PickExercisePage(config: pickExerciseConfig),
      ),
    );
    if (!mounted || movementIds == null || movementIds.isEmpty) return;
    setState(() {
      _pendingAdds = List<String>.of(movementIds);
      _insertAt = null;
    });
  }

  void _cancelPlacement() {
    setState(() {
      _pendingAdds = null;
      _insertAt = null;
    });
  }

  void _highlightGap(int index) {
    setState(() => _insertAt = index);
  }

  Future<void> _placePending(int index) async {
    final ids = _pendingAdds;
    if (ids == null || ids.isEmpty) return;
    final routine = MendingScope.of(context).findRoutine(widget.routineId);
    if (routine == null) return;
    final added = [
      for (final movementId in ids)
        RoutineSlot.exercise(id: newRoutineSlotId(), movementId: movementId),
    ];
    final next = List<RoutineSlot>.of(routine.slots)..insertAll(index, added);
    setState(() {
      _pendingAdds = null;
      _insertAt = null;
    });
    await _commit(next);
    if (mounted) _flash([for (final slot in added) slot.id]);
  }

  Future<void> _applyPlacement() async {
    final index = _insertAt;
    if (index == null) return;
    await _placePending(index);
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
      weight: slot.weight,
      sets: slot.setCount,
      seconds: slot.setCount > 1 ? slot.restSeconds : slot.seconds,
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
        timeMax: _groupTimeMax(times),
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
      final count = timed
          ? keptRoutineSlotSeconds(edit.length!)
          : edit.length!.clamp(1, maxReps);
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
        min: minRoutineSlotSeconds,
        max: routineSlotSecondsMax(slot.restSeconds),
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
      min: timed ? minRoutineSlotSeconds : 1,
      max: timed ? routineSlotSecondsMax(value) : maxReps,
      step: timed ? holdStepSeconds : 1,
      label: routineSlotLength(slot, movement, exercise),
    );
  }

  int _groupTimeMax(List<int> times) {
    var max = maxRoutineSlotSeconds;
    for (final time in times) {
      if (time > max) max = time;
    }
    return max;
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
      barrierColor: paletteBarrier,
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
              if (!await _askDelete(
                message: message,
                centerActions: true,
                highlightConfirm: true,
              )) {
                return;
              }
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
            onCopy: (draft) async {
              if (draft.isRest) return;
              if (!await _askCopy()) return;
              if (!sheetContext.mounted || !mounted) return;
              Navigator.of(sheetContext).pop();
              await _copySlotBelow(slotId, draft);
            },
          ),
        );
      },
    );
  }

  Future<bool> _askDelete({
    String message = 'Delete the selected rows?',
    bool centerActions = false,
    bool highlightConfirm = false,
  }) {
    return confirmDelete(
      context,
      message: message,
      centerActions: centerActions,
      highlightConfirm: highlightConfirm,
      cancelKey: const Key('delete-cancel'),
      confirmKey: const Key('delete-confirm'),
    );
  }

  Future<bool> _askCopy() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final ink = context.mending.ink;
        return AlertDialog(
          content: const Text('Do you want to copy this exercise?'),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            OutlinedButton(
              key: const Key('copy-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              style: stadiumOutline(ink),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('copy-confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: context.mending.blue,
                foregroundColor: paletteWhite,
                shape: const StadiumBorder(),
              ),
              child: const Text('Copy'),
            ),
          ],
        );
      },
    );
    return yes == true;
  }

  Future<void> _copySlotBelow(String slotId, RoutineSlot draft) async {
    final routine = MendingScope.of(context).findRoutine(widget.routineId);
    if (routine == null) return;
    final copy = _duplicate(draft);
    final next = <RoutineSlot>[];
    var inserted = false;
    for (final item in routine.slots) {
      next.add(item);
      if (item.id == slotId) {
        next.add(copy);
        inserted = true;
      }
    }
    if (!inserted) return;
    await _commit(next);
    if (mounted) _flash([copy.id]);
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
    if (_playing ||
        (SessionHost.maybeOf(context)?.active ?? false) ||
        !slots.any((slot) => !slot.isRest)) {
      return;
    }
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
    final host = SessionHost.maybeOf(context);
    if (host != null) {
      await host.playRoutine(
        steps: steps,
        routineName: routine.name,
        routineId: routine.id,
      );
    } else {
      await Navigator.of(context).push<SessionStepResult>(
        MaterialPageRoute<SessionStepResult>(
          settings: const RouteSettings(name: sessionRouteName),
          builder: (_) => SessionPage.routine(
            steps: steps,
            routineName: routine.name,
            routineId: routine.id,
          ),
        ),
      );
    }
    if (!mounted) return;
    setState(() => _playing = false);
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
      style: stadiumOutline(ink).copyWith(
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

  Widget _frequencyRow(BuildContext context, Routine routine) {
    final ink = context.mending.ink;
    final frequency = routine.frequency;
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
            value: frequency.step,
            label: frequency.frequency,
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
          child: _ChoiceChip<String>(
            buttonKey: const Key('routine-kind'),
            tooltip: 'Type',
            value: routine.kind,
            label: model.homeTabLabel(routine.kind),
            style: label,
            ink: ink,
            onSelected: (kind) => model.setRoutineKind(widget.routineId, kind),
            items: [
              for (final tab in model.ownHomeTabs)
                PopupMenuItem(
                  key: Key('routine-kind-${tab.id}'),
                  value: tab.id,
                  child: Text(tab.name, style: label),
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
    final config = _placing ? routinePlaceConfig : routineEditConfig;
    final floatingChip = !_editing && !_picking && !config.placing;
    final listBottom = _editing || config.placing
        ? MediaQuery.paddingOf(context).bottom + 160
        : floatingChip
        ? MediaQuery.paddingOf(context).bottom + 80
        : 24.0;
    return PopScope(
      canPop: !config.placing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && config.placing) {
          _cancelPlacement();
          return;
        }
        if (didPop) unawaited(_rename());
      },
      child: Scaffold(
        extendBody: floatingChip || _editing || config.placing,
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
                      trailingBuilder: (line) {
                        final menu = PopupMenuButton<String>(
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
                            side: BorderSide(
                              color: ink.withValues(alpha: paletteAlpha45),
                            ),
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
                        );
                        if (config.placing) return menu;
                        return _ClearCard(child: menu);
                      },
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
                                      CircleIconButton(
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
                                      CircleIconButton(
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
                                  _frequencyRow(context, routine),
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
                          child: _ClearCard(
                            child: _playButton(routine, caption: 'Play subset'),
                          ),
                        ),
                      ),
                    ),
                  if (config.placing)
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _PinnedAddRow(
                        height: _addRowHeight(context) + 16,
                        child: _placeBottomButton(ink),
                      ),
                    )
                  else if (!_picking)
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
                        if (config.placing) _placeGap(0),
                        for (
                          var index = 0;
                          index < routine.slots.length;
                          index++
                        ) ...[
                          _dragRow(routine, index),
                          if (config.placing) _placeGap(index + 1),
                        ],
                        if (!config.placing) _endTarget(routine),
                      ]),
                    ),
                  ),
                ],
              ),
              if (_editing || config.placing)
                Positioned.fill(
                  child: _EditBarrier(
                    onTap: config.placing ? _cancelPlacement : _closeEditing,
                  ),
                ),
            ],
          ),
        ),
        bottomNavigationBar: config.placing
            ? Material(
                color: context.mending.surface,
                elevation: 0,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                    child: _placeActions(ink),
                  ),
                ),
              )
            : _editing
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
                    ? paletteTransparent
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
            CircleIconButton(
              buttonKey: const Key('selection-undo'),
              tooltip: 'Undo',
              icon: Icons.undo,
              size: edge,
              onPressed: _edits.canUndo ? _undoEdit : null,
            ),
            const SizedBox(width: 6),
            CircleIconButton(
              buttonKey: const Key('selection-redo'),
              tooltip: 'Redo',
              icon: Icons.redo,
              size: edge,
              onPressed: _edits.canRedo ? _redoEdit : null,
            ),
            const SizedBox(width: 16),
            CircleIconButton(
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
            CircleIconButton(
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
            CircleIconButton(
              buttonKey: const Key('selection-delete'),
              tooltip: hasSelection ? 'Delete' : 'Tap the box on a row first.',
              icon: Icons.delete_outline,
              size: edge,
              tapShowsTooltip: !hasSelection,
              onPressed: !hasSelection ? () {} : _deleteSelected,
            ),
            const SizedBox(width: 20),
            CircleIconButton(
              buttonKey: const Key('selection-copy'),
              tooltip: hasSelection ? 'Copy' : 'Tap the box on a row first.',
              icon: Icons.copy_outlined,
              size: edge,
              tapShowsTooltip: !hasSelection,
              onPressed: !hasSelection ? () {} : _copySelected,
            ),
            const SizedBox(width: 20),
            CircleIconButton(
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
    final busy = _playing || (SessionHost.maybeOf(context)?.active ?? false);
    return SizedBox(
      height: height < 52 ? 52 : height,
      width: double.infinity,
      child: FilledButton(
        key: const Key('routine-play'),
        onPressed: busy || !_canPlay(routine) ? null : () => _play(routine),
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
              maxSimultaneousDrags: _picking || _placing ? 0 : 1,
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
          routine.frequency,
        );
    final compact = _placing;
    final iconSize = compact ? 28.0 : 40.0;
    final titleSize = compact ? 14.0 : 16.0;
    final host = SessionHost.maybeOf(context);
    final playing =
        host != null && host.active && host.routineId == widget.routineId;
    final finished = playing && host.finishedSlotIds.contains(slot.id);
    final current = playing && host.currentSlotId == slot.id;
    final card = AnimatedContainer(
      key: Key('routine-slot-$index'),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: picked
            ? context.mending.blue.withValues(alpha: paletteAlpha45)
            : flashed
            ? context.mending.blue.withValues(alpha: paletteFaintLine)
            : finished
            ? (context.mending.isDark
                  ? palettePassedRowDark
                  : palettePassedRow)
            : context.mending.surface,
        borderRadius: BorderRadius.circular(compact ? 12 : 16),
        border: _picking
            ? Border.all(color: _pickRing, width: 2.5)
            : current
            ? Border.all(color: context.mending.blue, width: 2.5)
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(compact ? 12 : 16),
        child: Builder(
          builder: (rowContext) {
            return InkWell(
              borderRadius: BorderRadius.circular(compact ? 12 : 16),
              onTap: compact
                  ? null
                  : () {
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
                padding: compact
                    ? const EdgeInsets.fromLTRB(8, 4, 12, 4)
                    : const EdgeInsets.fromLTRB(8, 10, 20, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (waiting)
                      Padding(
                        key: Key('slot-done-$index'),
                        padding: const EdgeInsets.only(left: 2),
                        child: Text(
                          '⏱️',
                          style: TextStyle(fontSize: compact ? 16 : 20),
                        ),
                      )
                    else if (!showSelect && !compact)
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
                          (_picking ? _playPick : _selected).contains(slot.id)
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                          size: 24,
                          color: ink,
                        ),
                      ),
                    SizedBox(width: compact ? 4 : 11),
                    if (slot.isRest)
                      Icon(
                        Icons.bedtime_rounded,
                        color: context.mending.blue,
                        size: compact ? 22 : 32,
                      )
                    else if (movement != null)
                      _SlotThumb(
                        index: index,
                        sets: slot.setCount,
                        size: iconSize,
                        child: BodyAreaIcon(
                          area: effectiveArea(
                            movement,
                            model.findExercise(movement.id),
                          ),
                          size: iconSize,
                        ),
                      )
                    else
                      Icon(Icons.accessibility_new, color: ink),
                    SizedBox(width: compact ? 8 : 11),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: ink,
                          fontSize: titleSize,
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
                        fontSize: titleSize,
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
    );
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 4 : 8),
      child: compact ? card : _ClearCard(child: card),
    );
  }

  Widget _placeBottomButton(Color ink) {
    return _ClearCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: OutlinedButton(
          key: const Key('place-at-bottom'),
          onPressed: () {
            final routine = MendingScope.of(
              context,
            ).findRoutine(widget.routineId);
            if (routine == null) return;
            unawaited(_placePending(routine.slots.length));
          },
          style: stadiumOutline(ink).copyWith(
            minimumSize: WidgetStatePropertyAll(
              Size(double.infinity, _addRowHeight(context)),
            ),
            backgroundColor: WidgetStatePropertyAll(context.mending.paper),
            textStyle: const WidgetStatePropertyAll(
              TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          child: const Text('At the bottom'),
        ),
      ),
    );
  }

  Widget _placeGap(int index) {
    final ink = context.mending.ink;
    final selected = _insertAt == index;
    final height = _placeGapHeight(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: _ClearCard(
        child: Material(
          color: selected
              ? context.mending.blue.withValues(alpha: paletteQuiet)
              : context.mending.paper,
          shape: StadiumBorder(
            side: BorderSide(
              color: selected
                  ? context.mending.blue
                  : ink.withValues(alpha: paletteAlpha45),
              width: selected ? 2.5 : 1,
            ),
          ),
          child: InkWell(
            key: Key('place-gap-$index'),
            customBorder: const StadiumBorder(),
            onTap: () => _highlightGap(index),
            onDoubleTap: () => unawaited(_placePending(index)),
            child: SizedBox(
              height: height,
              child: Center(
                child: Text(
                  'Add exercise here',
                  style: TextStyle(
                    color: ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _placeActions(Color ink) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        OutlinedButton(
          key: const Key('place-cancel'),
          onPressed: _cancelPlacement,
          style: stadiumOutline(ink),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          key: const Key('place-apply'),
          onPressed: _insertAt == null
              ? null
              : () => unawaited(_applyPlacement()),
          style: stadiumOutline(ink),
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

/// The body icon, with the set count on the top left when there is more than one.
class _SlotThumb extends StatelessWidget {
  const _SlotThumb({
    required this.index,
    required this.sets,
    required this.child,
    this.size = 40,
  });

  final int index;
  final int sets;
  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (sets < 2) return child;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          child,
          Positioned(
            left: 0,
            top: 0,
            child: _SetsBadge(index: index, sets: sets),
          ),
        ],
      ),
    );
  }
}

/// The set count in a filled circle, sized to the digits.
class _SetsBadge extends StatelessWidget {
  const _SetsBadge({required this.index, required this.sets});

  final int index;
  final int sets;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    final style = TextStyle(
      color: ink,
      fontSize: 12,
      fontWeight: FontWeight.w800,
      height: 1,
    );
    final edge = _setsBadgeEdge(context, '$sets', style);
    return Container(
      key: Key('slot-sets-circle-$index'),
      width: edge,
      height: edge,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.mending.surface,
        shape: BoxShape.circle,
        border: Border.all(color: ink.withValues(alpha: paletteAlpha45)),
      ),
      child: Text('$sets', key: Key('slot-sets-badge-$index'), style: style),
    );
  }
}

/// Square that holds the set digits, the padding, and the circle stroke.
double _setsBadgeEdge(BuildContext context, String label, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  const pad = 3.0;
  const stroke = 1.0;
  final side = painter.width > painter.height ? painter.width : painter.height;
  painter.dispose();
  return side + pad * 2 + stroke * 2;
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

/// Height of an insert box while placing a new exercise.
double _placeGapHeight(BuildContext context) {
  return heightShare(
    context,
    phoneShare: 0.045,
    wideShare: 0.025,
    min: 32,
    max: 44,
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
      style: stadiumOutline(ink).copyWith(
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
        color: paletteWhite,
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
class _DurationTypeButton extends StatelessWidget {
  const _DurationTypeButton({
    required this.buttonKey,
    required this.label,
    required this.selected,
    required this.ink,
    required this.onPressed,
    this.fontSize = 22,
    this.height,
  });

  final Key buttonKey;
  final String label;
  final bool selected;
  final Color ink;
  final VoidCallback onPressed;
  final double fontSize;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      key: buttonKey,
      onPressed: onPressed,
      style: stadiumOutline(ink).copyWith(
        minimumSize: WidgetStatePropertyAll(Size(0, height ?? 40)),
        maximumSize: height == null
            ? null
            : WidgetStatePropertyAll(Size(double.infinity, height!)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: height == null
            ? VisualDensity.compact
            : VisualDensity.standard,
        textStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700),
        ),
        side: WidgetStatePropertyAll(
          BorderSide(
            color: selected
                ? context.mending.blue
                : ink.withValues(alpha: paletteAlpha45),
            width: selected ? 4 : 1,
          ),
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700),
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
              color: ink.withValues(
                alpha: enabled ? paletteAlpha45 : paletteQuiet,
              ),
            ),
          ),
          child: Icon(
            widget.icon,
            size: 24,
            color: enabled ? ink : ink.withValues(alpha: paletteQuiet),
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
            side: BorderSide(color: ink.withValues(alpha: paletteAlpha45)),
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
      style: stadiumOutline(ink).copyWith(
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

class _DragGrip extends StatelessWidget {
  const _DragGrip();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Icon(
        Icons.drag_indicator,
        size: 22,
        color: context.mending.ink.withValues(alpha: paletteAlpha45),
      ),
    );
  }
}

const _cardRadius = Radius.circular(16);

/// A row the edit barrier leaves full color and tappable.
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
              color: paletteWhite,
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
