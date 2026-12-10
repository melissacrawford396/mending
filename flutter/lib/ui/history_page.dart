import 'package:flutter/material.dart';

import '../domain/body_area.dart';
import '../domain/completion.dart';
import '../domain/effective.dart';
import '../domain/my_exercise.dart';
import '../domain/review_prompt.dart';
import '../state/app_model.dart';
import '../state/mending_scope.dart';
import 'body_area_icon.dart';
import 'history_editor.dart';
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
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

enum _HistoryView { month, week, last3, day }

const _viewLabels = {
  _HistoryView.month: 'Month',
  _HistoryView.week: 'Week',
  _HistoryView.last3: 'Last 3 days',
  _HistoryView.day: 'Day',
};

class _HistoryPageState extends State<HistoryPage> {
  var _view = _HistoryView.month;
  final _scroll = ScrollController();
  var _showToday = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onCalendarScroll);
  }

  @override
  void dispose() {
    _scroll.removeListener(_onCalendarScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _onCalendarScroll() {
    if (!_scroll.hasClients) return;
    final away = _scroll.offset.abs() > 24;
    if (away == _showToday) return;
    setState(() => _showToday = away);
  }

  Future<void> _pickView() async {
    final choice = await showModalBottomSheet<_HistoryView>(
      context: context,
      showDragHandle: true,
      backgroundColor: mendingPaper,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final view in _HistoryView.values)
                _choiceTile(
                  key: Key('history-view-${view.name}'),
                  title: _viewLabels[view]!,
                  selected: _view == view,
                  onTap: () => Navigator.of(context).pop(view),
                ),
            ],
          ),
        );
      },
    );
    if (choice == null || !mounted) return;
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
    final byDay = _byDay(model.completions);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
          child: Row(
            children: [
              TextButton.icon(
                key: const Key('history-mode'),
                onPressed: _pickView,
                icon: const Icon(Icons.arrow_drop_down),
                label: Text(_viewLabels[_view]!),
              ),
              if (_view != _HistoryView.last3 && _showToday)
                OutlinedButton(
                  key: const Key('history-today'),
                  onPressed: () {
                    _scroll.animateTo(
                      0,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: mendingInk,
                    side: BorderSide(color: mendingInk.withValues(alpha: 0.45)),
                    shape: const StadiumBorder(),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Today'),
                ),
            ],
          ),
        ),
        Expanded(
          child: _view == _HistoryView.last3
              ? _LastThreeDays(
                  today: model.now(),
                  byDay: byDay,
                  onDay: _openDay,
                )
              : _HistoryCalendar(
                  key: ValueKey(_view),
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

Widget _choiceTile({
  required Key key,
  required String title,
  required bool selected,
  required VoidCallback onTap,
}) {
  return ListTile(
    key: key,
    title: Text(title),
    trailing: selected ? const Icon(Icons.check, color: mendingBlue) : null,
    onTap: onTap,
  );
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
  final _undo = <List<Completion>>[];
  final _redo = <List<Completion>>[];

  String get _dayKey => sessionKeyFor(widget.day);

  List<Completion> _rows(AppModel model) {
    return _byDay(model.completions)[_dayKey] ?? const <Completion>[];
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

  void _toggle(String id) {
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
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
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
              child: Text(
                'No exercises this day.',
                style: TextStyle(color: ink, fontSize: 16),
              ),
            )
          else
            for (final row in rows) ...[
              _DayCard(
                row: row,
                checked: _selected.contains(row.id),
                onChecked: () => _toggle(row.id),
                onOpen: () => showHistoryEditor(context, row),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.row,
    required this.checked,
    required this.onChecked,
    required this.onOpen,
  });

  final Completion row;
  final bool checked;
  final VoidCallback onChecked;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final ink = context.mending.ink;
    final local = row.completedAt.toLocal();
    final movement = model.catalog.find(row.movementId);
    return Material(
      color: context.mending.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: ink.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Checkbox(
            key: Key('history-select-${row.id}'),
            value: checked,
            onChanged: (_) => onChecked(),
          ),
          Expanded(
            child: InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 10, 12, 10),
                child: Row(
                  children: [
                    HistoryMark(area: _markArea(model, row), size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _movementName(model, row.movementId),
                            style: TextStyle(
                              color: ink,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            _clock(local.hour, local.minute),
                            style: TextStyle(color: ink, fontSize: 16),
                          ),
                          Text(
                            setsRepsLabel(
                              row.setReps,
                              seconds: movement == null
                                  ? false
                                  : effectiveTimed(
                                      movement,
                                      model.findExercise(row.movementId),
                                    ),
                            ),
                            style: TextStyle(
                              color: ink.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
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

/// A finger move and a fling both cover less ground than the default.
class _SlowCalendarPhysics extends BouncingScrollPhysics {
  const _SlowCalendarPhysics({super.parent});

  static const _dragScale = 0.6;
  static const _flingScale = 0.35;

  @override
  _SlowCalendarPhysics applyTo(ScrollPhysics? ancestor) {
    return _SlowCalendarPhysics(parent: buildParent(ancestor));
  }

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    return super.applyPhysicsToUserOffset(position, offset * _dragScale);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    return super.createBallisticSimulation(position, velocity * _flingScale);
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    return parent?.applyBoundaryConditions(position, value) ?? 0.0;
  }
}

const _sidePad = 12.0;
const _monthGap = 12.0;
const _markBase = 16.0;

double _titleRow(BuildContext context) {
  return MediaQuery.textScalerOf(context).scale(20) + 16;
}

double _weekdayRow(BuildContext context) {
  return MediaQuery.textScalerOf(context).scale(13) + 10;
}

/// Six square weeks, sized from the width inside the side padding, plus the
/// gap before the next month.
double _monthExtent(double width, double titleHeight, double weekdayHeight) {
  final cell = (width - _sidePad * 2) / 7;
  return titleHeight + weekdayHeight + 6 * cell + _monthGap;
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
    _HistoryView.week => 26,
    _HistoryView.day => 45,
    _ => _pastMonths,
  };
  late var _future = switch (widget.view) {
    _HistoryView.week => 8,
    _HistoryView.day => 14,
    _ => _futureMonths,
  };
  var _extent = 0.0;
  var _ready = false;
  var _growing = false;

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

  void _onScroll() {
    if (!_ready || _growing || _extent == 0 || !_controller.hasClients) return;
    final position = _controller.position;
    final edge = _extent * 2;
    if (position.pixels - position.minScrollExtent < edge) {
      _growing = true;
      setState(() => _past += _page);
      WidgetsBinding.instance.addPostFrameCallback((_) => _growing = false);
    } else if (position.maxScrollExtent - position.pixels < edge) {
      _growing = true;
      setState(() => _future += _page);
      WidgetsBinding.instance.addPostFrameCallback((_) => _growing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        if (width < 7 || height < 7) return const SizedBox.shrink();
        final titleHeight = _titleRow(context);
        final weekdayHeight = _weekdayRow(context);
        _extent = widget.view == _HistoryView.month
            ? _monthExtent(width, titleHeight, weekdayHeight)
            : height;
        final today = widget.today;
        return CustomScrollView(
          controller: _controller,
          physics: const _SlowCalendarPhysics(),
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
    _HistoryView.week => 16,
    _HistoryView.day => 30,
    _ => _monthPage,
  };

  Widget _period(DateTime today, int offset) {
    final shared = (extent: _extent, byDay: widget.byDay, onDay: widget.onDay);
    return switch (widget.view) {
      _HistoryView.week => _WeekGrid(
        weekStart: _weekStart(today).add(Duration(days: 7 * offset)),
        extent: shared.extent,
        byDay: shared.byDay,
        onDay: shared.onDay,
      ),
      _HistoryView.day => _OneDay(
        day: DateTime(
          today.year,
          today.month,
          today.day,
        ).add(Duration(days: offset)),
        extent: shared.extent,
        byDay: shared.byDay,
        onDay: shared.onDay,
      ),
      _ => _MonthGrid(
        month: DateTime(today.year, today.month + offset),
        extent: shared.extent,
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
    required this.extent,
    required this.titleHeight,
    required this.weekdayHeight,
    required this.byDay,
    required this.onDay,
  });

  final DateTime month;
  final double extent;
  final double titleHeight;
  final double weekdayHeight;
  final Map<String, List<Completion>> byDay;
  final void Function(DateTime day, List<Completion> rows) onDay;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final first = DateTime(month.year, month.month, 1);
    final start = _weekStart(first);
    final cell = (extent - titleHeight - weekdayHeight - _monthGap) / 6;
    return SizedBox(
      height: extent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(_sidePad, 0, _sidePad, _monthGap),
        child: Column(
          children: [
            SizedBox(
              height: titleHeight,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${_monthNames[month.month - 1]} ${month.year}',
                  style: const TextStyle(
                    color: mendingInk,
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
                    SizedBox(
                      width: cell,
                      child: Center(
                        child: Text(
                          label,
                          style: TextStyle(
                            color: mendingInk.withValues(alpha: 0.55),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            for (var week = 0; week < 6; week++)
              SizedBox(
                height: cell,
                child: Row(
                  children: [
                    for (var day = 0; day < 7; day++)
                      SizedBox(
                        width: cell,
                        height: cell,
                        child: _DayCell(
                          day: start.add(Duration(days: week * 7 + day)),
                          inSpan:
                              start.add(Duration(days: week * 7 + day)).month ==
                              month.month,
                          rowsFor: byDay,
                          model: model,
                          onDay: onDay,
                        ),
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

class _WeekGrid extends StatelessWidget {
  const _WeekGrid({
    required this.weekStart,
    required this.extent,
    required this.byDay,
    required this.onDay,
  });

  final DateTime weekStart;
  final double extent;
  final Map<String, List<Completion>> byDay;
  final void Function(DateTime day, List<Completion> rows) onDay;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    return SizedBox(
      height: extent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(_sidePad, 4, _sidePad, 4),
        child: Column(
          children: [
            for (var index = 0; index < 7; index++) ...[
              if (index > 0) const SizedBox(height: 6),
              Expanded(
                child: _RoundedDay(
                  day: weekStart.add(Duration(days: index)),
                  label: _bandLabel(weekStart.add(Duration(days: index))),
                  rowsFor: byDay,
                  model: model,
                  onDay: onDay,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OneDay extends StatelessWidget {
  const _OneDay({
    required this.day,
    required this.extent,
    required this.byDay,
    required this.onDay,
  });

  final DateTime day;
  final double extent;
  final Map<String, List<Completion>> byDay;
  final void Function(DateTime day, List<Completion> rows) onDay;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    return SizedBox(
      height: extent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(_sidePad, 4, _sidePad, 4),
        child: _RoundedDay(
          day: day,
          label: _fullDay(day),
          rowsFor: byDay,
          model: model,
          onDay: onDay,
        ),
      ),
    );
  }
}

class _LastThreeDays extends StatelessWidget {
  const _LastThreeDays({
    required this.today,
    required this.byDay,
    required this.onDay,
  });

  final DateTime today;
  final Map<String, List<Completion>> byDay;
  final void Function(DateTime day, List<Completion> rows) onDay;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final start = DateTime(today.year, today.month, today.day);
    return Padding(
      padding: const EdgeInsets.fromLTRB(_sidePad, 4, _sidePad, 4),
      child: Column(
        children: [
          for (final offset in const [2, 1, 0]) ...[
            if (offset != 2) const SizedBox(height: 6),
            Expanded(
              child: _RoundedDay(
                day: start.subtract(Duration(days: offset)),
                label: _fullDay(start.subtract(Duration(days: offset))),
                rowsFor: byDay,
                model: model,
                onDay: onDay,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RoundedDay extends StatelessWidget {
  const _RoundedDay({
    required this.day,
    required this.label,
    required this.rowsFor,
    required this.model,
    required this.onDay,
  });

  final DateTime day;
  final String label;
  final Map<String, List<Completion>> rowsFor;
  final AppModel model;
  final void Function(DateTime day, List<Completion> rows) onDay;

  @override
  Widget build(BuildContext context) {
    final rows = rowsFor[sessionKeyFor(day)] ?? const <Completion>[];
    final ink = context.mending.ink;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('history-day-${sessionKeyFor(day)}'),
        borderRadius: BorderRadius.circular(16),
        onTap: rows.isEmpty ? null : () => onDay(day, rows),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ink.withValues(alpha: 0.22)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                if (rows.isNotEmpty)
                  Expanded(
                    child: _MarkRow(
                      rows: rows,
                      areaFor: (row) => _markArea(model, row),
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

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.inSpan,
    required this.rowsFor,
    required this.model,
    required this.onDay,
  });

  final DateTime day;
  final bool inSpan;
  final Map<String, List<Completion>> rowsFor;
  final AppModel model;
  final void Function(DateTime day, List<Completion> rows) onDay;

  @override
  Widget build(BuildContext context) {
    final rows = inSpan
        ? (rowsFor[sessionKeyFor(day)] ?? const <Completion>[])
        : const <Completion>[];
    final body = Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Column(
        children: [
          Text(
            '${day.day}',
            style: TextStyle(
              color: inSpan ? mendingInk : mendingInk.withValues(alpha: 0.28),
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (inSpan)
            Expanded(
              child: rows.isEmpty
                  ? const SizedBox.shrink()
                  : _MarkRow(
                      rows: rows,
                      areaFor: (row) => _markArea(model, row),
                    ),
            ),
        ],
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: mendingInk.withValues(alpha: 0.08)),
      ),
      child: inSpan
          ? InkWell(
              key: ValueKey('history-day-${sessionKeyFor(day)}'),
              onTap: rows.isEmpty ? null : () => onDay(day, rows),
              child: body,
            )
          : body,
    );
  }
}

class _MarkRow extends StatelessWidget {
  const _MarkRow({required this.rows, required this.areaFor});

  final List<Completion> rows;
  final BodyArea? Function(Completion row) areaFor;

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
        final side = _markSide(width, height, count, gap);
        final cols = _markCols(width, side, gap);
        final rowCount = (count + cols - 1) ~/ cols;
        return Align(
          alignment: Alignment.topLeft,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
      size: side,
    );
  }
}

class HistoryMark extends StatelessWidget {
  const HistoryMark({super.key, required this.area, required this.size});

  final BodyArea? area;
  final double size;

  @override
  Widget build(BuildContext context) {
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
        child: area == null
            ? null
            : Padding(
                padding: EdgeInsets.all(size * 0.12),
                child: BodyAreaIcon(area: area!, size: size * 0.76),
              ),
      ),
    );
  }
}

/// Sunday on or before [day]. Weeks start on Sunday.
DateTime _weekStart(DateTime day) {
  final date = DateTime(day.year, day.month, day.day);
  return date.subtract(Duration(days: date.weekday % 7));
}

String _bandLabel(DateTime day) {
  final name = _weekdayNames[day.weekday % 7];
  return '${name.substring(0, 3)} ${day.day}';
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
  return usedH <= height + 0.5;
}

/// Base size when the cell has room. Shrink only when that many marks do not fit.
double _markSide(double width, double height, int count, double gap) {
  if (_marksFit(_markBase, width, height, count, gap)) return _markBase;
  var lo = 1.0;
  var hi = _markBase;
  for (var i = 0; i < 12; i++) {
    final mid = (lo + hi) / 2;
    if (_marksFit(mid, width, height, count, gap)) {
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

Map<String, List<Completion>> _byDay(List<Completion> rows) {
  final map = <String, List<Completion>>{};
  for (final row in rows) {
    if (row.user != currentUser) continue;
    (map[sessionKeyFor(row.completedAt)] ??= []).add(row);
  }
  for (final list in map.values) {
    list.sort((a, b) => a.completedAt.compareTo(b.completedAt));
  }
  return map;
}
