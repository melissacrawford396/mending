import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/effective.dart';
import '../domain/readiness.dart';
import '../domain/routine.dart';
import '../state/mending_scope.dart';
import 'app_menu.dart';
import 'history_page.dart';
import 'pick_exercise_page.dart';
import 'review_page.dart';
import 'routine_edit_page.dart';
import 'routine_row.dart';
import 'session_page.dart';
import 'theme.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  var index = 0;
  var askedReview = false;
  var _askingLeave = false;
  final _navKeys = List.generate(3, (_) => GlobalKey<NavigatorState>());
  final _exerciseRewind = ValueNotifier<int>(0);
  final _hideBar = [false, false, false];
  final _depth = [0, 0, 0];
  late final List<_TabObserver> _observers = [
    _TabObserver(() => _onStack(0)),
    _TabObserver(() => _onStack(1)),
    _TabObserver(() => _onStack(2)),
  ];
  late final List<List<NavigatorObserver>> _observerLists = [
    [_observers[0]],
    [_observers[1]],
    [_observers[2]],
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || askedReview) return;
      askedReview = true;
      final pending = MendingScope.of(context).pendingReview();
      if (pending == null) return;
      _navKeys[0].currentState?.push(
        MaterialPageRoute<void>(builder: (_) => ReviewPage(pending: pending)),
      );
    });
  }

  @override
  void dispose() {
    _exerciseRewind.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MendingScope.of(context).justCompletedId != null) index = 0;
  }

  void _onStack(int tab) {
    final observer = _observers[tab];
    final name = observer.top?.settings.name;
    final hide = name == sessionRouteName;
    final depth = observer.depth;
    if (_hideBar[tab] == hide && _depth[tab] == depth) return;
    _hideBar[tab] = hide;
    _depth[tab] = depth;
    // The first routes report during the opening build. A setState then
    // paints the red error screen, so the shell rebuilds on the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  bool _innerCanPop(int tab) => _navKeys[tab].currentState?.canPop() ?? false;

  Future<void> _leaveOrPop() async {
    if (_askingLeave) return;
    if (_innerCanPop(index)) {
      _navKeys[index].currentState?.maybePop();
      return;
    }
    _askingLeave = true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: const Text('Leave Mending?'),
        actions: [
          TextButton(
            key: const Key('stay-in-app'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Stay'),
          ),
          TextButton(
            key: const Key('leave-app'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    _askingLeave = false;
    if (leave == true && mounted) await SystemNavigator.pop();
  }

  Widget _tab(int tab, Widget body) {
    return Navigator(
      key: _navKeys[tab],
      observers: _observerLists[tab],
      onGenerateRoute: (settings) {
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => _TabPage(body: body),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        unawaited(_leaveOrPop());
      },
      child: Scaffold(
        body: IndexedStack(
          index: index,
          children: [
            for (var tab = 0; tab < 3; tab++)
              Offstage(
                offstage: index != tab,
                child: _tab(tab, switch (tab) {
                  0 => const HomeList(),
                  1 => PickExercisePage(
                    picking: false,
                    rewind: _exerciseRewind,
                  ),
                  _ => const HistoryPage(),
                }),
              ),
          ],
        ),
        bottomNavigationBar: _hideBar[index]
            ? null
            : NavigationBar(
                selectedIndex: index,
                onDestinationSelected: (value) {
                  final exercisesDeep =
                      _navKeys[1].currentState?.canPop() ?? false;
                  for (final key in _navKeys) {
                    key.currentState?.popUntil((route) => route.isFirst);
                  }
                  if ((index == 1 && value != 1) || exercisesDeep) {
                    _exerciseRewind.value++;
                  }
                  setState(() => index = value);
                  if (value == 2) {
                    unawaited(MendingScope.of(context).purgeDeleted());
                  }
                },
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'Home',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.accessibility_new_outlined),
                    selectedIcon: Icon(Icons.accessibility_new_rounded),
                    label: 'Exercises',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.calendar_month_outlined),
                    selectedIcon: Icon(Icons.calendar_month),
                    label: 'History',
                  ),
                ],
              ),
      ),
    );
  }
}

class _TabPage extends StatelessWidget {
  const _TabPage({required this.body});

  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mending'),
        actions: const [AppMenuButton()],
      ),
      body: body,
    );
  }
}

/// Tracks the top route so the shell can hide the tab bar during a session.
class _TabObserver extends NavigatorObserver {
  _TabObserver(this.onChanged);

  final VoidCallback onChanged;
  final _stack = <Route<dynamic>>[];

  Route<dynamic>? get top => _stack.isEmpty ? null : _stack.last;

  int get depth => _stack.length;

  void _changed() => onChanged();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route);
    _changed();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _changed();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _changed();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) {
      final at = _stack.indexOf(oldRoute);
      if (at >= 0 && newRoute != null) {
        _stack[at] = newRoute;
      } else {
        _stack.remove(oldRoute);
        if (newRoute != null) _stack.add(newRoute);
      }
    } else if (newRoute != null) {
      _stack.add(newRoute);
    }
    _changed();
  }
}

class HomeList extends StatefulWidget {
  const HomeList({super.key});

  @override
  State<HomeList> createState() => _HomeListState();
}

enum _Arrival { grey, notice, leaving, arriving }

class _HomeListState extends State<HomeList> {
  String? _arrivingId;
  var _notice = false;
  var _moved = false;
  final _arrivalTimers = <Timer>[];
  final _arrivingKey = GlobalKey();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final model = MendingScope.of(context);
    final id = model.justCompletedId;
    if (id == null || id == _arrivingId || model.findRoutine(id) == null) {
      return;
    }
    _startArrival(id);
  }

  void _startArrival(String id) {
    for (final timer in _arrivalTimers) {
      timer.cancel();
    }
    _arrivalTimers
      ..clear()
      ..add(
        Timer(const Duration(milliseconds: 800), () {
          if (!mounted) return;
          setState(() => _notice = true);
        }),
      )
      ..add(
        Timer(const Duration(milliseconds: 2800), () {
          if (!mounted) return;
          setState(() => _moved = true);
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _revealArriving(const Duration(milliseconds: 1100)),
          );
        }),
      )
      ..add(
        Timer(const Duration(milliseconds: 4200), () {
          if (!mounted) return;
          setState(() => _arrivingId = null);
          MendingScope.of(context).clearJustCompleted();
        }),
      );
    _arrivingId = id;
    _notice = false;
    _moved = false;
  }

  void _revealArriving(Duration duration) {
    final target = _arrivingKey.currentContext;
    if (!mounted || target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: duration,
      curve: Curves.easeOutCubic,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  @override
  void dispose() {
    for (final timer in _arrivalTimers) {
      timer.cancel();
    }
    super.dispose();
  }

  void _open(Routine routine) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RoutineEditPage(routineId: routine.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final ink = context.mending.ink;
    final ready = <_RoutineSpot>[];
    final waiting = <_RoutineSpot>[];
    final warmups = <_RoutineSpot>[];
    final cooldowns = <_RoutineSpot>[];
    for (final routine in model.routines) {
      final status = exerciseStatus(
        now: model.now(),
        completedTimes: routine.playedAt,
        cooldown: Frequency(
          days: routine.frequencyPerDay > 1 ? 1 : routine.frequencyDays,
          perDay: routine.frequencyPerDay,
        ),
      );
      final spot = _RoutineSpot(routine: routine, status: status);
      switch (routine.kind) {
        case RoutineKind.main:
          if (status.ready) {
            ready.add(spot);
          } else {
            waiting.add(spot);
          }
        case RoutineKind.warmup:
          warmups.add(spot);
        case RoutineKind.cooldown:
          cooldowns.add(spot);
      }
    }
    waiting.sort(_byLastPlay);
    final warmupSpots = _readyFirst(warmups);
    final cooldownSpots = _readyFirst(cooldowns);
    final arrivingIndex = waiting.indexWhere(
      (spot) => spot.routine.id == _arrivingId,
    );
    if (arrivingIndex >= 0) {
      final spot = waiting[arrivingIndex];
      if (_moved) {
        ready.add(spot.withArrival(_Arrival.leaving));
        waiting[arrivingIndex] = spot.withArrival(_Arrival.arriving);
      } else {
        waiting.removeAt(arrivingIndex);
        ready.add(spot.withArrival(_notice ? _Arrival.notice : _Arrival.grey));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            key: const Key('home-list'),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            children: [
              Text(
                'Routines',
                style: TextStyle(
                  color: ink,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (model.routines.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
                  child: Text(
                    'No routines yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ink.withValues(alpha: 0.7),
                      fontSize: 16,
                    ),
                  ),
                ),
              if (ready.isNotEmpty) ...[
                const _SectionTitle('Main'),
                for (final spot in ready)
                  _AnimatedRoutine(
                    spot: spot,
                    onTap: () => _open(spot.routine),
                  ),
              ],
              if (waiting.isNotEmpty) ...[
                const _SectionTitle('Waiting'),
                for (final spot in waiting)
                  _AnimatedRoutine(
                    key: spot.arrival == _Arrival.arriving
                        ? _arrivingKey
                        : null,
                    spot: spot,
                    onTap: () => _open(spot.routine),
                    checked: true,
                  ),
              ],
              if (warmupSpots.isNotEmpty) ...[
                const _SectionTitle('Warmup'),
                for (final spot in warmupSpots)
                  _AnimatedRoutine(
                    spot: spot,
                    onTap: () => _open(spot.routine),
                    checked: !spot.status.ready,
                  ),
              ],
              if (cooldownSpots.isNotEmpty) ...[
                const _SectionTitle('Cooldown'),
                for (final spot in cooldownSpots)
                  _AnimatedRoutine(
                    spot: spot,
                    onTap: () => _open(spot.routine),
                    checked: !spot.status.ready,
                  ),
              ],
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(8, 4, 16, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: _MakeRoutineButton(),
          ),
        ),
      ],
    );
  }
}

int _byLastPlay(_RoutineSpot a, _RoutineSpot b) {
  return a.routine.playedAt.last.compareTo(b.routine.playedAt.last);
}

List<_RoutineSpot> _readyFirst(List<_RoutineSpot> spots) {
  final ready = [
    for (final spot in spots)
      if (spot.status.ready) spot,
  ];
  final waiting = [
    for (final spot in spots)
      if (!spot.status.ready) spot,
  ]..sort(_byLastPlay);
  return [...ready, ...waiting];
}

class _RoutineSpot {
  const _RoutineSpot({
    required this.routine,
    required this.status,
    this.arrival,
  });

  final Routine routine;
  final ExerciseStatus status;
  final _Arrival? arrival;

  _RoutineSpot withArrival(_Arrival arrival) {
    return _RoutineSpot(routine: routine, status: status, arrival: arrival);
  }
}

class _AnimatedRoutine extends StatelessWidget {
  const _AnimatedRoutine({
    super.key,
    required this.spot,
    required this.onTap,
    this.checked = false,
  });

  final _RoutineSpot spot;
  final VoidCallback onTap;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final id = spot.routine.id;
    final row = _RoutineCard(spot: spot, onTap: onTap, checked: checked);
    switch (spot.arrival) {
      case null:
        return row;
      case _Arrival.grey:
      case _Arrival.notice:
        return _FadedHold(
          key: ValueKey(id),
          message: spot.arrival == _Arrival.notice,
          child: _RoutineCard(
            spot: spot,
            onTap: onTap,
            done: true,
            checked: checked,
          ),
        );
      case _Arrival.leaving:
        return TweenAnimationBuilder<double>(
          key: ValueKey('leaving-$id'),
          tween: Tween(begin: 1, end: 0),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInCubic,
          builder: (context, t, child) => ClipRect(
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: t,
              child: Opacity(opacity: t, child: child),
            ),
          ),
          child: _RoutineCard(
            spot: spot,
            onTap: onTap,
            highlight: 1,
            done: true,
            checked: checked,
          ),
        );
      case _Arrival.arriving:
        return TweenAnimationBuilder<double>(
          key: ValueKey('arriving-$id'),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1200),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => ClipRect(
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: t,
              child: Opacity(
                opacity: t,
                child: _RoutineCard(
                  spot: spot,
                  onTap: onTap,
                  highlight: 1 - t,
                  checked: checked,
                ),
              ),
            ),
          ),
        );
    }
  }
}

class _RoutineCard extends StatelessWidget {
  const _RoutineCard({
    required this.spot,
    required this.onTap,
    this.highlight = 0,
    this.done = false,
    this.checked = false,
  });

  final _RoutineSpot spot;
  final VoidCallback onTap;
  final double highlight;
  final bool done;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final wash = Color.lerp(
      context.mending.surface,
      context.mending.blue.withValues(alpha: 0.28),
      highlight.clamp(0.0, 1.0),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _HomeOutline(
        color: wash,
        child: RoutineRow(
          routine: spot.routine,
          onTap: done ? () {} : onTap,
          checked: checked,
        ),
      ),
    );
  }
}

class _FadedHold extends StatelessWidget {
  const _FadedHold({super.key, required this.message, required this.child});

  final bool message;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(
          opacity: 0.45,
          child: ColorFiltered(
            colorFilter: const ColorFilter.mode(Colors.grey, BlendMode.color),
            child: child,
          ),
        ),
        if (message)
          Material(
            elevation: 8,
            color: context.mending.surface,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                'Move to waiting',
                style: TextStyle(
                  color: context.mending.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
      child: Text(
        text,
        style: TextStyle(
          color: context.mending.ink,
          fontSize: 13,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _MakeRoutineButton extends StatelessWidget {
  const _MakeRoutineButton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: InkWell(
        key: const Key('make-routine'),
        onTap: () async {
          final model = MendingScope.of(context);
          final routine = await model.createRoutine();
          if (!context.mounted) return;
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => RoutineEditPage(routineId: routine.id),
            ),
          );
        },
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: context.mending.blue,
                  shape: BoxShape.circle,
                ),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(
                    Icons.add,
                    color: context.mending.isDark ? mendingInk : Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  'Make new routine',
                  style: TextStyle(
                    color: context.mending.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeOutline extends StatelessWidget {
  const _HomeOutline({required this.child, this.color});

  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color ?? context.mending.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.mending.ink.withValues(alpha: 0.35)),
      ),
      child: child,
    );
  }
}
