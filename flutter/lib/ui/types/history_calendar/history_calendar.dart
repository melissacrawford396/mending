part of 'page.dart';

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

  final HistoryView view;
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
    HistoryView.week => 26 * 7,
    HistoryView.last3 => 90,
    _ => _pastMonths,
  };
  late var _future = switch (widget.view) {
    HistoryView.week => 8 * 7,
    HistoryView.last3 => 30,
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
      widget.view == HistoryView.week || widget.view == HistoryView.last3;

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
          HistoryView.week => _weekStart(anchor),
          HistoryView.last3 => _addDays(anchor, -2),
          _ => anchor,
        };
        final monthView = widget.view == HistoryView.month;
        final header = _titleRow(context) + _weekdayRow(context);
        final weekRow = monthView ? (height - header) / 5 : 0.0;
        _extent = switch (widget.view) {
          HistoryView.week => (height - weekGap) / 7,
          HistoryView.last3 => height / 3,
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
    HistoryView.week => 16 * 7,
    HistoryView.last3 => 30,
    _ => _monthPage,
  };

  Widget _period(DateTime today, int offset) {
    final anchor = DateTime(today.year, today.month, today.day);
    final shared = (byDay: widget.byDay, onDay: widget.onDay, today: today);
    final weekDay = _addDays(_weekStart(anchor), offset);
    final recentDay = _addDays(anchor, offset - 2);
    return switch (widget.view) {
      HistoryView.week => _DayBand(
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
      HistoryView.last3 => _DayBand(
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
                            color: ink.withValues(alpha: paletteAlpha45),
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
                  color: context.mending.ink.withValues(alpha: paletteAlpha45),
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
        color: paletteTransparent,
        child: InkWell(
          key: ValueKey('history-day-${sessionKeyFor(day)}'),
          borderRadius: BorderRadius.circular(16),
          onTap: logged.isEmpty ? null : () => onDay(day, logged),
          child: Ink(
            decoration: BoxDecoration(
              color: current
                  ? mendingBlue.withValues(alpha: paletteWash)
                  : null,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: current
                    ? mendingBlue
                    : ink.withValues(alpha: paletteQuiet),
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
                  : ink.withValues(alpha: paletteQuiet),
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
        color: current ? mendingBlue.withValues(alpha: paletteWash) : null,
        border: Border.all(
          color: current ? mendingBlue : ink.withValues(alpha: paletteWash),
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
            ).colorScheme.onSurface.withValues(alpha: paletteQuiet),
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
    final clip = picture.localRepresentation;
    if (local == null && thumbnail == null && clip == null) return null;
    final backup = fallback ?? const SizedBox.shrink();
    return ClipOval(
      child: local != null
          ? buildLocalStill(local, backup)
          : thumbnail != null
          ? Image.asset(
              assetFor(thumbnail),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => backup,
            )
          : buildVideoFirstFrame(clip!, backup),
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

String _dayTitle(DateTime day) => monthDay(day);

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
