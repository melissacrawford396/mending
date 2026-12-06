import 'dart:async';

import 'package:flutter/material.dart';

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
    final navigator = _navKeys[index].currentState;
    return PopScope(
      canPop: !_innerCanPop(index),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) navigator?.maybePop();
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
                  if (index == 1 && value != 1) {
                    _navKeys[1].currentState?.popUntil(
                      (route) => route.isFirst,
                    );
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

class HomeList extends StatelessWidget {
  const HomeList({super.key});

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final ink = context.mending.ink;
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
                )
              else
                for (final routine in model.routines) ...[
                  const SizedBox(height: 10),
                  _HomeOutline(
                    child: RoutineRow(
                      routine: routine,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                RoutineEditPage(routineId: routine.id),
                          ),
                        );
                      },
                    ),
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
  const _HomeOutline({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.mending.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.mending.ink.withValues(alpha: 0.35)),
      ),
      child: child,
    );
  }
}
