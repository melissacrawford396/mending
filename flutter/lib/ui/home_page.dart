import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../domain/home_list.dart';
import '../domain/readiness.dart';
import '../domain/reminders.dart';
import '../domain/routine.dart';
import '../domain/tab_icon_size.dart';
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
  final _historyVisit = ValueNotifier<int>(0);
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
    _historyVisit.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MendingScope.of(context).justCompletedId != null) index = 0;
    if (MendingScope.of(context).reminderLaunch == reminderLaunchOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _showRoutineList();
      });
    }
  }

  /// Home, with the routine list on top.
  void _showRoutineList() {
    final model = MendingScope.of(context);
    if (model.reminderLaunch != reminderLaunchOpen) return;
    for (final key in _navKeys) {
      key.currentState?.popUntil((route) => route.isFirst);
    }
    setState(() => index = 0);
    model.clearReminderLaunch();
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
    final model = MendingScope.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final labelSize = 12 * textScale;
    final iconSize = tabIconBase * tabIconScales[model.tabIconSize];
    final systemGap = MediaQuery.viewPaddingOf(context).bottom;
    final gap = systemGap > matchedBottomGap ? systemGap : matchedBottomGap;
    final share = heightShare(
      context,
      phoneShare: 0.10,
      wideShare: 0.05,
      min: 56,
      max: 80,
    );
    final group = iconSize + labelSize + 8;
    var barHeight = share > group ? share : group;
    if (barHeight < gap) barHeight = gap;
    final ink = context.mending.ink;
    final blue = context.mending.blue;
    Widget tabIcon(IconData icon) => Icon(icon, size: iconSize);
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
                    config: exercisesTabConfig,
                    rewind: _exerciseRewind,
                  ),
                  _ => HistoryPage(visit: _historyVisit),
                }),
              ),
          ],
        ),
        bottomNavigationBar: _hideBar[index]
            ? null
            : MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.noScaling,
                  padding: MediaQuery.paddingOf(
                    context,
                  ).copyWith(top: 0, bottom: 0),
                ),
                child: NavigationBar(
                  height: barHeight,
                  selectedIndex: index,
                  labelTextStyle: WidgetStateProperty.resolveWith((states) {
                    final selected = states.contains(WidgetState.selected);
                    return TextStyle(
                      color: selected ? blue : ink,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      fontSize: labelSize,
                    );
                  }),
                  onDestinationSelected: (value) {
                    final exercisesDeep =
                        _navKeys[1].currentState?.canPop() ?? false;
                    for (final key in _navKeys) {
                      key.currentState?.popUntil((route) => route.isFirst);
                    }
                    if ((index == 1 && value != 1) || exercisesDeep) {
                      _exerciseRewind.value++;
                    }
                    if (value == 2 && index != 2) _historyVisit.value++;
                    setState(() => index = value);
                    if (value == 2) {
                      unawaited(MendingScope.of(context).purgeDeleted());
                    }
                  },
                  destinations: [
                    NavigationDestination(
                      icon: tabIcon(Icons.home_outlined),
                      selectedIcon: tabIcon(Icons.home_rounded),
                      label: 'Home',
                    ),
                    NavigationDestination(
                      icon: tabIcon(Icons.accessibility_new_outlined),
                      selectedIcon: tabIcon(Icons.accessibility_new_rounded),
                      label: 'Exercises',
                    ),
                    NavigationDestination(
                      icon: tabIcon(Icons.calendar_month_outlined),
                      selectedIcon: tabIcon(Icons.calendar_month),
                      label: 'History',
                    ),
                  ],
                ),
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
        actionsPadding: const EdgeInsets.only(right: 16),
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

/// A routine opened from Waiting dissolves there instead of moving through Main.
enum _WaitPhase { hold, leaving, arriving }

class _HomeListState extends State<HomeList> {
  String? _arrivingId;
  var _notice = false;
  var _moved = false;
  _WaitPhase? _waitPhase;
  _RoutineOrigin? _origin;
  final _arrivalTimers = <Timer>[];
  final _originKey = GlobalKey();
  final _arrivingKey = GlobalKey();
  final _scroll = ScrollController();
  String? _draggingId;
  _RoutineDrop? _over;
  Offset? _dragGlobal;
  Timer? _edgeScroll;
  var _mainShown = 5;
  var _searchOpen = false;
  final _query = TextEditingController();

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
    _arrivalTimers.clear();
    final origin = _origin;
    final fromWaiting = origin != null && origin.id == id && origin.waiting;
    if (!fromWaiting &&
        origin != null &&
        origin.id == id &&
        origin.index >= _mainShown) {
      _mainShown = origin.index + 1;
    }
    if (fromWaiting) {
      _arrivalTimers
        ..add(
          Timer(const Duration(milliseconds: 800), () {
            if (!mounted) return;
            setState(() => _waitPhase = _WaitPhase.leaving);
          }),
        )
        ..add(
          Timer(const Duration(milliseconds: 1500), () {
            if (!mounted) return;
            setState(() => _waitPhase = _WaitPhase.arriving);
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _revealArriving(const Duration(milliseconds: 1100)),
            );
          }),
        )
        ..add(
          Timer(const Duration(milliseconds: 2700), () {
            if (!mounted) return;
            setState(() {
              _arrivingId = null;
              _waitPhase = null;
            });
            MendingScope.of(context).clearJustCompleted();
          }),
        );
    } else {
      _arrivalTimers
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
    }
    _arrivingId = id;
    _notice = false;
    _moved = false;
    _waitPhase = fromWaiting ? _WaitPhase.hold : null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealOrigin());
  }

  void _revealOrigin({bool retry = true}) {
    if (!mounted) return;
    if (!_centerOn(_originKey, Duration.zero) && retry) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _revealOrigin(retry: false),
      );
    }
  }

  void _revealArriving(Duration duration) {
    _centerOn(_arrivingKey, duration);
  }

  /// Scrolls [key] to the middle of the list. False when it is not laid out.
  bool _centerOn(GlobalKey key, Duration duration) {
    final target = key.currentContext;
    if (!mounted || target == null) return false;
    final object = target.findRenderObject();
    if (object == null || RenderAbstractViewport.maybeOf(object) == null) {
      return false;
    }
    Scrollable.ensureVisible(
      target,
      alignment: 0.5,
      duration: duration,
      curve: Curves.easeOutCubic,
    );
    return true;
  }

  @override
  void dispose() {
    for (final timer in _arrivalTimers) {
      timer.cancel();
    }
    _edgeScroll?.cancel();
    _scroll.dispose();
    _query.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searchOpen = !_searchOpen;
      if (!_searchOpen) _query.clear();
    });
  }

  void _trackDrag(Offset global) {
    _dragGlobal = global;
    if (_nudgeScroll()) {
      _edgeScroll ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
        if (!mounted || _draggingId == null) {
          _stopEdgeScroll();
          return;
        }
        _nudgeScroll();
      });
      return;
    }
    _edgeScroll?.cancel();
    _edgeScroll = null;
  }

  void _stopEdgeScroll() {
    _edgeScroll?.cancel();
    _edgeScroll = null;
    _dragGlobal = null;
  }

  bool _nudgeScroll() {
    final global = _dragGlobal;
    if (global == null || !_scroll.hasClients) return false;
    final target = _scroll.position.context.notificationContext;
    if (target == null) return false;
    final box = target.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return false;
    final local = box.globalToLocal(global);
    const edge = 56.0;
    final height = box.size.height;
    final delta = local.dy < edge
        ? -((edge - local.dy) / 3)
        : local.dy > height - edge
        ? (local.dy - (height - edge)) / 3
        : 0.0;
    if (delta == 0) return false;
    final position = _scroll.position;
    final next = (_scroll.offset + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (next == _scroll.offset) return false;
    _scroll.jumpTo(next);
    return true;
  }

  void _hover(RoutineKind kind, int index) {
    final over = _over;
    if (over != null && over.kind == kind && over.index == index) return;
    setState(() => _over = _RoutineDrop(kind, index));
  }

  void _endDrag() {
    _stopEdgeScroll();
    if (!mounted || (_draggingId == null && _over == null)) return;
    setState(() {
      _draggingId = null;
      _over = null;
    });
  }

  Future<void> _drop(String id, RoutineKind kind, int overIndex) async {
    _stopEdgeScroll();
    if (!mounted) return;
    setState(() {
      _draggingId = null;
      _over = null;
    });
    await MendingScope.of(context).moveRoutine(id, kind, overIndex);
  }

  void _open(Routine routine, {required bool inWaiting, required int index}) {
    _origin = _RoutineOrigin(id: routine.id, waiting: inWaiting, index: index);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RoutineEditPage(routineId: routine.id),
      ),
    );
  }

  int _indexIn(List<_RoutineSpot> spots, String id) {
    final at = spots.indexWhere((spot) => spot.routine.id == id);
    return at < 0 ? 0 : at;
  }

  /// Where a Main routine sits while it is shown leaving Main.
  ///
  /// No saved origin means it was not opened from Home, so it stays at the end.
  int _mainSlot(int length) {
    final origin = _origin;
    if (origin == null || origin.id != _arrivingId || origin.waiting) {
      return length;
    }
    final at = origin.index;
    if (at <= 0) return 0;
    if (at >= length) return length;
    return at;
  }

  Key? _returnKey(_RoutineSpot spot) {
    if (spot.routine.id != _arrivingId) return null;
    if (spot.arrival == _Arrival.arriving) return _arrivingKey;
    if (spot.arrival == _Arrival.leaving) return null;
    return _originKey;
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final ink = context.mending.ink;
    final listed = homeListPlan(routines: model.ownRoutines, now: model.now());
    final ready = [for (final row in listed.ready) _spot(row)];
    final waiting = [for (final row in listed.waiting) _spot(row)];
    final warmups = [for (final row in listed.warmups) _spot(row)];
    final cooldowns = [for (final row in listed.cooldowns) _spot(row)];
    final arrivingIndex = waiting.indexWhere(
      (spot) => spot.routine.id == _arrivingId,
    );
    final origin = _origin;
    final fromWaiting =
        origin != null && origin.id == _arrivingId && origin.waiting;
    if (arrivingIndex >= 0 && fromWaiting) {
      final spot = waiting.removeAt(arrivingIndex);
      if (_waitPhase == _WaitPhase.arriving) {
        final dest = arrivingIndex > waiting.length
            ? waiting.length
            : arrivingIndex;
        waiting.insert(dest, spot.withArrival(_Arrival.arriving));
      } else {
        var at = origin.index;
        if (at < 0) at = 0;
        if (at > waiting.length) at = waiting.length;
        final phase = _waitPhase == _WaitPhase.leaving
            ? _Arrival.leaving
            : _Arrival.grey;
        waiting.insert(at, spot.withArrival(phase));
      }
    } else if (arrivingIndex >= 0) {
      final spot = waiting[arrivingIndex];
      final at = _mainSlot(ready.length);
      if (_moved) {
        ready.insert(at, spot.withArrival(_Arrival.leaving));
        waiting[arrivingIndex] = spot.withArrival(_Arrival.arriving);
      } else {
        waiting.removeAt(arrivingIndex);
        ready.insert(
          at,
          spot.withArrival(_notice ? _Arrival.notice : _Arrival.grey),
        );
      }
    }
    bool matches(Routine routine) {
      final needle = _query.text.trim().toLowerCase();
      if (needle.isEmpty) return true;
      if (routine.name.toLowerCase().contains(needle)) return true;
      for (final slot in routine.slots) {
        final id = slot.movementId;
        if (id == null) continue;
        final name = model.catalog.find(id)?.name.toLowerCase();
        if (name != null && name.contains(needle)) return true;
      }
      return false;
    }

    final matchedReady = [
      for (final spot in ready)
        if (matches(spot.routine)) spot,
    ];
    final matchedWaiting = [
      for (final spot in waiting)
        if (matches(spot.routine)) spot,
    ];
    final matchedWarmups = [
      for (final spot in warmups)
        if (matches(spot.routine)) spot,
    ];
    final matchedCooldowns = [
      for (final spot in cooldowns)
        if (matches(spot.routine)) spot,
    ];
    final mainVisible = matchedReady.take(_mainShown).toList();
    if (_arrivingId != null) {
      for (final spot in ready) {
        if (spot.routine.id != _arrivingId) continue;
        if (mainVisible.any((row) => row.routine.id == spot.routine.id)) {
          break;
        }
        mainVisible.add(spot);
        break;
      }
    }

    int dropIndex({
      required RoutineKind kind,
      required List<_RoutineSpot> shown,
      required List<_RoutineSpot> source,
      required bool cap,
      required int visible,
    }) {
      return homeDropIndex(
        group: [
          for (final routine in model.ownRoutines)
            if (routine.kind == kind) routine,
        ],
        shown: [for (final spot in shown) spot.routine],
        source: [for (final spot in source) spot.routine],
        cap: cap,
        visible: visible,
      );
    }

    int mainKindIndex(int visible) {
      return dropIndex(
        kind: RoutineKind.main,
        shown: mainVisible,
        source: matchedReady,
        cap: true,
        visible: visible,
      );
    }

    int warmupIndex(int visible) {
      return dropIndex(
        kind: RoutineKind.warmup,
        shown: matchedWarmups,
        source: matchedWarmups,
        cap: false,
        visible: visible,
      );
    }

    int cooldownIndex(int visible) {
      return dropIndex(
        kind: RoutineKind.cooldown,
        shown: matchedCooldowns,
        source: matchedCooldowns,
        cap: false,
        visible: visible,
      );
    }

    return Stack(
      children: [
        ListView(
          key: const Key('home-list'),
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Routines',
                    style: TextStyle(
                      color: ink,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('home-search'),
                  tooltip: 'Search',
                  onPressed: _toggleSearch,
                  style: IconButton.styleFrom(
                    side: BorderSide(
                      color: ink.withValues(alpha: paletteAlpha45),
                    ),
                    shape: const CircleBorder(),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.all(8),
                    minimumSize: const Size.square(40),
                  ),
                  icon: Icon(Icons.search, color: ink, size: 24),
                ),
              ],
            ),
            if (_searchOpen)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: context.mending.paper,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: ink.withValues(alpha: paletteFaintLine),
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
                          key: const Key('home-routine-search'),
                          controller: _query,
                          autofocus: true,
                          textInputAction: TextInputAction.search,
                          onChanged: (_) => setState(() {}),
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
            if (model.ownRoutines.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
                child: Text(
                  'No routines yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ink.withValues(alpha: paletteMutedAlpha),
                    fontSize: 16,
                  ),
                ),
              ),
            ..._kindSection(
              kind: RoutineKind.main,
              title: 'Main',
              spots: mainVisible,
              order: ready,
              kindIndex: mainKindIndex,
              checked: (_) => false,
              batchBreaks: true,
              footer: _mainFold(
                onMore: matchedReady.length > _mainShown
                    ? () => setState(() => _mainShown += 5)
                    : null,
                onLess: _mainShown > 5 && matchedReady.length > 5
                    ? () => setState(() => _mainShown -= 5)
                    : null,
              ),
            ),
            if (matchedWaiting.isNotEmpty) ...[
              const _SectionTitle('Waiting', compact: true),
              for (final spot in matchedWaiting)
                _AnimatedRoutine(
                  key: _returnKey(spot),
                  spot: spot,
                  onTap: () => _open(
                    spot.routine,
                    inWaiting: true,
                    index: _indexIn(waiting, spot.routine.id),
                  ),
                  checked: true,
                ),
            ],
            ..._divided(
              _kindSection(
                kind: RoutineKind.warmup,
                title: 'Warmup',
                spots: matchedWarmups,
                order: warmups,
                kindIndex: warmupIndex,
                checked: (spot) => !spot.status.ready,
              ),
              ruleKey: const Key('home-rule-warmup'),
            ),
            ..._divided(
              _kindSection(
                kind: RoutineKind.cooldown,
                title: 'Cooldown',
                spots: matchedCooldowns,
                order: cooldowns,
                kindIndex: cooldownIndex,
                checked: (spot) => !spot.status.ready,
              ),
              ruleKey: const Key('home-rule-cooldown'),
            ),
          ],
        ),
        const Positioned(
          left: 0,
          right: 0,
          bottom: 8,
          child: Center(child: _MakeRoutineButton()),
        ),
      ],
    );
  }

  Widget? _mainFold({
    required VoidCallback? onMore,
    required VoidCallback? onLess,
  }) {
    if (onMore == null && onLess == null) return null;
    return _MainFold(onMore: onMore, onLess: onLess);
  }

  List<Widget> _divided(List<Widget> section, {required Key ruleKey}) {
    if (section.isEmpty) return section;
    return [_SectionRule(ruleKey: ruleKey), ...section];
  }

  List<Widget> _kindSection({
    required RoutineKind kind,
    required String title,
    required List<_RoutineSpot> spots,
    required List<_RoutineSpot> order,
    required int Function(int visible) kindIndex,
    required bool Function(_RoutineSpot spot) checked,
    Widget? footer,
    bool batchBreaks = false,
  }) {
    if (spots.isEmpty && _draggingId == null) return const [];
    return [
      _SectionTitle(title),
      for (var i = 0; i < spots.length; i++)
        if (batchBreaks && (i + 1) % 5 == 0 && i + 1 < spots.length)
          _OpenedBreak(
            row: _dragRow(
              spot: spots[i],
              kind: kind,
              index: i,
              sectionIndex: _indexIn(order, spots[i].routine.id),
              kindIndex: kindIndex,
              checked: checked(spots[i]),
            ),
            mark: _BatchMark(key: Key('home-main-break-${i + 1}')),
          )
        else
          _dragRow(
            spot: spots[i],
            kind: kind,
            index: i,
            sectionIndex: _indexIn(order, spots[i].routine.id),
            kindIndex: kindIndex,
            checked: checked(spots[i]),
          ),
      _endTarget(
        kind: kind,
        index: spots.length,
        kindIndex: kindIndex,
        roomy: spots.isEmpty,
      ),
      if (footer != null) footer,
    ];
  }

  Widget _dragRow({
    required _RoutineSpot spot,
    required RoutineKind kind,
    required int index,
    required int sectionIndex,
    required int Function(int visible) kindIndex,
    required bool checked,
  }) {
    Widget card({bool keyed = true}) {
      return _AnimatedRoutine(
        key: keyed ? _returnKey(spot) : null,
        spot: spot,
        onTap: () => _open(spot.routine, inWaiting: false, index: sectionIndex),
        checked: checked,
      );
    }

    final canDrag = spot.arrival == null;
    return DragTarget<String>(
      onMove: (_) => _hover(kind, index),
      onAcceptWithDetails: (details) {
        unawaited(_drop(details.data, kind, kindIndex(index)));
      },
      builder: (context, _, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_over?.kind == kind && _over?.index == index)
              const _HomeInsertBar(),
            if (!canDrag)
              card()
            else
              LongPressDraggable<String>(
                key: ValueKey('drag-${spot.routine.id}'),
                delay: kLongPressTimeout,
                data: spot.routine.id,
                maxSimultaneousDrags: 1,
                dragAnchorStrategy: pointerDragAnchorStrategy,
                feedback: _DragFeedback(name: spot.routine.name),
                childWhenDragging: Opacity(
                  opacity: 0.35,
                  child: card(keyed: false),
                ),
                onDragStarted: () {
                  if (!mounted) return;
                  setState(() => _draggingId = spot.routine.id);
                },
                onDragUpdate: (details) => _trackDrag(details.globalPosition),
                onDragEnd: (_) => _endDrag(),
                child: card(),
              ),
          ],
        );
      },
    );
  }

  Widget _endTarget({
    required RoutineKind kind,
    required int index,
    required int Function(int visible) kindIndex,
    required bool roomy,
  }) {
    final hot = _over?.kind == kind && _over?.index == index;
    // The extra space is only a drop target while a row is moving.
    final height = _draggingId == null ? 0.0 : (roomy ? 48.0 : 36.0);
    return DragTarget<String>(
      onMove: (_) => _hover(kind, index),
      onAcceptWithDetails: (details) {
        unawaited(_drop(details.data, kind, kindIndex(index)));
      },
      builder: (context, _, _) {
        return SizedBox(
          key: Key('home-end-${kind.name}'),
          height: height,
          child: hot ? const _HomeInsertBar() : const SizedBox.shrink(),
        );
      },
    );
  }
}

_RoutineSpot _spot(HomeRoutine row) {
  return _RoutineSpot(routine: row.routine, status: row.status);
}

class _RoutineDrop {
  const _RoutineDrop(this.kind, this.index);

  final RoutineKind kind;
  final int index;
}

/// Where a routine sat in Home when it was opened.
class _RoutineOrigin {
  const _RoutineOrigin({
    required this.id,
    required this.waiting,
    required this.index,
  });

  final String id;

  /// True when the row was in Waiting, not Main, Warmup, or Cooldown.
  final bool waiting;
  final int index;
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

/// Space under a routine card. The batch dash is centered across this gap.
const _cardBottomGap = 10.0;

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
      context.mending.blue.withValues(alpha: paletteQuiet),
      highlight.clamp(0.0, 1.0),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: _cardBottomGap),
      child: _HomeOutline(
        color: wash,
        child: RoutineRow(
          routine: spot.routine,
          onTap: done ? () {} : onTap,
          checked: checked,
          waiting: spot.status.ready ? null : spot.status.label,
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
          opacity: paletteWaitingOpacity,
          child: ColorFiltered(
            colorFilter: const ColorFilter.mode(paletteGrey, BlendMode.color),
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

class _DragFeedback extends StatelessWidget {
  const _DragFeedback({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final maxWidth = width < 600 ? width * 0.72 : 280.0;
    return FractionalTranslation(
      translation: const Offset(-0.5, -0.5),
      child: Material(
        elevation: 6,
        color: context.mending.surface,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Text(
              name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.mending.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeInsertBar extends StatelessWidget {
  const _HomeInsertBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.mending.blue,
          borderRadius: BorderRadius.circular(2),
        ),
        child: const SizedBox(height: 3),
      ),
    );
  }
}

class _MainFold extends StatelessWidget {
  const _MainFold({required this.onMore, required this.onLess});

  final VoidCallback? onMore;
  final VoidCallback? onLess;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onMore != null) _GreyFold(onPressed: onMore!, onLess: onLess),
        if (onMore == null && onLess != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 10),
              child: _SeeLessTriangle(onPressed: onLess!),
            ),
          ),
      ],
    );
  }
}

/// A grey lip under Main. See more sits on the middle of its bottom edge.
class _GreyFold extends StatelessWidget {
  const _GreyFold({required this.onPressed, this.onLess});

  final VoidCallback onPressed;
  final VoidCallback? onLess;

  static const _bandHeight = 32.0;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    final buttonHeight = MediaQuery.textScalerOf(context).scale(14) + 26;
    final moreWidth = _scaledLabelWidth(context, 'See more', 14) + 32;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final room = (constraints.maxWidth - moreWidth) / 2;
          return SizedBox(
            height: _bandHeight + buttonHeight / 2,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                SizedBox(
                  key: const Key('home-main-peek'),
                  height: _bandHeight,
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: ink.withValues(alpha: paletteWash),
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(12),
                        bottomRight: Radius.circular(12),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: _bandHeight - buttonHeight / 2,
                  height: buttonHeight,
                  child: Center(
                    child: OutlinedButton(
                      key: const Key('home-main-more'),
                      onPressed: onPressed,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ink,
                        backgroundColor: context.mending.paper,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.standard,
                        minimumSize: Size(0, buttonHeight),
                        maximumSize: Size(1000, buttonHeight),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        side: BorderSide(
                          color: ink.withValues(alpha: paletteAlpha45),
                        ),
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      child: const Text('See more'),
                    ),
                  ),
                ),
                if (onLess != null)
                  Positioned(
                    left: 0,
                    top: -4,
                    child: _SeeLessTriangle(
                      onPressed: onLess!,
                      maxWidth: room > 4 ? room - 4 : room,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

double _scaledLabelWidth(BuildContext context, String text, double fontSize) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w500),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// An upward triangle. See less sits along the base.
class _SeeLessTriangle extends StatelessWidget {
  const _SeeLessTriangle({required this.onPressed, this.maxWidth});

  final VoidCallback onPressed;
  final double? maxWidth;

  static const _baseWidth = 100.0;
  static const _baseHeight = 48.0;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    var width = _baseWidth * scale;
    final height = _baseHeight * scale;
    final cap = maxWidth;
    if (cap != null && cap < width) width = cap < 0 ? 0 : cap;
    final shape = _UpTriangleBorder(ink);
    return _TriangleHit(
      child: Material(
        key: const Key('home-main-less'),
        color: context.mending.surface,
        clipBehavior: Clip.antiAlias,
        shape: shape,
        child: InkWell(
          onTap: onPressed,
          customBorder: shape,
          hoverColor: ink.withValues(alpha: paletteWash),
          highlightColor: ink.withValues(alpha: paletteWash),
          splashColor: ink.withValues(alpha: paletteWash),
          child: SizedBox(
            width: width,
            height: height,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
                child: Text(
                  'See less',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UpTriangleBorder extends ShapeBorder {
  const _UpTriangleBorder(this.color);

  final Color color;

  static const _stroke = 2.0;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    return getOuterPath(rect, textDirection: textDirection);
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return Path()
      ..moveTo(rect.center.dx, rect.top)
      ..lineTo(rect.right, rect.bottom)
      ..lineTo(rect.left, rect.bottom)
      ..close();
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    canvas.drawPath(
      _inset(rect, _stroke),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..strokeJoin = StrokeJoin.miter,
    );
  }

  /// A smaller triangle so the stroke stays inside the clipped shape.
  Path _inset(Rect rect, double inset) {
    final width = rect.width;
    final height = rect.height;
    final span = math.sqrt(math.pow(width / 2, 2) + math.pow(height, 2));
    if (width <= inset * 2 || height <= inset * 2 || span == 0) {
      return getOuterPath(rect);
    }
    final apexY = rect.top + inset * 2 * span / width;
    final baseY = rect.bottom - inset;
    final startX = rect.center.dx + inset * height / span;
    final startY = rect.top + inset * (width / 2) / span;
    final t = (baseY - startY) / height;
    final leftX = startX - width / 2 * t;
    final rightX = rect.right - (leftX - rect.left);
    return Path()
      ..moveTo(rect.center.dx, apexY)
      ..lineTo(rightX, baseY)
      ..lineTo(leftX, baseY)
      ..close();
  }

  @override
  ShapeBorder scale(double t) => this;

  @override
  bool operator ==(Object other) {
    return other is _UpTriangleBorder && other.color == color;
  }

  @override
  int get hashCode => color.hashCode;
}

/// Hits only the upward triangle, so the empty corners are not the button.
class _TriangleHit extends SingleChildRenderObjectWidget {
  const _TriangleHit({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTriangleHit();
}

class _RenderTriangleHit extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position) || !_inTriangle(position)) return false;
    return hitTestChildren(result, position: position);
  }

  bool _inTriangle(Offset point) {
    final width = size.width;
    final height = size.height;
    if (width <= 0 || height <= 0) return false;
    if (point.dy < 0 || point.dy > height) return false;
    final half = point.dy / height * width / 2;
    return (point.dx - width / 2).abs() <= half;
  }
}

/// Puts a short dotted mark under [row]. The mark is a quarter of the row
/// wide and about a fifth of the row tall.
class _OpenedBreak extends MultiChildRenderObjectWidget {
  _OpenedBreak({required Widget row, required Widget mark})
    : super(children: [row, mark]);

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderOpenedBreak();
  }
}

class _BreakParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderOpenedBreak extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _BreakParentData> {
  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BreakParentData) {
      child.parentData = _BreakParentData();
    }
  }

  @override
  void performLayout() {
    final row = firstChild!;
    final mark = childAfter(row)!;
    row.layout(constraints, parentUsesSize: true);
    final markSize = Size(row.size.width * 0.25, row.size.height * 0.2);
    mark.layout(BoxConstraints.tight(markSize), parentUsesSize: true);
    size = constraints.constrain(
      Size(row.size.width, row.size.height + mark.size.height),
    );
    (row.parentData! as _BreakParentData).offset = Offset.zero;
    (mark.parentData! as _BreakParentData).offset = Offset(
      (size.width - mark.size.width) / 2,
      row.size.height,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    var child = firstChild;
    while (child != null) {
      final parentData = child.parentData! as _BreakParentData;
      context.paintChild(child, offset + parentData.offset);
      child = parentData.nextSibling;
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    var child = lastChild;
    while (child != null) {
      final parentData = child.parentData! as _BreakParentData;
      final transformed = position - parentData.offset;
      if (child.hitTest(result, position: transformed)) return true;
      child = parentData.previousSibling;
    }
    return false;
  }
}

class _BatchMark extends StatelessWidget {
  const _BatchMark({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashPainter(
        context.mending.ink.withValues(alpha: paletteQuiet),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const dash = 6.0;
    const gap = 4.0;
    const stroke = 3.0;
    var top = (size.height - _cardBottomGap) / 2 - stroke / 2;
    if (top < 0) top = 0;
    if (top + stroke > size.height) {
      top = size.height - stroke;
      if (top < 0) top = 0;
    }
    var x = 0.0;
    while (x < size.width) {
      final remaining = size.width - x;
      final width = remaining < dash ? remaining : dash;
      canvas.drawRect(Rect.fromLTWH(x, top, width, stroke), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(_DashPainter oldDelegate) => oldDelegate.color != color;
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.compact = false});

  final String text;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4, compact ? 2 : 12, 4, compact ? 4 : 8),
      child: Text(
        text,
        style: TextStyle(
          color: context.mending.ink,
          fontSize: 16,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _SectionRule extends StatelessWidget {
  const _SectionRule({required this.ruleKey});

  final Key ruleKey;

  @override
  Widget build(BuildContext context) {
    final color = context.mending.ink.withValues(alpha: paletteQuiet);
    return Padding(
      key: ruleKey,
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 2),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const dash = 6.0;
          const gap = 4.0;
          final count = (constraints.maxWidth / (dash + gap)).floor();
          return Row(
            children: [
              for (var i = 0; i < count; i++)
                Container(
                  width: dash,
                  height: 1,
                  margin: const EdgeInsets.only(right: gap),
                  color: color,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MakeRoutineButton extends StatelessWidget {
  const _MakeRoutineButton();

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
                    'Make new routine',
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
        side: BorderSide(
          color: context.mending.ink.withValues(alpha: paletteFaintLine),
        ),
      ),
      child: child,
    );
  }
}
