import 'package:flutter/material.dart';

import '../domain/body_area.dart';
import '../domain/completion.dart';
import '../domain/effective.dart';
import '../domain/movement_visual.dart';
import '../domain/review_prompt.dart';
import '../domain/routine.dart';
import '../domain/undo_stack.dart';
import '../domain/weight_unit.dart';
import '../state/app_model.dart';
import '../state/mending_scope.dart';
import 'body_area_icon.dart';
import 'confirm_delete.dart';
import 'history_editor.dart';
import 'movement_visual_view.dart';
import 'outline_controls.dart';
import 'theme.dart';
import 'track_feelings_page.dart';


part 'history_calendar.dart';
const _pastMonths = 18;
const _futureMonths = 7;
const _monthPage = 12;

const _weekdays = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, required this.visit});

  /// Bumps when History is opened from another tab. The calendar is rebuilt
  /// at today, and the month, week, or last-3-days choice stays.
  final ValueNotifier<int> visit;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

enum _HistoryView { month, week, last3 }

const _viewLabels = {
  _HistoryView.month: 'Month',
  _HistoryView.week: 'Week',
  _HistoryView.last3: 'Last 3 days',
};

class _HistoryPageState extends State<HistoryPage> {
  var _view = _HistoryView.month;
  var _visit = 0;
  var _scroll = ScrollController();
  var _showToday = false;

  @override
  void initState() {
    super.initState();
    _visit = widget.visit.value;
    _scroll.addListener(_onCalendarScroll);
    widget.visit.addListener(_onVisit);
  }

  @override
  void didUpdateWidget(HistoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visit == widget.visit) return;
    oldWidget.visit.removeListener(_onVisit);
    widget.visit.addListener(_onVisit);
    _onVisit();
  }

  @override
  void dispose() {
    widget.visit.removeListener(_onVisit);
    _scroll.removeListener(_onCalendarScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _onVisit() {
    final next = widget.visit.value;
    if (next == _visit) return;
    _visit = next;
    final old = _scroll;
    old.removeListener(_onCalendarScroll);
    _scroll = ScrollController()..addListener(_onCalendarScroll);
    setState(() => _showToday = false);
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _onCalendarScroll() {
    if (!_scroll.hasClients) return;
    final away = _scroll.offset.abs() > 24;
    if (away == _showToday) return;
    setState(() => _showToday = away);
  }

  void _setView(_HistoryView choice) {
    setState(() {
      _view = choice;
      _showToday = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo(0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final byDay = _byDay(model.completions, model.activeProfileId);
    final width = MediaQuery.sizeOf(context).width;
    final control = width < 600
        ? (width * 0.05).clamp(20.0, 28.0)
        : (width * 0.024).clamp(20.0, 28.0);
    final icon = MediaQuery.textScalerOf(context).scale(control);
    final ink = context.mending.ink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
          child: Row(
            key: const Key('history-toolbar'),
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: PopupMenuButton<_HistoryView>(
                    key: const Key('history-mode'),
                    position: PopupMenuPosition.under,
                    initialValue: _view,
                    onSelected: _setView,
                    itemBuilder: (context) => [
                      for (final view in _HistoryView.values)
                        PopupMenuItem(
                          key: Key('history-view-${view.name}'),
                          value: view,
                          child: Text(
                            _viewLabels[view]!,
                            style: TextStyle(
                              fontSize: control,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            _viewLabels[_view]!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ink,
                              fontSize: control,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Icon(Icons.arrow_drop_down, color: ink, size: icon),
                      ],
                    ),
                  ),
                ),
              ),
              Visibility(
                key: const Key('history-today-slot'),
                visible: _showToday,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: OutlinedButton(
                  key: const Key('history-today'),
                  onPressed: () {
                    _scroll.animateTo(
                      0,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    );
                  },
                  style: stadiumOutline(ink).copyWith(
                    textStyle: WidgetStatePropertyAll(
                      TextStyle(fontSize: control, fontWeight: FontWeight.w700),
                    ),
                  ),
                  child: const Text('Today'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _HistoryCalendar(
            key: ValueKey('$_visit-${_view.name}'),
            view: _view,
            today: model.now(),
            byDay: byDay,
            scroll: _scroll,
            onDay: _openDay,
          ),
        ),
      ],
    );
  }

  void _openDay(DateTime day, List<Completion> rows) {
    if (rows.isEmpty) return;
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => HistoryDayPage(day: day)));
  }
}

/// The sessions on [day]. Each row can be checked, then moved or deleted.
class HistoryDayPage extends StatefulWidget {
  const HistoryDayPage({super.key, required this.day});

  final DateTime day;

  @override
  State<HistoryDayPage> createState() => _HistoryDayPageState();
}

class _HistoryDayPageState extends State<HistoryDayPage> {
  final _selected = <String>{};
  final _open = <String>{};
  final _edits = UndoStack<Completion>();

  String get _dayKey => sessionKeyFor(widget.day);

  List<Completion> _rows(AppModel model) {
    return _byDay(model.completions, model.activeProfileId)[_dayKey] ??
        const <Completion>[];
  }

  Future<void> _commit(List<Completion> next) async {
    final model = MendingScope.of(context);
    _edits.remember(_rows(model));
    await model.setDayCompletions(_dayKey, next);
  }

  Future<void> _undoEdit() async {
    if (!_edits.canUndo) return;
    final model = MendingScope.of(context);
    final previous = _edits.undo(_rows(model));
    if (previous == null) return;
    await model.setDayCompletions(_dayKey, previous);
  }

  Future<void> _redoEdit() async {
    if (!_edits.canRedo) return;
    final model = MendingScope.of(context);
    final next = _edits.redo(_rows(model));
    if (next == null) return;
    await model.setDayCompletions(_dayKey, next);
  }

  void _toggleOpen(String movementId) {
    setState(() {
      if (!_open.remove(movementId)) _open.add(movementId);
    });
  }

  void _toggleGroup(List<Completion> group) {
    setState(() {
      final ids = group.map((row) => row.id).toSet();
      final all = ids.every(_selected.contains);
      if (all) {
        _selected.removeAll(ids);
      } else {
        _selected.addAll(ids);
      }
    });
  }

  Future<void> _changeSet(Completion row, int index, int delta) async {
    final model = MendingScope.of(context);
    final movement = model.catalog.find(row.movementId);
    final timed =
        movement != null &&
        effectiveTimed(movement, model.findExercise(row.movementId));
    final step = timed ? holdStepSeconds : 1;
    final min = timed ? minHoldSeconds : 1;
    final max = timed ? maxHoldSeconds : maxReps;
    final next = List<int>.of(row.setReps);
    if (index < 0 || index >= next.length) return;
    next[index] = (next[index] + delta * step).clamp(min, max);
    await model.updateCompletion(row.copyWith(reps: next.first, setReps: next));
  }

  Future<void> _deleteSelected(List<Completion> rows) async {
    if (_selected.isEmpty) return;
    final yes = await confirmDelete(
      context,
      message: 'Delete the selected exercises?',
      cancelKey: const Key('history-delete-cancel'),
      confirmKey: const Key('history-delete-confirm'),
    );
    if (!yes || !mounted) return;
    final drop = Set<String>.of(_selected);
    setState(() => _selected.clear());
    await _commit([
      for (final row in rows)
        if (!drop.contains(row.id)) row,
    ]);
  }

  Future<void> _nudge(List<Completion> rows, int direction) async {
    if (_selected.isEmpty) return;
    final picked = <int>[];
    for (var i = 0; i < rows.length; i++) {
      if (_selected.contains(rows[i].id)) picked.add(i);
    }
    if (picked.isEmpty) return;
    if (direction < 0 && picked.first == 0) return;
    if (direction > 0 && picked.last >= rows.length - 1) return;
    final overIndex = direction < 0 ? picked.first - 1 : picked.last + 2;
    final moved = placeBlock(rows, [
      for (final row in rows)
        if (_selected.contains(row.id)) row.id,
    ], overIndex, (row) => row.id);
    final times = [for (final row in rows) row.completedAt]..sort();
    await _commit([
      for (var i = 0; i < moved.length; i++)
        moved[i].copyWith(completedAt: times[i]),
    ]);
  }

  Future<void> _copySelected(List<Completion> rows) async {
    if (_selected.isEmpty) return;
    final copies = [
      for (final row in rows)
        if (_selected.contains(row.id))
          row.copyWith(
            id: newCompletionId(),
            completedAt: row.completedAt.add(const Duration(seconds: 1)),
          ),
    ];
    await _commit([...rows, ...copies]);
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final rows = _rows(model);
    final ink = context.mending.ink;
    final allSelected = rows.isNotEmpty && _selected.length == rows.length;
    final picked = <int>[];
    for (var i = 0; i < rows.length; i++) {
      if (_selected.contains(rows[i].id)) picked.add(i);
    }
    final hasSelection = picked.isNotEmpty;
    final canUp = hasSelection && picked.first > 0;
    final canDown = hasSelection && picked.last < rows.length - 1;
    return Scaffold(
      key: const Key('history-day-zoom'),
      appBar: AppBar(title: Text(_dayTitle(widget.day))),
      bottomNavigationBar: _selectionBar(
        rows: rows,
        hasSelection: hasSelection,
        canUp: canUp,
        canDown: canDown,
      ),
      body: _dayList(model, rows, ink, allSelected),
    );
  }

  Widget _selectionBar({
    required List<Completion> rows,
    required bool hasSelection,
    required bool canUp,
    required bool canDown,
  }) {
    return Material(
        color: context.mending.surface,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleIconButton(
                  buttonKey: const Key('selection-undo'),
                  tooltip: 'Undo',
                  icon: Icons.undo,
                  onPressed: _edits.canUndo ? _undoEdit : null,
                ),
                const SizedBox(width: 6),
                CircleIconButton(
                  buttonKey: const Key('selection-redo'),
                  tooltip: 'Redo',
                  icon: Icons.redo,
                  onPressed: _edits.canRedo ? _redoEdit : null,
                ),
                const SizedBox(width: 16),
                CircleIconButton(
                  buttonKey: const Key('selection-up'),
                  tooltip: hasSelection
                      ? 'Move up'
                      : 'Tap the box on a row first.',
                  icon: Icons.arrow_upward,
                  tapShowsTooltip: !hasSelection,
                  onPressed: !hasSelection
                      ? () {}
                      : canUp
                      ? () => _nudge(rows, -1)
                      : null,
                ),
                const SizedBox(width: 6),
                CircleIconButton(
                  buttonKey: const Key('selection-down'),
                  tooltip: hasSelection
                      ? 'Move down'
                      : 'Tap the box on a row first.',
                  icon: Icons.arrow_downward,
                  tapShowsTooltip: !hasSelection,
                  onPressed: !hasSelection
                      ? () {}
                      : canDown
                      ? () => _nudge(rows, 1)
                      : null,
                ),
                const SizedBox(width: 16),
                CircleIconButton(
                  buttonKey: const Key('selection-delete'),
                  tooltip: hasSelection
                      ? 'Delete'
                      : 'Tap the box on a row first.',
                  icon: Icons.delete_outline,
                  tapShowsTooltip: !hasSelection,
                  onPressed: !hasSelection
                      ? () {}
                      : () => _deleteSelected(rows),
                ),
                const SizedBox(width: 20),
                CircleIconButton(
                  buttonKey: const Key('selection-copy'),
                  tooltip: hasSelection
                      ? 'Copy'
                      : 'Tap the box on a row first.',
                  icon: Icons.copy_outlined,
                  tapShowsTooltip: !hasSelection,
                  onPressed: !hasSelection ? () {} : () => _copySelected(rows),
                ),
              ],
            ),
          ),
        ),
      );
  }

  Widget _dayList(
    AppModel model,
    List<Completion> rows,
    Color ink,
    bool allSelected,
  ) {
    return ListView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        children: [
          Row(
            children: [
              OutlinedButton(
                key: const Key('history-select-all'),
                onPressed: rows.isEmpty
                    ? null
                    : () => setState(() {
                        if (allSelected) {
                          _selected.clear();
                        } else {
                          _selected
                            ..clear()
                            ..addAll(rows.map((row) => row.id));
                        }
                      }),
                style: stadiumOutline(ink),
                child: Text(allSelected ? 'Clear' : 'Select all'),
              ),
              const Spacer(),
              OutlinedButton(
                key: const Key('history-track'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TrackFeelingsPage(day: widget.day),
                    ),
                  );
                },
                style: stadiumOutline(ink),
                child: const Text('Track'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Text(
              _daySummary(model, rows),
              key: const Key('history-day-summary'),
              style: TextStyle(
                color: ink,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
              child: Text(
                'No exercises this day.',
                style: TextStyle(color: ink, fontSize: 16),
              ),
            )
          else
            for (final group in _exerciseGroups(rows)) ...[
              _ExerciseGroupTile(
                rows: group,
                open: _open.contains(group.first.movementId),
                checked: group.every((row) => _selected.contains(row.id)),
                onChecked: () => _toggleGroup(group),
                onToggle: () => _toggleOpen(group.first.movementId),
                onChangeSet: _changeSet,
                onOpen: (row) => showHistoryEditor(context, row),
              ),
              const SizedBox(height: 8),
            ],
        ],
    );
  }
}

class _ExerciseGroupTile extends StatelessWidget {
  const _ExerciseGroupTile({
    required this.rows,
    required this.open,
    required this.checked,
    required this.onChecked,
    required this.onToggle,
    required this.onChangeSet,
    required this.onOpen,
  });

  final List<Completion> rows;
  final bool open;
  final bool checked;
  final VoidCallback onChecked;
  final VoidCallback onToggle;
  final void Function(Completion row, int index, int delta) onChangeSet;
  final ValueChanged<Completion> onOpen;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final ink = context.mending.ink;
    final movementId = rows.first.movementId;
    final movement = model.catalog.find(movementId);
    final timed =
        movement != null &&
        effectiveTimed(movement, model.findExercise(movementId));
    final counts = [for (final row in rows) ...row.setReps];
    return Material(
      color: context.mending.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: ink.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Checkbox(
                key: Key('history-select-$movementId'),
                value: checked,
                onChanged: (_) => onChecked(),
              ),
              HistoryMark(area: _markArea(model, rows.first), size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _movementName(model, movementId),
                      style: TextStyle(
                        color: ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      setsRepsLabel(counts, seconds: timed),
                      style: TextStyle(color: ink.withValues(alpha: 0.72)),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: Key('history-expand-$movementId'),
                tooltip: open ? 'Hide sets' : 'Show sets',
                onPressed: onToggle,
                style: IconButton.styleFrom(
                  side: BorderSide(color: ink.withValues(alpha: 0.45)),
                  shape: const CircleBorder(),
                ),
                icon: Icon(open ? Icons.expand_less : Icons.expand_more),
              ),
            ],
          ),
          if (open)
            for (final row in rows)
              for (var index = 0; index < row.setReps.length; index++)
                _SetLine(
                  row: row,
                  index: index,
                  timed: timed,
                  ink: ink,
                  onChange: (delta) => onChangeSet(row, index, delta),
                  onOpen: () => onOpen(row),
                  use24Hour: MendingScope.of(context).use24Hour,
                ),
        ],
      ),
    );
  }
}

class _SetLine extends StatelessWidget {
  const _SetLine({
    required this.row,
    required this.index,
    required this.timed,
    required this.ink,
    required this.onChange,
    required this.onOpen,
    required this.use24Hour,
  });

  final Completion row;
  final int index;
  final bool timed;
  final Color ink;
  final ValueChanged<int> onChange;
  final VoidCallback onOpen;
  final bool use24Hour;

  @override
  Widget build(BuildContext context) {
    final local = row.completedAt.toLocal();
    final count = row.setReps[index];
    final label = timed ? restLabel(count) : '$count';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
      child: Row(
        children: [
          InkWell(
            key: Key('history-set-${row.id}-$index'),
            onTap: onOpen,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  index == 0
                      ? clockLabel(
                          local.hour,
                          local.minute,
                          use24Hour: use24Hour,
                        )
                      : 'Set ${index + 1}',
                  style: TextStyle(color: ink, fontSize: 16),
                ),
                if (index == 0)
                  if (row.side?.mark case final mark?) ...[
                    const SizedBox(width: 6),
                    Text(
                      mark,
                      style: TextStyle(
                        color: ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                if (index == 0)
                  if (row.weight case final kg?) ...[
                    const SizedBox(width: 6),
                    Text(
                      formatWeight(kg, MendingScope.of(context).weightUnit),
                      key: Key('history-weight-${row.id}'),
                      style: TextStyle(
                        color: ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
              ],
            ),
          ),
          const Spacer(),
          IconButton(
            key: Key('history-set-remove-${row.id}-$index'),
            tooltip: 'Less',
            onPressed: () => onChange(-1),
            style: IconButton.styleFrom(
              side: BorderSide(color: ink.withValues(alpha: 0.45)),
              shape: const CircleBorder(),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 64,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: ink,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            key: Key('history-set-add-${row.id}-$index'),
            tooltip: 'More',
            onPressed: () => onChange(1),
            style: IconButton.styleFrom(
              side: BorderSide(color: ink.withValues(alpha: 0.45)),
              shape: const CircleBorder(),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}

List<List<Completion>> _exerciseGroups(List<Completion> rows) {
  final order = <String>[];
  final byId = <String, List<Completion>>{};
  for (final row in rows) {
    byId
        .putIfAbsent(row.movementId, () {
          order.add(row.movementId);
          return [];
        })
        .add(row);
  }
  return [for (final id in order) byId[id]!];
}

String _daySummary(AppModel model, List<Completion> rows) {
  var seconds = 0;
  final ids = <String>{};
  for (final row in rows) {
    ids.add(row.movementId);
    final movement = model.catalog.find(row.movementId);
    final timed =
        movement != null &&
        effectiveTimed(movement, model.findExercise(row.movementId));
    if (!timed) continue;
    for (final count in row.setReps) {
      seconds += count;
    }
  }
  final exercises = ids.length == 1 ? '1 exercise' : '${ids.length} exercises';
  return '${restLabel(seconds)} · $exercises';
}
