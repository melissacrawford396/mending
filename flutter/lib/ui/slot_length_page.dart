import 'package:flutter/material.dart';

import '../domain/effective.dart';
import '../domain/movement_type.dart';
import '../domain/my_exercise.dart';
import '../domain/routine.dart';
import '../state/mending_scope.dart';
import 'theme.dart';

/// The length shown under a slot. A rest keeps its own seconds. An exercise
/// shows its saved count, or the exercise's own hold or reps.
String routineSlotLength(
  RoutineSlot slot,
  MovementType? movement,
  MyExercise? exercise,
) {
  if (slot.isRest) return '${slot.restSeconds}s';
  if (movement == null) return '';
  final count = slot.count ?? effectiveReps(movement, exercise);
  if (slot.timed ?? effectiveTimed(movement, exercise)) return restLabel(count);
  return count == 1 ? '1 rep' : '$count reps';
}

/// Opens the length page and saves Apply. Cancel writes nothing.
Future<void> openSlotLength(
  BuildContext context, {
  required String routineId,
  required RoutineSlot slot,
}) async {
  final model = MendingScope.of(context);
  final movement = slot.movementId == null
      ? null
      : model.catalog.find(slot.movementId!);
  final exercise = movement == null ? null : model.findExercise(movement.id);
  final timed =
      movement != null && (slot.timed ?? effectiveTimed(movement, exercise));
  final initial = slot.isRest
      ? slot.restSeconds
      : (slot.count ??
            (movement == null ? 1 : effectiveReps(movement, exercise)));
  final next = await Navigator.of(context).push<int>(
    MaterialPageRoute<int>(
      builder: (_) => SlotLengthPage(
        title: slot.isRest ? 'Rest' : movement?.name ?? 'Exercise',
        initial: initial,
        min: slot.isRest ? minRestSeconds : (timed ? minHoldSeconds : 1),
        max: slot.isRest ? 60 * 60 : (timed ? maxHoldSeconds : maxReps),
        step: slot.isRest ? restStepSeconds : (timed ? holdStepSeconds : 1),
        format: (value) {
          if (slot.isRest) return '${value}s';
          if (timed) return restLabel(value);
          return value == 1 ? '1 rep' : '$value reps';
        },
      ),
    ),
  );
  if (next == null || !context.mounted) return;
  if (slot.isRest) {
    await model.setRestSeconds(routineId, slot.id, next);
  } else {
    await model.setSlotCount(routineId, slot.id, next);
  }
}

/// Add and remove the seconds or reps for one routine slot.
class SlotLengthPage extends StatefulWidget {
  const SlotLengthPage({
    super.key,
    required this.title,
    required this.initial,
    required this.min,
    required this.max,
    required this.step,
    required this.format,
  });

  final String title;
  final int initial;
  final int min;
  final int max;
  final int step;
  final String Function(int value) format;

  @override
  State<SlotLengthPage> createState() => _SlotLengthPageState();
}

class _SlotLengthPageState extends State<SlotLengthPage> {
  late var value = widget.initial.clamp(widget.min, widget.max);

  void _add() {
    if (value >= widget.max) return;
    setState(() => value = (value + widget.step).clamp(widget.min, widget.max));
  }

  void _remove() {
    if (value <= widget.min) return;
    setState(() => value = (value - widget.step).clamp(widget.min, widget.max));
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            children: [
              const Spacer(),
              Text(
                widget.format(value),
                key: const Key('rest-seconds'),
                style: TextStyle(
                  color: ink,
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    key: const Key('rest-remove'),
                    tooltip: 'Less',
                    onPressed: value <= widget.min ? null : _remove,
                    icon: const Icon(Icons.remove),
                  ),
                  IconButton(
                    key: const Key('rest-add'),
                    tooltip: 'More',
                    onPressed: value >= widget.max ? null : _add,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('rest-cancel'),
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const Key('rest-apply'),
                      onPressed: () => Navigator.of(context).pop(value),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Apply'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
