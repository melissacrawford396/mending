import 'package:flutter/material.dart';

import '../domain/body_area.dart';
import '../domain/movement_type.dart';
import '../state/app_model.dart';
import '../state/mending_scope.dart';
import 'area_movements.dart';
import 'note.dart';
import 'theme.dart';

enum ExerciseMark { plain, starred, passed }

/// Every exercise, or the body parts in [initialAreas]. The figure is not on
/// this screen.
class ExerciseListPage extends StatefulWidget {
  const ExerciseListPage({
    super.key,
    this.initialAreas = const {},
    this.focusSearch = false,
  });

  final Set<BodyArea> initialAreas;
  final bool focusSearch;

  @override
  State<ExerciseListPage> createState() => _ExerciseListPageState();
}

class _ExerciseListPageState extends State<ExerciseListPage> {
  final _query = TextEditingController();
  final _focus = FocusNode();
  late final Set<BodyArea> _areas = {...widget.initialAreas};
  final _marks = <ExerciseMark>{};

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
    if (widget.focusSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  List<MovementType> _visible(AppModel model) {
    final needle = _query.text.trim().toLowerCase();
    final matched = [
      for (final movement in model.catalog.movements)
        if (_areas.isEmpty || _areas.contains(movement.area))
          if (_matchesMark(model, movement))
            if (needle.isEmpty || movement.name.toLowerCase().contains(needle))
              movement,
    ];
    final starred = [
      for (final movement in matched)
        if (model.findExercise(movement.id)?.starred ?? false) movement,
    ];
    return [
      ...starred,
      for (final movement in matched)
        if (!starred.contains(movement)) movement,
    ];
  }

  bool _matchesMark(AppModel model, MovementType movement) {
    if (_marks.isEmpty) return true;
    final exercise = model.findExercise(movement.id);
    final mark = (exercise?.starred ?? false)
        ? ExerciseMark.starred
        : (exercise?.passed ?? false)
        ? ExerciseMark.passed
        : ExerciseMark.plain;
    return _marks.contains(mark);
  }

  Future<void> _openFilter() async {
    await showModalBottomSheet<void>(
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
                    const _FilterLabel('Body parts'),
                    for (final area in BodyArea.values)
                      CheckboxListTile(
                        key: Key('filter-area-${area.name}'),
                        title: Text(area.label),
                        value: _areas.contains(area),
                        onChanged: (checked) => change(() {
                          if (checked ?? false) {
                            _areas.add(area);
                          } else {
                            _areas.remove(area);
                          }
                        }),
                      ),
                    const _FilterLabel('Your mark'),
                    for (final mark in ExerciseMark.values)
                      CheckboxListTile(
                        key: Key('filter-mark-${mark.name}'),
                        title: Text(_markLabel(mark)),
                        value: _marks.contains(mark),
                        onChanged: (checked) => change(() {
                          if (checked ?? false) {
                            _marks.add(mark);
                          } else {
                            _marks.remove(mark);
                          }
                        }),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final movements = _visible(model);
    final ink = context.mending.ink;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercises'),
        actions: [
          IconButton(
            key: const Key('exercise-filter'),
            tooltip: 'Filter',
            onPressed: _openFilter,
            icon: const Icon(Icons.filter_list_rounded),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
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
                      focusNode: _focus,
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
                        deleteButtonTooltipMessage: 'Remove ${area.label}.',
                        onDeleted: () {
                          setState(() => _areas.remove(area));
                          showNote(context, 'Removed ${area.label}.');
                        },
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
                    itemBuilder: (context, index) =>
                        MovementTile(movement: movements[index], active: true),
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

String _markLabel(ExerciseMark mark) {
  return switch (mark) {
    ExerciseMark.plain => 'No mark',
    ExerciseMark.starred => 'Starred',
    ExerciseMark.passed => 'Passed',
  };
}
