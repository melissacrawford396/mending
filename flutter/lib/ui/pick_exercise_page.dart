import 'package:flutter/material.dart';

import '../domain/body_area.dart';
import '../domain/effective.dart';
import '../domain/exercise_order.dart';
import '../domain/movement_type.dart';
import '../domain/readiness.dart';
import '../state/app_model.dart';
import '../state/mending_scope.dart';
import 'add_exercise_page.dart';
import 'area_movements.dart';
import 'body_fold_page.dart';
import 'routine_edit_page.dart';
import 'theme.dart';

/// Every catalog exercise, with search and filters. The Add exercise page and
/// the Exercises tab use the same rows. Add returns the checked ids. The
/// Exercises tab opens an exercise on tap, and offers a new routine once any
/// are checked.
class PickExercisePage extends StatefulWidget {
  const PickExercisePage({super.key, this.picking = true, this.rewind});

  final bool picking;

  /// The Exercises tab fires this when you leave, so the list starts over.
  final Listenable? rewind;

  @override
  State<PickExercisePage> createState() => _PickExercisePageState();
}

class _PickExercisePageState extends State<PickExercisePage> {
  final _query = TextEditingController();
  final _scroll = ScrollController();
  final _areas = <BodyArea>{};
  final _order = <ExerciseOrder>[];
  final _picked = <String>[];

  @override
  void initState() {
    super.initState();
    _query.addListener(_onQuery);
    widget.rewind?.addListener(_onRewind);
  }

  @override
  void didUpdateWidget(PickExercisePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rewind == widget.rewind) return;
    oldWidget.rewind?.removeListener(_onRewind);
    widget.rewind?.addListener(_onRewind);
  }

  @override
  void dispose() {
    widget.rewind?.removeListener(_onRewind);
    _query.removeListener(_onQuery);
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onQuery() => setState(() {});

  void _onRewind() {
    _query.clear();
    _areas.clear();
    _order.clear();
    _picked.clear();
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  List<MovementType> _visible(AppModel model) {
    final needle = _query.text.trim().toLowerCase();
    final matched = [
      for (final movement in model.catalog.movements)
        if (_areas.isEmpty ||
            _areas.contains(
              effectiveArea(movement, model.findExercise(movement.id)),
            ))
          if (needle.isEmpty || movement.name.toLowerCase().contains(needle))
            movement,
    ];
    return withHiddenLast(
      orderedMovements(
        movements: matched,
        order: _order,
        catalogIndex: model.catalog.indexOf,
        starred: (id) => model.findExercise(id)?.starred ?? false,
        latest: (id) =>
            latestCompletionAt(model.completions, model.activeProfileId, id),
        areaOf: (movement) =>
            effectiveArea(movement, model.findExercise(movement.id)),
      ),
      (id) => model.findExercise(id)?.hidden ?? false,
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
                    const _FilterLabel('Filters:'),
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
    final picking = widget.picking;
    final browser = Column(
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
                    border: Border.all(
                      color: ink.withValues(alpha: paletteAlpha35),
                    ),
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
                            contentPadding: EdgeInsets.symmetric(vertical: 10),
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
          child: Stack(
            children: [
              movements.isEmpty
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
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 20),
                      itemCount: movements.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final movement = movements[index];
                        final exercise = model.findExercise(movement.id);
                        final mark = movementMarkColor(
                          context,
                          passed: exercise?.passed ?? false,
                          hidden: exercise?.hidden ?? false,
                        );
                        return _ExerciseCard(
                          color: mark,
                          checked: _picked.contains(movement.id),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Checkbox(
                                key: Key('pick-${movement.id}'),
                                value: _picked.contains(movement.id),
                                onChanged: (_) => _togglePicked(movement.id),
                              ),
                              Expanded(
                                child: MovementTile(
                                  movement: movement,
                                  active: true,
                                  showActions: true,
                                  showPass: false,
                                  onChecked: picking
                                      ? () => _togglePicked(movement.id)
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 8,
                child: Center(
                  child: _AddCustomExerciseButton(
                    onCreated: picking
                        ? (id) {
                            setState(() {
                              if (!_picked.contains(id)) _picked.add(id);
                            });
                          }
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_picked.isNotEmpty)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: picking
                  ? FilledButton(
                      key: const Key('add-picked'),
                      onPressed: () =>
                          Navigator.of(context).pop(List<String>.of(_picked)),
                      style: FilledButton.styleFrom(
                        minimumSize: Size.fromHeight(
                          heightShare(
                            context,
                            phoneShare: 0.06,
                            wideShare: 0.03,
                            min: 44,
                            max: 64,
                          ),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Text('Add'),
                    )
                  : FilledButton(
                      key: const Key('make-routine-from-selection'),
                      onPressed: _makeRoutine,
                      style: FilledButton.styleFrom(
                        minimumSize: Size.fromHeight(
                          heightShare(
                            context,
                            phoneShare: 0.06,
                            wideShare: 0.03,
                            min: 44,
                            max: 64,
                          ),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Text('Make new routine'),
                    ),
            ),
          ),
      ],
    );
    if (!picking) return browser;
    return Scaffold(
      appBar: AppBar(title: const Text('Add exercise')),
      body: browser,
    );
  }

  void _togglePicked(String id) {
    setState(() {
      if (!_picked.remove(id)) _picked.add(id);
    });
  }

  Future<void> _makeRoutine() async {
    final model = MendingScope.of(context);
    final ids = List<String>.of(_picked);
    final routine = await model.createRoutine();
    for (final id in ids) {
      await model.addExerciseSlot(routine.id, id);
    }
    if (!mounted) return;
    setState(() => _picked.clear());
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RoutineEditPage(routineId: routine.id),
      ),
    );
  }
}

class _AddCustomExerciseButton extends StatelessWidget {
  const _AddCustomExerciseButton({this.onCreated});

  final ValueChanged<String>? onCreated;

  @override
  Widget build(BuildContext context) {
    final height = heightShare(
      context,
      phoneShare: 0.06,
      wideShare: 0.03,
      min: 44,
      max: 64,
    );
    final disc = height * 0.72;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return SizedBox(
      height: height,
      child: FloatingPill(
        child: InkWell(
          key: const Key('add-custom-exercise'),
          onTap: () async {
            final id = await Navigator.of(context).push<String>(
              MaterialPageRoute<String>(
                builder: (_) => const AddExercisePage(),
              ),
            );
            if (id != null) onCreated?.call(id);
          },
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: context.mending.blue,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox(
                    width: disc,
                    height: disc,
                    child: Icon(
                      Icons.add,
                      size: disc * 0.55,
                      color: context.mending.isDark ? mendingInk : paletteWhite,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Add Exercise',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.mending.ink,
                      fontSize: (height * 0.30 / scale).clamp(13.0, 22.0),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({required this.child, this.color, this.checked = false});

  final Widget child;
  final Color? color;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color ?? context.mending.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: checked
              ? context.mending.blue
              : context.mending.ink.withValues(alpha: paletteAlpha35),
          width: checked ? 2 : 1,
        ),
      ),
      child: child,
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
