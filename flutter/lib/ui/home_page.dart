import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../domain/home_list.dart';
import '../domain/home_tab.dart';
import '../domain/readiness.dart';
import '../domain/reminders.dart';
import '../domain/routine.dart';
import '../domain/session_plan.dart';
import '../domain/tab_icon_size.dart';
import '../state/app_model.dart';
import '../state/mending_scope.dart';
import 'app_menu.dart';
import 'celebration_page.dart';
import 'home_tabs.dart';
import 'history_page.dart';
import 'pick_exercise_page.dart';
import 'review_page.dart';
import 'routine_edit_page.dart';
import 'routine_row.dart';
import 'session_host.dart';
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
  final _sessionKey = GlobalKey<SessionPageState>();
  _HostedRun? _run;
  var _minimized = false;
  Offset? _pipOffset;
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
    if (_run != null && !_minimized) {
      await _sessionKey.currentState?.confirmLeave();
      return;
    }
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
    final hideBar = (_run != null && !_minimized) || _hideBar[index];
    final pipWidth = _pipWidth(context);
    final session = _sessionKey.currentState;
    return SessionHost(
      active: _run != null,
      playRoutine: _playRoutine,
      confirmEnd: _confirmEndSession,
      routineId: _run?.routineId,
      currentSlotId: session?.currentSlotId,
      finishedSlotIds: session?.finishedSlotIds ?? const {},
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          unawaited(_leaveOrPop());
        },
        child: Scaffold(
          body: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  Offstage(
                    offstage: _run != null && !_minimized,
                    child: IndexedStack(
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
                  ),
                  if (_run != null)
                    _minimized
                        ? _pipWindow(constraints, pipWidth)
                        : Positioned.fill(child: _sessionPage()),
                ],
              );
            },
          ),
          bottomNavigationBar: hideBar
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
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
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
      ),
    );
  }

  Widget _sessionPage() {
    final run = _run!;
    return SessionPage.routine(
      key: _sessionKey,
      steps: run.steps,
      routineName: run.routineName,
      routineId: run.routineId,
      minimized: _minimized,
      onMinimize: () => setState(() => _minimized = true),
      onExpand: () => setState(() => _minimized = false),
      onClosed: _closeRun,
      onProgress: () {
        if (mounted) setState(() {});
      },
    );
  }

  double _pipWidth(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < 600) return (width * 0.42).clamp(140.0, 200.0);
    return (width * 0.22).clamp(160.0, 240.0);
  }

  /// Clock bar plus the 3:2 clip.
  double _pipHeight(double width) => 40 + width * 2 / 3;

  Widget _pipWindow(BoxConstraints constraints, double pipWidth) {
    final place = _pipPlace(constraints, pipWidth);
    return Positioned(
      left: place.dx,
      top: place.dy,
      width: pipWidth,
      child: _PipMover(
        onMove: (delta) => _movePip(delta, constraints, pipWidth),
        child: _sessionPage(),
      ),
    );
  }

  Offset _pipPlace(BoxConstraints constraints, double pipWidth) {
    final pipHeight = _pipHeight(pipWidth);
    final maxLeft = math.max(12.0, constraints.maxWidth - pipWidth - 12);
    final maxTop = math.max(12.0, constraints.maxHeight - pipHeight - 12);
    final left = _pipOffset?.dx ?? maxLeft;
    final top = _pipOffset?.dy ?? maxTop;
    return Offset(left.clamp(12.0, maxLeft), top.clamp(12.0, maxTop));
  }

  void _movePip(Offset delta, BoxConstraints constraints, double pipWidth) {
    final place = _pipPlace(constraints, pipWidth);
    setState(() => _pipOffset = place + delta);
  }

  Future<void> _playRoutine({
    required List<SessionPlanStep> steps,
    required String routineName,
    required String routineId,
  }) async {
    if (_run != null) return;
    final done = Completer<SessionStepResult?>();
    final origin = index;
    setState(() {
      _minimized = false;
      _pipOffset = null;
      _run = _HostedRun(
        steps: steps,
        routineName: routineName,
        routineId: routineId,
        originTab: origin,
        done: done,
      );
    });
    final result = await done.future;
    if (result == null || !mounted) return;
    await _celebrateRoutine(result, routineName, routineId, origin);
  }

  void _closeRun(SessionStepResult? result) {
    final run = _run;
    if (run == null) return;
    setState(() {
      _run = null;
      _minimized = false;
      _pipOffset = null;
    });
    if (!run.done.isCompleted) run.done.complete(result);
  }

  Future<bool> _confirmEndSession() async {
    if (_run == null) return true;
    return await _sessionKey.currentState?.confirmLeave() ?? false;
  }

  Future<void> _celebrateRoutine(
    SessionStepResult result,
    String routineName,
    String routineId,
    int origin,
  ) async {
    await MendingScope.of(context).recordRoutinePlay(routineId);
    if (!mounted) return;
    setState(() => index = origin);
    final nav = _navKeys[origin].currentState;
    if (nav == null) return;
    if (!_observers[origin].hasRoute(routineEditRouteName)) {
      nav.push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: routineEditRouteName),
          builder: (_) => RoutineEditPage(routineId: routineId),
        ),
      );
    }
    await nav.push(
      celebrationRoute(
        movementId: result.movementId,
        movementName: routineName,
        setReps: result.setReps,
        arrivalId: routineId,
      ),
    );
  }
}

/// Drags the minimized run. A short tap still reaches the session.
class _PipMover extends StatefulWidget {
  const _PipMover({required this.onMove, required this.child});

  final ValueChanged<Offset> onMove;
  final Widget child;

  @override
  State<_PipMover> createState() => _PipMoverState();
}

class _PipMoverState extends State<_PipMover> {
  Offset? _down;
  var _dragging = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (event) {
        _down = event.position;
        _dragging = false;
      },
      onPointerMove: (event) {
        final start = _down;
        if (start == null) return;
        if (!_dragging && (event.position - start).distance < kTouchSlop) {
          return;
        }
        if (!_dragging) setState(() => _dragging = true);
        widget.onMove(event.delta);
      },
      onPointerUp: (_) => _endDrag(),
      onPointerCancel: (_) => _endDrag(),
      child: IgnorePointer(ignoring: _dragging, child: widget.child),
    );
  }

  void _endDrag() {
    _down = null;
    if (_dragging) setState(() => _dragging = false);
  }
}

class _HostedRun {
  _HostedRun({
    required this.steps,
    required this.routineName,
    required this.routineId,
    required this.originTab,
    required this.done,
  });

  final List<SessionPlanStep> steps;
  final String routineName;
  final String routineId;
  final int originTab;
  final Completer<SessionStepResult?> done;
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

  bool hasRoute(String name) =>
      _stack.any((route) => route.settings.name == name);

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

class _HomeListState extends State<HomeList> {
  String? _arrivingId;
  final _arrivingKey = GlobalKey();
  final _scroll = ScrollController();
  String? _tabId;
  String? _draggingId;
  _RoutineDrop? _over;
  Offset? _dragGlobal;
  Offset? _pointerStart;
  var _holdMenu = false;
  Timer? _edgeScroll;
  Timer? _tabHover;
  String? _hoverTabId;
  var _shown = 5;
  var _searchOpen = false;
  final _query = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final model = MendingScope.of(context);
    final tabs = model.ownHomeTabs;
    if (_tabId == null || !tabs.any((tab) => tab.id == _tabId)) {
      _tabId = tabs.first.id;
    }
    final id = model.justCompletedId;
    if (id == null || id == _arrivingId || model.findRoutine(id) == null) {
      return;
    }
    _startArrival(id);
  }

  void _startArrival(String id) {
    final routine = MendingScope.of(context).findRoutine(id);
    if (routine != null) _tabId = routine.kind;
    _arrivingId = id;
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealArriving());
    Timer(const Duration(milliseconds: 1600), () {
      if (!mounted) return;
      setState(() => _arrivingId = null);
      MendingScope.of(context).clearJustCompleted();
    });
  }

  void _revealArriving({bool retry = true}) {
    if (!mounted) return;
    if (!_centerOn(_arrivingKey, const Duration(milliseconds: 400)) && retry) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _revealArriving(retry: false),
      );
    }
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
    _edgeScroll?.cancel();
    _tabHover?.cancel();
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
    final start = _pointerStart;
    if (start != null && (global - start).distance > 12) {
      _holdMenu = false;
    }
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

  void _hover(String tabId, int index) {
    final over = _over;
    if (over != null && over.tabId == tabId && over.index == index) return;
    setState(() => _over = _RoutineDrop(tabId, index));
  }

  void _hoverTab(String tabId) {
    if (_hoverTabId == tabId) return;
    _hoverTabId = tabId;
    _tabHover?.cancel();
    if (tabId == _tabId) return;
    _tabHover = Timer(const Duration(milliseconds: 450), () {
      if (!mounted || _draggingId == null || _hoverTabId != tabId) return;
      setState(() {
        _tabId = tabId;
        _shown = 5;
        _over = null;
      });
    });
  }

  void _endDrag() {
    _stopEdgeScroll();
    _tabHover?.cancel();
    _hoverTabId = null;
    if (!mounted || (_draggingId == null && _over == null && !_holdMenu)) {
      return;
    }
    setState(() {
      _draggingId = null;
      _over = null;
    });
  }

  Future<void> _drop(String id, String tabId, int overIndex) async {
    _stopEdgeScroll();
    _tabHover?.cancel();
    if (!mounted) return;
    if (_holdMenu) return;
    setState(() {
      _draggingId = null;
      _over = null;
    });
    await MendingScope.of(context).moveRoutine(id, tabId, overIndex);
  }

  Future<void> _dropOnTab(String id, String tabId) async {
    _stopEdgeScroll();
    _tabHover?.cancel();
    if (!mounted) return;
    if (_holdMenu) return;
    setState(() {
      _draggingId = null;
      _over = null;
      _tabId = tabId;
      _shown = 5;
    });
    final group = [
      for (final routine in MendingScope.of(context).ownRoutines)
        if (routine.kind == tabId) routine,
    ];
    await MendingScope.of(context).moveRoutine(id, tabId, group.length);
  }

  void _open(Routine routine) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: routineEditRouteName),
        builder: (_) => RoutineEditPage(routineId: routine.id),
      ),
    );
  }

  Future<void> _addTab() async {
    final name = await askHomeTabName(
      context,
      title: 'New tab',
      confirm: 'Add',
    );
    if (name == null || !mounted) return;
    final tab = await MendingScope.of(context).addHomeTab(name);
    if (tab == null || !mounted) return;
    setState(() {
      _tabId = tab.id;
      _shown = 5;
    });
  }

  Future<void> _showHoldMenu(
    BuildContext rowContext,
    Routine routine,
    int index,
    int length,
  ) async {
    final box = rowContext.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final overlay = Overlay.of(rowContext).context.findRenderObject();
    if (overlay is! RenderBox) return;
    final origin = box.localToGlobal(Offset.zero, ancestor: overlay);
    final selected = await showMenu<String>(
      context: rowContext,
      position: RelativeRect.fromLTRB(
        origin.dx,
        origin.dy + box.size.height,
        overlay.size.width - origin.dx - box.size.width,
        overlay.size.height - origin.dy,
      ),
      items: [
        const PopupMenuItem(value: 'move', child: Text('Move to…')),
        PopupMenuItem(
          value: 'up',
          enabled: index > 0,
          child: const Text('Move up'),
        ),
        PopupMenuItem(
          value: 'down',
          enabled: index < length - 1,
          child: const Text('Move down'),
        ),
      ],
    );
    if (!mounted || selected == null) return;
    final model = MendingScope.of(context);
    if (selected == 'up') {
      await model.moveRoutine(routine.id, routine.kind, index - 1);
      return;
    }
    if (selected == 'down') {
      await model.moveRoutine(routine.id, routine.kind, index + 2);
      return;
    }
    if (selected != 'move') return;
    if (!rowContext.mounted) return;
    final tabs = model.ownHomeTabs;
    final tabId = await showMenu<String>(
      context: rowContext,
      position: RelativeRect.fromLTRB(
        origin.dx,
        origin.dy + box.size.height,
        overlay.size.width - origin.dx - box.size.width,
        overlay.size.height - origin.dy,
      ),
      items: [
        for (final tab in tabs)
          PopupMenuItem(
            key: Key('home-move-${tab.id}'),
            value: tab.id,
            child: Text(tab.name),
          ),
      ],
    );
    if (tabId == null || !mounted) return;
    final group = [
      for (final row in model.ownRoutines)
        if (row.kind == tabId) row,
    ];
    await model.moveRoutine(routine.id, tabId, group.length);
    if (!mounted) return;
    setState(() {
      _tabId = tabId;
      _shown = 5;
    });
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final tabs = model.ownHomeTabs;
    final tabId = _tabId ?? tabs.first.id;
    final spots = _spots(model, tabs, tabId);
    final matched = [
      for (final spot in spots)
        if (_matches(model, spot.routine)) spot,
    ];
    final visible = _visible(spots, matched);
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _homeHeader(context, tabs, tabId),
            Expanded(
              child: _routineList(
                model: model,
                tabId: tabId,
                spots: spots,
                matched: matched,
                visible: visible,
              ),
            ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 8,
          child: Center(child: _MakeRoutineButton(tabId: tabId)),
        ),
      ],
    );
  }

  List<_RoutineSpot> _spots(AppModel model, List<HomeTab> tabs, String tabId) {
    final listed = homeListPlan(
      routines: model.ownRoutines,
      tabs: tabs,
      tabId: tabId,
      now: model.now(),
    );
    return [
      for (final row in listed.rows)
        _RoutineSpot(routine: row.routine, status: row.status),
    ];
  }

  bool _matches(AppModel model, Routine routine) {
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

  List<_RoutineSpot> _visible(
    List<_RoutineSpot> spots,
    List<_RoutineSpot> matched,
  ) {
    final visible = matched.take(_shown).toList();
    if (_arrivingId == null) return visible;
    for (final spot in spots) {
      if (spot.routine.id != _arrivingId) continue;
      if (visible.any((row) => row.routine.id == spot.routine.id)) break;
      visible.add(spot);
      break;
    }
    return visible;
  }

  Widget _homeHeader(BuildContext context, List<HomeTab> tabs, String tabId) {
    final ink = context.mending.ink;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
          if (_searchOpen) _searchField(ink),
          const SizedBox(height: 12),
          HomeTabStrip(
            tabs: tabs,
            selectedId: tabId,
            dragging: _draggingId != null,
            onSelect: (id) => setState(() {
              _tabId = id;
              _shown = 5;
            }),
            onAdd: _addTab,
            onEdit: () => showHomeTabEditor(context),
            onHoverTab: _hoverTab,
            onDropOnTab: (id) {
              final dragging = _draggingId;
              if (dragging == null) return;
              unawaited(_dropOnTab(dragging, id));
            },
          ),
        ],
      ),
    );
  }

  Widget _searchField(Color ink) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.mending.paper,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ink.withValues(alpha: paletteFaintLine)),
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
    );
  }

  Widget _routineList({
    required AppModel model,
    required String tabId,
    required List<_RoutineSpot> spots,
    required List<_RoutineSpot> matched,
    required List<_RoutineSpot> visible,
  }) {
    final ink = context.mending.ink;
    int dropIndex(int visibleIndex) {
      return homeDropIndex(
        group: [
          for (final routine in model.ownRoutines)
            if (routine.kind == tabId) routine,
        ],
        shown: [for (final spot in visible) spot.routine],
        source: [for (final spot in matched) spot.routine],
        cap: true,
        visible: visibleIndex,
      );
    }

    return ListView(
      key: const Key('home-list'),
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      children: [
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
        for (var i = 0; i < visible.length; i++)
          if ((i + 1) % 5 == 0 && i + 1 < visible.length)
            _OpenedBreak(
              row: _dragRow(
                spot: visible[i],
                tabId: tabId,
                index: i,
                sectionIndex: spots.indexWhere(
                  (spot) => spot.routine.id == visible[i].routine.id,
                ),
                sectionLength: spots.length,
                dropIndex: dropIndex,
              ),
              mark: _BatchMark(key: Key('home-tab-break-${i + 1}')),
            )
          else
            _dragRow(
              spot: visible[i],
              tabId: tabId,
              index: i,
              sectionIndex: spots.indexWhere(
                (spot) => spot.routine.id == visible[i].routine.id,
              ),
              sectionLength: spots.length,
              dropIndex: dropIndex,
            ),
        _endTarget(
          tabId: tabId,
          index: visible.length,
          dropIndex: dropIndex,
          roomy: visible.isEmpty,
        ),
        if (matched.length > _shown || (_shown > 5 && matched.length > 5))
          _MainFold(
            onMore: matched.length > _shown
                ? () => setState(() => _shown += 5)
                : null,
            onLess: _shown > 5 && matched.length > 5
                ? () => setState(() => _shown -= 5)
                : null,
          ),
      ],
    );
  }

  Widget _dragRow({
    required _RoutineSpot spot,
    required String tabId,
    required int index,
    required int sectionIndex,
    required int sectionLength,
    required int Function(int visible) dropIndex,
  }) {
    Widget card({bool keyed = true}) {
      return _RoutineCard(
        key: keyed && spot.routine.id == _arrivingId ? _arrivingKey : null,
        spot: spot,
        onTap: () => _open(spot.routine),
        checked: !spot.status.ready,
        grey: !spot.status.ready,
      );
    }

    return DragTarget<String>(
      onMove: (_) => _hover(tabId, index),
      onAcceptWithDetails: (details) {
        unawaited(_drop(details.data, tabId, dropIndex(index)));
      },
      builder: (context, _, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_over?.tabId == tabId && _over?.index == index)
              const _HomeInsertBar(),
            Listener(
              onPointerDown: (event) => _pointerStart = event.position,
              child: LongPressDraggable<String>(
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
                  setState(() {
                    _draggingId = spot.routine.id;
                    _holdMenu = true;
                  });
                },
                onDragUpdate: (details) => _trackDrag(details.globalPosition),
                onDragEnd: (details) {
                  final menu = _holdMenu;
                  final rowContext = context;
                  _holdMenu = false;
                  _endDrag();
                  if (menu && mounted) {
                    unawaited(
                      _showHoldMenu(
                        rowContext,
                        spot.routine,
                        sectionIndex < 0 ? 0 : sectionIndex,
                        sectionLength,
                      ),
                    );
                  }
                },
                child: card(),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _endTarget({
    required String tabId,
    required int index,
    required int Function(int visible) dropIndex,
    required bool roomy,
  }) {
    final hot = _over?.tabId == tabId && _over?.index == index;
    final height = _draggingId == null ? 0.0 : (roomy ? 48.0 : 36.0);
    return DragTarget<String>(
      onMove: (_) => _hover(tabId, index),
      onAcceptWithDetails: (details) {
        unawaited(_drop(details.data, tabId, dropIndex(index)));
      },
      builder: (context, _, _) {
        return SizedBox(
          key: Key('home-end-$tabId'),
          height: height,
          child: hot ? const _HomeInsertBar() : const SizedBox.shrink(),
        );
      },
    );
  }
}

class _RoutineDrop {
  const _RoutineDrop(this.tabId, this.index);

  final String tabId;
  final int index;
}

class _RoutineSpot {
  const _RoutineSpot({required this.routine, required this.status});

  final Routine routine;
  final ExerciseStatus status;
}

/// Space under a routine card. The batch dash is centered across this gap.
const _cardBottomGap = 10.0;

class _RoutineCard extends StatelessWidget {
  const _RoutineCard({
    super.key,
    required this.spot,
    required this.onTap,
    this.checked = false,
    this.grey = false,
  });

  final _RoutineSpot spot;
  final VoidCallback onTap;
  final bool checked;
  final bool grey;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.only(bottom: _cardBottomGap),
      child: _HomeOutline(
        child: RoutineRow(
          routine: spot.routine,
          onTap: onTap,
          checked: checked,
          waiting: spot.status.ready ? null : spot.status.label,
        ),
      ),
    );
    if (!grey) return row;
    return Opacity(
      opacity: paletteWaitingOpacity,
      child: ColorFiltered(
        colorFilter: const ColorFilter.mode(paletteGrey, BlendMode.color),
        child: row,
      ),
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

/// A grey lip under the open tab. See more sits on the middle of its bottom edge.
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
                  key: const Key('home-tab-peek'),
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
                      key: const Key('home-tab-more'),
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
        key: const Key('home-tab-less'),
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

class _MakeRoutineButton extends StatelessWidget {
  const _MakeRoutineButton({required this.tabId});

  final String tabId;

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
            final routine = await model.createRoutine(kind: tabId);
            if (!context.mounted) return;
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: routineEditRouteName),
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
  const _HomeOutline({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.mending.surface,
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
