import 'package:flutter/material.dart';

import '../domain/body_area.dart';
import '../domain/completion.dart';
import '../domain/effective.dart';
import '../domain/movement_visual.dart';
import '../domain/review_prompt.dart';
import '../state/app_model.dart';
import '../state/mending_scope.dart';
import 'body_area_icon.dart';
import 'history_editor.dart';
import 'movement_visual_view.dart';
import 'theme.dart';
import 'track_feelings_page.dart';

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

const _shortMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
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
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ink,
                    side: BorderSide(color: ink.withValues(alpha: 0.45)),
                    shape: const StadiumBorder(),
                    textStyle: TextStyle(
                      fontSize: control,
                      fontWeight: FontWeight.w700,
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
  final _undo = <List<Completion>>[];
  final _redo = <List<Completion>>[];

  String get _dayKey => sessionKeyFor(widget.day);

  List<Completion> _rows(AppModel model) {
    return _byDay(model.completions, model.activeProfileId)[_dayKey] ??
        const <Completion>[];
  }

  Future<void> _commit(List<Completion> next) async {
    final model = MendingScope.of(context);
    _undo.add(_rows(model));
    _redo.clear();
    await model.setDayCompletions(_dayKey, next);
  }

  Future<void> _undoEdit() async {
    if (_undo.isEmpty) return;
    final model = MendingScope.of(context);
    final previous = _undo.removeLast();
    _redo.add(_rows(model));
    await model.setDayCompletions(_dayKey, previous);
  }

  Future<void> _redoEdit() async {
    if (_redo.isEmpty) return;
    final model = MendingScope.of(context);
    final next = _redo.removeLast();
    _undo.add(_rows(model));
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
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) {
        final ink = context.mending.ink;
        return AlertDialog(
          content: const Text('Delete the selected exercises?'),
          actions: [
            OutlinedButton(
              key: const Key('history-delete-cancel'),
              onPressed: () => Navigator.of(context).pop(false),
              style: _outline(ink),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              key: const Key('history-delete-confirm'),
              onPressed: () => Navigator.of(context).pop(true),
              style: _outline(ink),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (yes != true || !mounted) return;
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
    final moved = _placeRows(rows, [
      for (final row in rows)
        if (_selected.contains(row.id)) row.id,
    ], overIndex);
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
      bottomNavigationBar: Material(
        color: context.mending.surface,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _CircleButton(
                  buttonKey: const Key('selection-undo'),
                  tooltip: 'Undo',
                  icon: Icons.undo,
                  onPressed: _undo.isEmpty ? null : _undoEdit,
                ),
                const SizedBox(width: 6),
                _CircleButton(
                  buttonKey: const Key('selection-redo'),
                  tooltip: 'Redo',
                  icon: Icons.redo,
                  onPressed: _redo.isEmpty ? null : _redoEdit,
                ),
                const SizedBox(width: 16),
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
                      ? () => _nudge(rows, -1)
                      : null,
                ),
                const SizedBox(width: 6),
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
                      ? () => _nudge(rows, 1)
                      : null,
                ),
                const SizedBox(width: 16),
                _CircleButton(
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
                _CircleButton(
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
      ),
      body: ListView(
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
                style: _outline(ink),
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
                style: _outline(ink),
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
      ),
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
  });

  final Completion row;
  final int index;
  final bool timed;
  final Color ink;
  final ValueChanged<int> onChange;
  final VoidCallback onOpen;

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
                      ? _clock(local.hour, local.minute)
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

List<Completion> _placeRows(
  List<Completion> rows,
  List<String> movingIds,
  int overIndex,
) {
  if (movingIds.isEmpty) return List.of(rows);
  final movingSet = movingIds.toSet();
  final moving = <Completion>[];
  for (final id in movingIds) {
    for (final row in rows) {
      if (row.id == id) moving.add(row);
    }
  }
  if (moving.isEmpty) return List.of(rows);
  var insertAt = 0;
  final end = overIndex < 0 ? 0 : overIndex;
  for (var i = 0; i < rows.length && i < end; i++) {
    if (!movingSet.contains(rows[i].id)) insertAt++;
  }
  final rest = [
    for (final row in rows)
      if (!movingSet.contains(row.id)) row,
  ];
  final at = insertAt.clamp(0, rest.length);
  return [...rest.take(at), ...moving, ...rest.skip(at)];
}

ButtonStyle _outline(Color ink) {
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
    this.tapShowsTooltip = false,
  });

  final Key buttonKey;
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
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
        padding: const EdgeInsets.all(8),
        minimumSize: const Size.square(40),
      ),
      icon: Icon(icon, size: 24),
    );
    if (!tapShowsTooltip) return button;
    return Tooltip(
      message: tooltip,
      triggerMode: TooltipTriggerMode.tap,
      child: button,
    );
  }
}

/// Shared snap sizes. The scroll view keeps one physics object and reads this.
class _SnapPlan {
  double box = 1;
  double weekGap = 0;
  int anchorWeekday = DateTime.monday;

  /// Month view. [box] is one week row. [header] is the title and weekdays,
  /// included in the first row of each month.
  double header = 0;
  var byWeek = false;
  int anchorYear = 2026;
  int anchorMonth = 1;
}

/// A finger move and a fling both cover less ground than the default.
/// Letting go settles on a whole period.
class _SlowCalendarPhysics extends BouncingScrollPhysics {
  _SlowCalendarPhysics(this.plan, {super.parent});

  final _SnapPlan plan;

  static const _dragScale = 0.6;
  static const _flingScale = 0.35;

  @override
  _SlowCalendarPhysics applyTo(ScrollPhysics? ancestor) {
    return _SlowCalendarPhysics(plan, parent: buildParent(ancestor));
  }

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    return super.applyPhysicsToUserOffset(position, offset * _dragScale);
  }

  double _slot(int weekday) =>
      plan.box + (weekday == DateTime.saturday ? plan.weekGap : 0);

  int _nextWeekday(int weekday) =>
      weekday == DateTime.sunday ? DateTime.monday : weekday + 1;

  int _prevWeekday(int weekday) =>
      weekday == DateTime.monday ? DateTime.sunday : weekday - 1;

  double get _stride =>
      plan.byWeek ? plan.box + plan.header / 5 : plan.box + plan.weekGap / 7;

  int _weeksAt(int monthOffset) {
    return weeksInMonth(
      DateTime(plan.anchorYear, plan.anchorMonth + monthOffset, 1),
    );
  }

  /// Scroll offset of week [steps] after the first week of the anchor month.
  /// The first week of a month includes the title, so that step is taller.
  double _topWeek(int steps) {
    if (steps == 0) return 0;
    if (steps > 0) {
      var sum = 0.0;
      var monthOffset = 0;
      var weekInMonth = 0;
      for (var i = 0; i < steps; i++) {
        sum += weekInMonth == 0 ? plan.header + plan.box : plan.box;
        weekInMonth++;
        if (weekInMonth >= _weeksAt(monthOffset)) {
          monthOffset++;
          weekInMonth = 0;
        }
      }
      return sum;
    }
    var sum = 0.0;
    var monthOffset = 0;
    var weekInMonth = 0;
    for (var i = 0; i > steps; i--) {
      if (weekInMonth == 0) {
        monthOffset--;
        weekInMonth = _weeksAt(monthOffset);
      }
      weekInMonth--;
      sum -= weekInMonth == 0 ? plan.header + plan.box : plan.box;
    }
    return sum;
  }

  /// Scroll offset of the day [delta] days after the anchor.
  /// In month view, [delta] counts weeks.
  double _top(int delta) {
    if (plan.byWeek) return _topWeek(delta);
    if (delta == 0) return 0;
    if (delta > 0) {
      var sum = 0.0;
      var weekday = plan.anchorWeekday;
      for (var i = 0; i < delta; i++) {
        sum += _slot(weekday);
        weekday = _nextWeekday(weekday);
      }
      return sum;
    }
    var sum = 0.0;
    var weekday = plan.anchorWeekday;
    for (var i = 0; i > delta; i--) {
      weekday = _prevWeekday(weekday);
      sum -= _slot(weekday);
    }
    return sum;
  }

  double _nearest(double pixels) {
    final average = _stride;
    if (average <= 0) return pixels;
    var delta = (pixels / average).round();
    var best = _top(delta);
    final span = plan.byWeek ? 8 : 4;
    for (var step = -span; step <= span; step++) {
      final top = _top(delta + step);
      if ((top - pixels).abs() < (best - pixels).abs()) best = top;
    }
    return best;
  }

  /// Days after the anchor whose top is at the viewport's top edge.
  int topDelta(double pixels) {
    final average = _stride;
    if (average <= 0) return 0;
    var delta = (pixels / average).floor();
    for (var step = 0; step < 8; step++) {
      if (_top(delta + 1) <= pixels + 0.5) {
        delta += 1;
        continue;
      }
      if (_top(delta) > pixels + 0.5) {
        delta -= 1;
        continue;
      }
      return delta;
    }
    return delta;
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final slowed = velocity * _flingScale;
    final projected = position.pixels + slowed * 0.18;
    final target = _nearest(projected);
    final tolerance = toleranceFor(position);
    if ((target - position.pixels).abs() < tolerance.distance &&
        slowed.abs() < tolerance.velocity) {
      return null;
    }
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      slowed,
      tolerance: tolerance,
    );
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    return parent?.applyBoundaryConditions(position, value) ?? 0.0;
  }
}

const _sidePad = 12.0;
const _bandMarkBase = 32.0;
const _monthMarkBase = 22.0;
const _weekRule = 6.0;

double _titleRow(BuildContext context) {
  return MediaQuery.textScalerOf(context).scale(20) + 16;
}

double _weekdayRow(BuildContext context) {
  return MediaQuery.textScalerOf(context).scale(13) + 10;
}

/// Weeks that contain a day of [month], from the Sunday on or before the 1st.
int weeksInMonth(DateTime month) {
  final start = _weekStart(DateTime(month.year, month.month, 1));
  final last = DateTime(month.year, month.month + 1, 0);
  final days = DateTime.utc(
    last.year,
    last.month,
    last.day,
  ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
  return days ~/ 7 + 1;
}

class _HistoryCalendar extends StatefulWidget {
  const _HistoryCalendar({
    super.key,
    required this.view,
    required this.today,
    required this.byDay,
    required this.scroll,
    required this.onDay,
  });

  final _HistoryView view;
  final DateTime today;
  final Map<String, List<Completion>> byDay;
  final ScrollController scroll;
  final void Function(DateTime day, List<Completion> rows) onDay;

  @override
  State<_HistoryCalendar> createState() => _HistoryCalendarState();
}

class _HistoryCalendarState extends State<_HistoryCalendar> {
  static const _nowKey = Key('history-now');
  late var _past = switch (widget.view) {
    _HistoryView.week => 26 * 7,
    _HistoryView.last3 => 90,
    _ => _pastMonths,
  };
  late var _future = switch (widget.view) {
    _HistoryView.week => 8 * 7,
    _HistoryView.last3 => 30,
    _ => _futureMonths,
  };
  var _extent = 0.0;
  var _weekRow = 1.0;
  var _topDelta = 0;
  var _ready = false;
  var _growing = false;
  final _snap = _SnapPlan();
  late final _physics = _SlowCalendarPhysics(_snap);

  ScrollController get _controller => widget.scroll;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ready = true;
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_onScroll);
    super.dispose();
  }

  bool get _showsMonth =>
      widget.view == _HistoryView.week || widget.view == _HistoryView.last3;

  void _onScroll() {
    if (!_controller.hasClients) return;
    final nextTop = _showsMonth
        ? _physics.topDelta(_controller.offset)
        : _topDelta;
    final topMoved = nextTop != _topDelta;
    if (!_ready || _growing || _extent == 0) {
      if (topMoved) setState(() => _topDelta = nextTop);
      return;
    }
    final position = _controller.position;
    final edge = _extent * 2;
    if (position.pixels - position.minScrollExtent < edge) {
      _growing = true;
      setState(() {
        _past += _page;
        _topDelta = nextTop;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _growing = false);
    } else if (position.maxScrollExtent - position.pixels < edge) {
      _growing = true;
      setState(() {
        _future += _page;
        _topDelta = nextTop;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _growing = false);
    } else if (topMoved) {
      setState(() => _topDelta = nextTop);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        if (width < 7 || height < 7) return const SizedBox.shrink();
        final weekGap = height * 0.05;
        final anchor = DateTime(
          widget.today.year,
          widget.today.month,
          widget.today.day,
        );
        final listAnchor = switch (widget.view) {
          _HistoryView.week => _weekStart(anchor),
          _HistoryView.last3 => _addDays(anchor, -2),
          _ => anchor,
        };
        final monthView = widget.view == _HistoryView.month;
        final header = _titleRow(context) + _weekdayRow(context);
        final weekRow = monthView ? (height - header) / 5 : 0.0;
        _extent = switch (widget.view) {
          _HistoryView.week => (height - weekGap) / 7,
          _HistoryView.last3 => height / 3,
          _ => height,
        };
        _weekRow = monthView ? (weekRow < 1 ? 1 : weekRow) : _extent;
        _snap
          ..box = monthView ? _weekRow : _extent
          ..weekGap = _showsMonth ? weekGap : 0
          ..header = monthView ? header : 0
          ..byWeek = monthView
          ..anchorYear = anchor.year
          ..anchorMonth = anchor.month
          ..anchorWeekday = listAnchor.weekday;
        final today = widget.today;
        return CustomScrollView(
          controller: _controller,
          physics: _physics,
          center: _nowKey,
          slivers: [
            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                return _period(today, -(index + 1));
              }, childCount: _past),
            ),
            SliverList(
              key: _nowKey,
              delegate: SliverChildBuilderDelegate((context, index) {
                return _period(today, index);
              }, childCount: _future),
            ),
          ],
        );
      },
    );
  }

  int get _page => switch (widget.view) {
    _HistoryView.week => 16 * 7,
    _HistoryView.last3 => 30,
    _ => _monthPage,
  };

  Widget _period(DateTime today, int offset) {
    final anchor = DateTime(today.year, today.month, today.day);
    final shared = (byDay: widget.byDay, onDay: widget.onDay, today: today);
    final weekDay = _addDays(_weekStart(anchor), offset);
    final recentDay = _addDays(anchor, offset - 2);
    return switch (widget.view) {
      _HistoryView.week => _DayBand(
        day: weekDay,
        today: shared.today,
        box: _extent,
        gapAfter: weekDay.weekday == DateTime.saturday ? _snap.weekGap : 0,
        label: _bandLabel(weekDay),
        showMonth: offset == _topDelta,
        markBase: _bandMarkBase,
        byDay: shared.byDay,
        onDay: shared.onDay,
      ),
      _HistoryView.last3 => _DayBand(
        day: recentDay,
        today: shared.today,
        box: _extent,
        gapAfter: recentDay.weekday == DateTime.saturday ? _snap.weekGap : 0,
        label: _fullDay(recentDay),
        showMonth: offset == _topDelta,
        markBase: _bandMarkBase,
        byDay: shared.byDay,
        onDay: shared.onDay,
      ),
      _ => _MonthGrid(
        month: DateTime(today.year, today.month + offset),
        today: today,
        weekRow: _weekRow,
        titleHeight: _titleRow(context),
        weekdayHeight: _weekdayRow(context),
        byDay: shared.byDay,
        onDay: shared.onDay,
      ),
    };
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.today,
    required this.weekRow,
    required this.titleHeight,
    required this.weekdayHeight,
    required this.byDay,
    required this.onDay,
  });

  final DateTime month;
  final DateTime today;
  final double weekRow;
  final double titleHeight;
  final double weekdayHeight;
  final Map<String, List<Completion>> byDay;
  final void Function(DateTime day, List<Completion> rows) onDay;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    final start = _weekStart(DateTime(month.year, month.month, 1));
    final weeks = weeksInMonth(month);
    final monthKey = '${month.year}-${month.month.toString().padLeft(2, '0')}';
    Widget dayCell(DateTime date) {
      return _DayCell(
        day: date,
        today: today,
        inSpan: date.year == month.year && date.month == month.month,
        rowsFor: byDay,
        onDay: onDay,
      );
    }

    return SizedBox(
      key: ValueKey('history-month-$monthKey'),
      height: titleHeight + weekdayHeight + weeks * weekRow,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(_sidePad, 0, _sidePad, 0),
        child: Column(
          children: [
            SizedBox(
              height: titleHeight,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${_monthNames[month.month - 1]} ${month.year}',
                  style: TextStyle(
                    color: ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            SizedBox(
              height: weekdayHeight,
              child: Row(
                children: [
                  for (final label in _weekdays)
                    Expanded(
                      child: Center(
                        child: Text(
                          label,
                          style: TextStyle(
                            color: ink.withValues(alpha: 0.55),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            for (var week = 0; week < weeks; week++)
              SizedBox(
                height: weekRow,
                child: Row(
                  children: [
                    for (var column = 0; column < 7; column++)
                      Expanded(
                        child: dayCell(_addDays(start, week * 7 + column)),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DayBand extends StatelessWidget {
  const _DayBand({
    required this.day,
    required this.today,
    required this.box,
    required this.gapAfter,
    required this.label,
    required this.showMonth,
    required this.markBase,
    required this.byDay,
    required this.onDay,
  });

  final DateTime day;
  final DateTime today;
  final double box;
  final double gapAfter;
  final String label;
  final bool showMonth;
  final double markBase;
  final Map<String, List<Completion>> byDay;
  final void Function(DateTime day, List<Completion> rows) onDay;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    return SizedBox(
      height: box + gapAfter,
      width: double.infinity,
      child: Column(
        children: [
          SizedBox(
            height: box,
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(_sidePad, 3, _sidePad, 3),
              child: _RoundedDay(
                day: day,
                today: today,
                label: label,
                showMonth: showMonth,
                markBase: markBase,
                rowsFor: byDay,
                model: model,
                onDay: onDay,
              ),
            ),
          ),
          if (gapAfter > 0)
            SizedBox(
              height: gapAfter,
              width: double.infinity,
              child: Align(
                alignment: Alignment.center,
                child: Container(
                  key: ValueKey('history-week-break-${sessionKeyFor(day)}'),
                  height: gapAfter < _weekRule ? gapAfter : _weekRule,
                  width: double.infinity,
                  color: context.mending.ink.withValues(alpha: 0.45),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RoundedDay extends StatelessWidget {
  const _RoundedDay({
    required this.day,
    required this.today,
    required this.label,
    required this.showMonth,
    required this.markBase,
    required this.rowsFor,
    required this.model,
    required this.onDay,
  });

  final DateTime day;
  final DateTime today;
  final String label;
  final bool showMonth;
  final double markBase;
  final Map<String, List<Completion>> rowsFor;
  final AppModel model;
  final void Function(DateTime day, List<Completion> rows) onDay;

  @override
  Widget build(BuildContext context) {
    final logged = rowsFor[sessionKeyFor(day)] ?? const <Completion>[];
    final marks = _onePerExercise(logged);
    final ink = context.mending.ink;
    final current = _sameDay(day, today);
    return SizedBox.expand(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('history-day-${sessionKeyFor(day)}'),
          borderRadius: BorderRadius.circular(16),
          onTap: logged.isEmpty ? null : () => onDay(day, logged),
          child: Ink(
            decoration: BoxDecoration(
              color: current ? mendingBlue.withValues(alpha: 0.12) : null,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: current ? mendingBlue : ink.withValues(alpha: 0.22),
                width: current ? 2 : 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showMonth)
                    Text(
                      _monthNames[day.month - 1],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ink,
                        fontSize: 13,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Expanded(
                    child: marks.isEmpty
                        ? const SizedBox.shrink()
                        : _MarkRow(
                            rows: marks,
                            markBase: markBase,
                            areaFor: (row) => _markArea(model, row),
                            visualFor: (row) =>
                                model.catalog.visualFor(row.movementId),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.today,
    required this.inSpan,
    required this.rowsFor,
    required this.onDay,
  });

  final DateTime day;
  final DateTime today;
  final bool inSpan;
  final Map<String, List<Completion>> rowsFor;
  final void Function(DateTime day, List<Completion> rows) onDay;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final logged = inSpan
        ? (rowsFor[sessionKeyFor(day)] ?? const <Completion>[])
        : const <Completion>[];
    final marks = _onePerExercise(logged);
    final ink = context.mending.ink;
    final current = inSpan && _sameDay(day, today);
    final body = Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Column(
        children: [
          Text(
            '${day.day}',
            style: TextStyle(
              color: current
                  ? mendingBlue
                  : inSpan
                  ? ink
                  : ink.withValues(alpha: 0.28),
              fontSize: 18,
              fontWeight: current ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
          if (inSpan)
            Expanded(
              child: marks.isEmpty
                  ? const SizedBox.shrink()
                  : _MarkRow(
                      rows: marks,
                      markBase: _monthMarkBase,
                      centered: true,
                      areaFor: (row) => _markArea(model, row),
                      visualFor: (row) =>
                          model.catalog.visualFor(row.movementId),
                    ),
            ),
        ],
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: current ? mendingBlue.withValues(alpha: 0.12) : null,
        border: Border.all(
          color: current ? mendingBlue : ink.withValues(alpha: 0.08),
          width: current ? 1.5 : 1,
        ),
      ),
      child: inSpan
          ? InkWell(
              key: ValueKey('history-day-${sessionKeyFor(day)}'),
              onTap: logged.isEmpty ? null : () => onDay(day, logged),
              child: body,
            )
          : body,
    );
  }
}

class _MarkRow extends StatelessWidget {
  const _MarkRow({
    required this.rows,
    required this.markBase,
    required this.areaFor,
    required this.visualFor,
    this.centered = false,
  });

  final List<Completion> rows;
  final double markBase;
  final BodyArea? Function(Completion row) areaFor;
  final MovementVisual Function(Completion row) visualFor;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 2.0;
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final count = rows.length;
        if (count == 0 || width < 2 || height < 2) {
          return const SizedBox.shrink();
        }
        final side = _markSide(width, height, count, gap, markBase);
        final cols = _markCols(width, side, gap);
        final rowCount = (count + cols - 1) ~/ cols;
        return Align(
          alignment: centered ? Alignment.topCenter : Alignment.topLeft,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: centered
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: [
              for (var row = 0; row < rowCount; row++) ...[
                if (row > 0) const SizedBox(height: gap),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (
                      var column = 0;
                      column < cols && row * cols + column < count;
                      column++
                    ) ...[
                      if (column > 0) const SizedBox(width: gap),
                      _markAt(row * cols + column, side),
                    ],
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _markAt(int index, double side) {
    if (index >= rows.length) return SizedBox.square(dimension: side);
    final row = rows[index];
    return HistoryMark(
      key: ValueKey('history-mark-${row.id}'),
      area: areaFor(row),
      visual: visualFor(row),
      size: side,
    );
  }
}

/// The first log of each exercise, in the order they were done.
List<Completion> _onePerExercise(List<Completion> rows) {
  final seen = <String>{};
  return [
    for (final row in rows)
      if (seen.add(row.movementId)) row,
  ];
}

class HistoryMark extends StatelessWidget {
  const HistoryMark({
    super.key,
    required this.area,
    required this.size,
    this.visual,
  });

  final BodyArea? area;
  final double size;
  final MovementVisual? visual;

  @override
  Widget build(BuildContext context) {
    final icon = area == null
        ? null
        : Padding(
            padding: EdgeInsets.all(size * 0.12),
            child: BodyAreaIcon(area: area!, size: size * 0.76),
          );
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          shape: BoxShape.circle,
          border: Border.all(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.2),
          ),
        ),
        child: _still(icon) ?? icon,
      ),
    );
  }

  /// A photo on the device wins over the bundled still. No still means the
  /// body-part icon stays.
  Widget? _still(Widget? fallback) {
    final picture = visual;
    if (picture == null) return null;
    final local = picture.localThumbnail;
    final thumbnail = picture.thumbnail;
    if (local == null && thumbnail == null) return null;
    final backup = fallback ?? const SizedBox.shrink();
    return ClipOval(
      child: local != null
          ? buildLocalStill(local, backup)
          : Image.asset(
              assetFor(thumbnail!),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => backup,
            ),
    );
  }
}

/// Sunday on or before [day]. Weeks start on Sunday.
DateTime _weekStart(DateTime day) {
  final date = DateTime(day.year, day.month, day.day);
  return _addDays(date, -(date.weekday % 7));
}

/// A calendar day, so a daylight-saving change does not repeat or skip a date.
DateTime _addDays(DateTime day, int days) {
  return DateTime(day.year, day.month, day.day + days);
}

String _bandLabel(DateTime day) {
  final name = _weekdayNames[day.weekday % 7];
  return '${name.substring(0, 3)} ${_dayTitle(day)}';
}

bool _sameDay(DateTime day, DateTime today) {
  return day.year == today.year &&
      day.month == today.month &&
      day.day == today.day;
}

int _markCols(double width, double side, double gap) {
  final cols = ((width + gap) / (side + gap)).floor();
  return cols < 1 ? 1 : cols;
}

bool _marksFit(
  double side,
  double width,
  double height,
  int count,
  double gap,
) {
  if (side > width + 0.1) return false;
  final cols = _markCols(width, side, gap);
  final rowCount = (count + cols - 1) ~/ cols;
  final usedH = rowCount * side + gap * (rowCount - 1);
  return usedH <= height;
}

/// Base size when the cell has room. Shrink only when that many marks do not fit.
double _markSide(
  double width,
  double height,
  int count,
  double gap,
  double base,
) {
  final room = height - 1;
  if (room < 1) return 1;
  if (_marksFit(base, width, room, count, gap)) return base;
  var lo = 1.0;
  var hi = base;
  for (var i = 0; i < 12; i++) {
    final mid = (lo + hi) / 2;
    if (_marksFit(mid, width, room, count, gap)) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return lo;
}

String _dayTitle(DateTime day) {
  return '${_shortMonths[day.month - 1]} ${day.day}';
}

String _clock(int hour, int minute) {
  final h = hour.toString().padLeft(2, '0');
  final m = minute.toString().padLeft(2, '0');
  return '$h:$m';
}

String _movementName(AppModel model, String movementId) {
  return model.catalog.find(movementId)?.name ?? movementId;
}

BodyArea? _markArea(AppModel model, Completion row) {
  final movement = model.catalog.find(row.movementId);
  if (movement == null) return null;
  return effectiveArea(movement, model.findExercise(row.movementId));
}

const _weekdayNames = [
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
];

String _fullDay(DateTime day) {
  return '${_weekdayNames[day.weekday % 7]}, ${_dayTitle(day)}';
}

Map<String, List<Completion>> _byDay(List<Completion> rows, String user) {
  final map = <String, List<Completion>>{};
  for (final row in rows) {
    if (row.user != user) continue;
    (map[sessionKeyFor(row.completedAt)] ??= []).add(row);
  }
  for (final list in map.values) {
    list.sort((a, b) => a.completedAt.compareTo(b.completedAt));
  }
  return map;
}
