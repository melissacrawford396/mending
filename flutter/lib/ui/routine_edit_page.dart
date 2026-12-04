import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/effective.dart';
import '../domain/routine.dart';
import '../state/mending_scope.dart';
import 'body_area_icon.dart';
import 'celebration_page.dart';
import 'pick_exercise_page.dart';
import 'rest_countdown_page.dart';
import 'session_page.dart';
import 'slot_length_page.dart';
import 'theme.dart';

class RoutineEditPage extends StatefulWidget {
  const RoutineEditPage({super.key, required this.routineId});

  final String routineId;

  @override
  State<RoutineEditPage> createState() => _RoutineEditPageState();
}

class _RoutineEditPageState extends State<RoutineEditPage> {
  final _name = TextEditingController();
  final _nameFocus = FocusNode();
  final _undo = <List<RoutineSlot>>[];
  final _redo = <List<RoutineSlot>>[];
  var _named = false;
  var _playing = false;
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
    _nameFocus.addListener(() {
      if (!_nameFocus.hasFocus) _rename();
    });
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _name.dispose();
    _nameFocus.dispose();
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
          a[i].seconds != b[i].seconds) {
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
    final movementId = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const PickExercisePage()),
    );
    if (!mounted || movementId == null) return;
    final routine = MendingScope.of(context).findRoutine(widget.routineId);
    if (routine == null) return;
    await _commit([
      ...routine.slots,
      RoutineSlot.exercise(id: newRoutineSlotId(), movementId: movementId),
    ]);
  }

  Future<void> _addRest() async {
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
    );
  }

  Future<void> _copyUnder(String slotId) async {
    final routine = MendingScope.of(context).findRoutine(widget.routineId);
    if (routine == null) return;
    final index = routine.slots.indexWhere((slot) => slot.id == slotId);
    if (index < 0) return;
    final copy = _duplicate(routine.slots[index]);
    final next = List<RoutineSlot>.of(routine.slots);
    next.insert(index + 1, copy);
    await _commit(next);
    if (mounted) _flash([copy.id]);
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
    final timed = effectiveTimed(movement, exercise);
    final value = slot.count ?? effectiveReps(movement, exercise);
    return _SlotBounds(
      value: value,
      min: timed ? minHoldSeconds : 1,
      max: timed ? maxHoldSeconds : maxReps,
      step: timed ? holdStepSeconds : 1,
      label: routineSlotLength(slot, movement, exercise),
    );
  }

  Future<void> _step(String slotId, int direction) async {
    final model = MendingScope.of(context);
    final routine = model.findRoutine(widget.routineId);
    if (routine == null) return;
    RoutineSlot? slot;
    for (final item in routine.slots) {
      if (item.id == slotId) slot = item;
    }
    if (slot == null) return;
    final bounds = _bounds(slot);
    if (bounds == null) return;
    final value = (bounds.value + direction * bounds.step).clamp(
      bounds.min,
      bounds.max,
    );
    if (value == bounds.value) return;
    await _commit([
      for (final item in routine.slots)
        if (item.id != slotId)
          item
        else if (item.isRest)
          item.copyWith(seconds: value)
        else
          item.copyWith(count: value),
    ]);
  }

  Future<void> _openRow(BuildContext rowContext, String slotId) async {
    final box = rowContext.findRenderObject() as RenderBox?;
    final overlay = Navigator.of(context).overlay?.context.findRenderObject();
    if (box == null || overlay is! RenderBox || !box.hasSize) return;
    final origin = box.localToGlobal(Offset.zero, ancestor: overlay);
    final left = origin.dx.clamp(8.0, overlay.size.width - 220);
    var top = origin.dy + box.size.height;
    if (top + 132 > overlay.size.height) {
      top = (origin.dy - 132).clamp(8.0, overlay.size.height - 132);
    }
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: const Color(0x33000000),
      pageBuilder: (dialogContext, _, _) {
        return SizedBox.expand(
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => Navigator.of(dialogContext).pop(),
                  behavior: HitTestBehavior.opaque,
                ),
              ),
              Positioned(
                left: left,
                top: top,
                child: _RowMenu(
                  routineId: widget.routineId,
                  slotId: slotId,
                  boundsFor: _bounds,
                  onStep: (direction) => _step(slotId, direction),
                  onCopy: () {
                    Navigator.of(dialogContext).pop();
                    unawaited(_copyUnder(slotId));
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<bool> _askDelete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) {
        final ink = context.mending.ink;
        return AlertDialog(
          content: const Text('Delete the selected rows?'),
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

  Future<void> _play(Routine routine) async {
    if (_playing || !routine.slots.any((slot) => !slot.isRest)) return;
    final model = MendingScope.of(context);
    setState(() => _playing = true);
    final slots = List<RoutineSlot>.of(routine.slots);
    final rounds = routine.sets;
    final routineName = routine.name;
    SessionStepResult? last;
    var stopped = false;
    for (var round = 0; round < rounds && !stopped; round++) {
      for (final slot in slots) {
        if (!mounted) return;
        if (slot.isRest) {
          final goOn = await Navigator.of(context).push<bool>(
            MaterialPageRoute<bool>(
              builder: (_) => RestCountdownPage(seconds: slot.restSeconds),
            ),
          );
          if (goOn != true) {
            stopped = true;
            break;
          }
          continue;
        }
        final movement = model.catalog.find(slot.movementId!);
        if (movement == null) continue;
        final exercise = model.findExercise(movement.id);
        final timed = effectiveTimed(movement, exercise);
        final raw = slot.count ?? effectiveReps(movement, exercise);
        final reps = timed
            ? raw.clamp(minHoldSeconds, maxHoldSeconds)
            : raw.clamp(1, maxReps);
        final result = await Navigator.of(context).push<SessionStepResult>(
          MaterialPageRoute<SessionStepResult>(
            builder: (_) => SessionPage(
              movement: movement,
              sets: 1,
              reps: reps,
              restSeconds: 0,
              timed: timed,
              routineStep: true,
            ),
          ),
        );
        if (result == null) {
          stopped = true;
          break;
        }
        last = result;
      }
    }
    if (!mounted) return;
    setState(() => _playing = false);
    if (stopped) return;
    await Navigator.of(context).push(
      celebrationRoute(
        movementId: last?.movementId ?? '',
        movementName: routineName,
        setReps: last?.setReps ?? const [],
        summary: last == null ? 'Rest' : null,
        returnHome: false,
      ),
    );
  }

  void _toggleSelected(String id) {
    setState(() {
      if (!_selected.add(id)) _selected.remove(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final routine = model.findRoutine(widget.routineId);
    if (routine == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final ink = context.mending.ink;
    final hasExercise = routine.slots.any((slot) => !slot.isRest);
    final picked = [
      for (var i = 0; i < routine.slots.length; i++)
        if (_selected.contains(routine.slots[i].id)) i,
    ];
    final canUp = picked.isNotEmpty && picked.first > 0;
    final canDown = picked.isNotEmpty && picked.last < routine.slots.length - 1;
    final hasSelection = picked.isNotEmpty;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) unawaited(_rename());
      },
      child: Scaffold(
        appBar: AppBar(
          title: TextField(
            key: const Key('routine-name'),
            controller: _name,
            focusNode: _nameFocus,
            textInputAction: TextInputAction.done,
            style: TextStyle(
              color: ink,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
            decoration: const InputDecoration(
              isDense: true,
              border: InputBorder.none,
              hintText: 'Name',
            ),
            onSubmitted: (_) => _rename(),
          ),
        ),
        bottomNavigationBar: Material(
          color: context.mending.surface,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _CircleButton(
                      buttonKey: const Key('selection-undo'),
                      tooltip: 'Undo',
                      icon: Icons.undo,
                      onPressed: _undo.isEmpty ? null : _undoEdit,
                    ),
                    _CircleButton(
                      buttonKey: const Key('selection-redo'),
                      tooltip: 'Redo',
                      icon: Icons.redo,
                      onPressed: _redo.isEmpty ? null : _redoEdit,
                    ),
                    _CircleButton(
                      buttonKey: const Key('selection-up'),
                      tooltip: hasSelection
                          ? 'Move up'
                          : 'Tap the box on a row first.',
                      icon: Icons.arrow_upward,
                      tapShowsTooltip: !hasSelection,
                      onPressed: !hasSelection
                          ? () {}
                          : canUp
                          ? () => _nudge(-1)
                          : null,
                    ),
                    _CircleButton(
                      buttonKey: const Key('selection-down'),
                      tooltip: hasSelection
                          ? 'Move down'
                          : 'Tap the box on a row first.',
                      icon: Icons.arrow_downward,
                      tapShowsTooltip: !hasSelection,
                      onPressed: !hasSelection
                          ? () {}
                          : canDown
                          ? () => _nudge(1)
                          : null,
                    ),
                    _CircleButton(
                      buttonKey: const Key('selection-delete'),
                      tooltip: hasSelection
                          ? 'Delete'
                          : 'Tap the box on a row first.',
                      icon: Icons.delete_outline,
                      tapShowsTooltip: !hasSelection,
                      onPressed: !hasSelection ? () {} : _deleteSelected,
                    ),
                    _CircleButton(
                      buttonKey: const Key('selection-copy'),
                      tooltip: hasSelection
                          ? 'Copy'
                          : 'Tap the box on a row first.',
                      icon: Icons.copy_outlined,
                      tapShowsTooltip: !hasSelection,
                      onPressed: !hasSelection ? () {} : _copySelected,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        body: ListView(
          key: const Key('routine-edit-list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (hasExercise) ...[
              FilledButton.icon(
                key: const Key('routine-play'),
                onPressed: _playing ? null : () => _play(routine),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Play'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  textStyle: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Text(
                  'Rounds:',
                  style: TextStyle(
                    color: ink,
                    fontSize: 17,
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
                  buttonKey: const Key('routine-sets-remove'),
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
                _CircleButton(
                  buttonKey: const Key('routine-sets-add'),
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
            Row(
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
            const Divider(),
            for (var index = 0; index < routine.slots.length; index++)
              _dragRow(routine, index),
            _endTarget(routine),
          ],
        ),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AnimatedContainer(
        key: Key('routine-slot-$index'),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: flashed
              ? context.mending.blue.withValues(alpha: 0.35)
              : context.mending.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(16),
          child: Builder(
            builder: (rowContext) {
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _openRow(rowContext, slot.id),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 20, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const _DragGrip(),
                      IconButton(
                        key: Key('slot-select-$index'),
                        tooltip: 'Select',
                        onPressed: () => _toggleSelected(slot.id),
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(28, 28),
                        ),
                        icon: Icon(
                          _selected.contains(slot.id)
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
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
                        BodyAreaIcon(area: movement.area, size: 40)
                      else
                        Icon(Icons.accessibility_new, color: ink),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            color: ink,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        length,
                        style: TextStyle(
                          color: ink,
                          fontSize: 17,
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
    );
  }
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
    return OutlinedButton(
      key: buttonKey,
      onPressed: onPressed,
      style: _outlineStyle(ink).copyWith(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        ),
        visualDensity: VisualDensity.compact,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 4),
          Flexible(
            child: Text(label, overflow: TextOverflow.fade, softWrap: false),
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

class _RowMenu extends StatelessWidget {
  const _RowMenu({
    required this.routineId,
    required this.slotId,
    required this.boundsFor,
    required this.onStep,
    required this.onCopy,
  });

  final String routineId;
  final String slotId;
  final _SlotBounds? Function(RoutineSlot slot) boundsFor;
  final ValueChanged<int> onStep;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final routine = model.findRoutine(routineId);
    RoutineSlot? slot;
    if (routine != null) {
      for (final item in routine.slots) {
        if (item.id == slotId) slot = item;
      }
    }
    final bounds = slot == null ? null : boundsFor(slot);
    final ink = context.mending.ink;
    return Material(
      color: context.mending.surface,
      elevation: 8,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  bounds?.label ?? '',
                  key: const Key('slot-duration'),
                  style: TextStyle(
                    color: ink,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 16),
                _CircleButton(
                  buttonKey: const Key('slot-duration-remove'),
                  tooltip: 'Less',
                  icon: Icons.remove,
                  compact: true,
                  onPressed: bounds == null || bounds.value <= bounds.min
                      ? null
                      : () => onStep(-1),
                ),
                _CircleButton(
                  buttonKey: const Key('slot-duration-add'),
                  tooltip: 'More',
                  icon: Icons.add,
                  compact: true,
                  onPressed: bounds == null || bounds.value >= bounds.max
                      ? null
                      : () => onStep(1),
                ),
              ],
            ),
            OutlinedButton(
              key: const Key('slot-copy'),
              onPressed: onCopy,
              style: _outlineStyle(ink),
              child: const Text('Copy'),
            ),
          ],
        ),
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
    this.tapShowsTooltip = false,
  });

  final Key buttonKey;
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool compact;
  final bool tapShowsTooltip;

  @override
  Widget build(BuildContext context) {
    final button = IconButton(
      key: buttonKey,
      tooltip: tapShowsTooltip ? null : tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        side: BorderSide(color: context.mending.ink.withValues(alpha: 0.45)),
        shape: const CircleBorder(),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.all(compact ? 4 : 8),
        minimumSize: Size.square(compact ? 32 : 40),
      ),
      icon: Icon(icon, size: compact ? 18 : 24),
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
