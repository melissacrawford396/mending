import 'package:flutter/material.dart';

import '../domain/body_area.dart';
import '../domain/exercise_order.dart';
import '../domain/movement_type.dart';
import '../domain/my_exercise.dart';
import '../domain/readiness.dart';
import '../state/app_model.dart';
import '../state/mending_scope.dart';
import 'area_movements.dart';
import 'body_fold_page.dart';
import 'theme.dart';

/// Chooses a catalog exercise for a routine. The row that is tapped is returned.
class PickExercisePage extends StatefulWidget {
  const PickExercisePage({super.key});

  @override
  State<PickExercisePage> createState() => _PickExercisePageState();
}

class _PickExercisePageState extends State<PickExercisePage> {
  final _query = TextEditingController();
  final _areas = <BodyArea>{};
  final _order = <ExerciseOrder>[];

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<MovementType> _visible(AppModel model) {
    final needle = _query.text.trim().toLowerCase();
    final matched = [
      for (final movement in model.catalog.movements)
        if (_areas.isEmpty || _areas.contains(movement.area))
          if (needle.isEmpty || movement.name.toLowerCase().contains(needle))
            movement,
    ];
    return orderedMovements(
      movements: matched,
      order: _order,
      catalogIndex: model.catalog.indexOf,
      starred: (id) => model.findExercise(id)?.starred ?? false,
      latest: (id) => latestCompletionAt(model.completions, currentUser, id),
    );
  }

  void _toggleOrder(ExerciseOrder key) {
    if (key == ExerciseOrder.recentlyDone) {
      _order.remove(ExerciseOrder.leastRecently);
    } else if (key == ExerciseOrder.leastRecently) {
      _order.remove(ExerciseOrder.recentlyDone);
    }
    if (!_order.remove(key)) _order.add(key);
  }

  Future<void> _openFilter() async {
    final openBody = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: context.mending.surface,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheet) {
            void change(VoidCallback update) {
              setState(update);
              setSheet(() {});
            }

            final height = MediaQuery.sizeOf(context).height * 0.75;
            return SafeArea(
              child: SizedBox(
                height: height,
                child: ListView(
                  key: const Key('exercise-filter-list'),
                  children: [
                    const _FilterLabel('Body'),
                    ListTile(
                      key: const Key('body-fold'),
                      leading: const Icon(Icons.accessibility_new_outlined),
                      title: const Text('Body fold'),
                      subtitle: Text(
                        _areas.isEmpty
                            ? 'All body parts'
                            : _areas.map((area) => area.label).join(', '),
                      ),
                      onTap: () => Navigator.of(sheetContext).pop(true),
                    ),
                    const _FilterLabel('Order by'),
                    for (final key in ExerciseOrder.values)
                      CheckboxListTile(
                        key: Key('order-${key.name}'),
                        title: Text(_orderLabel(key)),
                        value: _order.contains(key),
                        onChanged: (_) => change(() => _toggleOrder(key)),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (!mounted || openBody != true) return;
    final next = await Navigator.of(context).push<Set<BodyArea>>(
      MaterialPageRoute<Set<BodyArea>>(
        builder: (_) => BodyFoldPage(initial: _areas),
      ),
    );
    if (!mounted || next == null) return;
    setState(() {
      _areas
        ..clear()
        ..addAll(next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final movements = _visible(model);
    final ink = context.mending.ink;
    return Scaffold(
      appBar: AppBar(title: const Text('Add exercise')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 12, 8),
            child: Row(
              children: [
                IconButton(
                  key: const Key('exercise-filter'),
                  tooltip: 'Filter',
                  onPressed: _openFilter,
                  icon: const Icon(Icons.filter_list_rounded),
                ),
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.mending.paper,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: ink.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Icon(Icons.search, size: 20, color: ink),
                        ),
                        Expanded(
                          child: TextField(
                            key: const Key('movement-search'),
                            controller: _query,
                            textInputAction: TextInputAction.search,
                            style: TextStyle(color: ink, fontSize: 16),
                            decoration: const InputDecoration(
                              isCollapsed: true,
                              border: InputBorder.none,
                              hintText: 'Search',
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_areas.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final area in BodyArea.values)
                    if (_areas.contains(area))
                      InputChip(
                        key: Key('area-chip-${area.name}'),
                        label: Text(area.label),
                        onDeleted: () => setState(() => _areas.remove(area)),
                      ),
                ],
              ),
            ),
          Expanded(
            child: movements.isEmpty
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: Text(
                      'No movements match.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: ink, fontSize: 16),
                    ),
                  )
                : ListView.separated(
                    key: const Key('exercise-list'),
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: movements.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final movement = movements[index];
                      return MovementTile(
                        movement: movement,
                        active: true,
                        showActions: true,
                        onTap: () => Navigator.of(context).pop(movement.id),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterLabel extends StatelessWidget {
  const _FilterLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        text,
        style: TextStyle(
          color: context.mending.ink,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

String _orderLabel(ExerciseOrder key) {
  return switch (key) {
    ExerciseOrder.alphabetical => 'Alphabetical',
    ExerciseOrder.bodyPart => 'Body part grouping',
    ExerciseOrder.recentlyDone => 'Recently done',
    ExerciseOrder.leastRecently => 'Least recently done',
    ExerciseOrder.starred => 'Starred',
  };
}
