import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/body_area.dart';
import '../domain/effective.dart';
import '../domain/movement_type.dart';
import '../domain/my_exercise.dart';
import '../domain/routine.dart';
import '../state/app_model.dart';
import '../state/mending_scope.dart';
import 'body_area_icon.dart';
import 'collapsing_title_bar.dart';
import 'movement_visual_view.dart';
import 'note.dart';
import 'routine_edit_page.dart';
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

class MovementPage extends StatelessWidget {
  const MovementPage({super.key, required this.movement});

  final MovementType movement;

  Future<void> _appendTo(AppModel model, String routineId) async {
    final routine = model.findRoutine(routineId);
    if (routine == null) return;
    await model.reorderSlots(routineId, [
      ...routine.slots,
      RoutineSlot.exercise(
        id: newRoutineSlotId(),
        movementId: movement.id,
        side: movement.sided ? SlotSide.both : null,
      ),
    ]);
  }

  Future<void> _addToRoutine(BuildContext context, AppModel model) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: false,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: context.mending.paper,
      builder: (sheetContext) {
        final routines = MendingScope.of(sheetContext).routines;
        final height = MediaQuery.sizeOf(sheetContext).height * 0.55;
        return SafeArea(
          child: SizedBox(
            height: height,
            child: ListView(
              children: [
                for (final routine in routines)
                  ListTile(
                    key: Key('add-routine-${routine.id}'),
                    title: Text(routine.name),
                    onTap: () => Navigator.of(sheetContext).pop(routine.id),
                  ),
                ListTile(
                  key: const Key('add-routine-new'),
                  leading: const Icon(Icons.add),
                  title: const Text('New routine'),
                  onTap: () => Navigator.of(sheetContext).pop(''),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (choice == null || !context.mounted) return;
    final current = MendingScope.of(context);
    if (choice.isEmpty) {
      final created = await current.createRoutine();
      await _appendTo(current, created.id);
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RoutineEditPage(routineId: created.id),
        ),
      );
      return;
    }
    await _appendTo(current, choice);
    if (!context.mounted) return;
    final routine = MendingScope.of(context).findRoutine(choice);
    showNote(context, 'Added to ${routine?.name ?? 'routine'}');
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final exercise =
        model.findExercise(movement.id) ?? MyExercise.from(movement);
    final area = effectiveArea(movement, exercise);
    final width = MediaQuery.sizeOf(context).width;
    final titleStyle = TextStyle(
      color: context.mending.ink,
      fontSize: exerciseTitleSize(width),
      fontWeight: FontWeight.w800,
      height: 1.2,
    );
    final canDelete = model.isAddedExercise(movement.id);
    final routines = [
      for (final routine in model.routines)
        if (routine.slots.any((slot) => slot.movementId == movement.id))
          routine,
    ];
    final ink = context.mending.ink;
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
              trailingWidth: _menuSlot,
              title: Text(
                movement.name,
                key: const Key('exercise-title'),
                style: titleStyle,
                strutStyle: exerciseTitleStrut(titleStyle),
              ),
              trailingBuilder: (line) => _ExerciseMenu(
                line: line,
                hidden: exercise.hidden,
                canDelete: canDelete,
                onSelected: (value) {
                  switch (value) {
                    case 'area':
                      unawaited(
                        _pickBodyPart(context, model, movement, exercise),
                      );
                    case 'hide':
                      unawaited(model.setHidden(movement, !exercise.hidden));
                    case 'delete':
                      unawaited(_confirmDeleteExercise(context, movement));
                  }
                },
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
                      side: BorderSide(color: ink.withValues(alpha: 0.45)),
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
                      color: exercise.starred ? context.mending.blue : ink,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    BodyAreaIcon(area: area, size: 28),
                    const SizedBox(width: 8),
                    Text(
                      area.label,
                      style: TextStyle(
                        color: context.mending.blue,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  'Description',
                  style: TextStyle(
                    color: ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  movement.description,
                  style: TextStyle(color: ink, height: 1.4, fontSize: 16),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  key: const Key('add-to-routine'),
                  onPressed: () => _addToRoutine(context, model),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    textStyle: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Add to routine'),
                ),
                const SizedBox(height: 28),
                Text(
                  'Routines',
                  style: TextStyle(
                    color: ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                if (routines.isEmpty)
                  Text(
                    'Not in a routine yet.',
                    style: TextStyle(color: ink.withValues(alpha: 0.72)),
                  )
                else
                  for (final routine in routines)
                    ListTile(
                      key: Key('exercise-routine-${routine.id}'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        routine.name,
                        style: TextStyle(
                          color: ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      trailing: Icon(Icons.chevron_right, color: ink),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              RoutineEditPage(routineId: routine.id),
                        ),
                      ),
                    ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseMenu extends StatelessWidget {
  const _ExerciseMenu({
    required this.line,
    required this.hidden,
    required this.canDelete,
    required this.onSelected,
  });

  final double line;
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
