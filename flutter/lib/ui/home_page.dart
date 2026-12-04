import 'dart:async';

import 'package:flutter/material.dart';

import '../state/mending_scope.dart';
import 'app_menu.dart';
import 'exercises_page.dart';
import 'history_page.dart';
import 'review_page.dart';
import 'routine_edit_page.dart';
import 'routine_row.dart';
import 'theme.dart';
import 'working_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  var index = 0;
  var askedReview = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || askedReview) return;
      askedReview = true;
      final pending = MendingScope.of(context).pendingReview();
      if (pending == null) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => ReviewPage(pending: pending)),
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MendingScope.of(context).justCompletedId != null) index = 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mending'),
        actions: const [AppMenuButton()],
      ),
      body: IndexedStack(
        index: index,
        children: const [HomeList(), ExercisesPage(), HistoryPage()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) {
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
    );
  }
}

class HomeList extends StatelessWidget {
  const HomeList({super.key});

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final ink = context.mending.ink;
    return ListView(
      key: const Key('home-list'),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
      children: [
        ListTile(
          key: const Key('starred-exercises'),
          leading: Icon(Icons.star_rounded, color: context.mending.blue),
          title: Text(
            'Starred single exercises',
            style: TextStyle(color: ink, fontWeight: FontWeight.w700),
          ),
          trailing: Icon(
            Icons.chevron_right,
            color: ink.withValues(alpha: 0.45),
          ),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: starredRouteName),
                builder: (_) => const StarredPage(),
              ),
            );
          },
        ),
        const Divider(),
        if (model.routines.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(
              'No routines yet.',
              textAlign: TextAlign.center,
              style: TextStyle(color: ink.withValues(alpha: 0.7), fontSize: 16),
            ),
          )
        else
          for (final routine in model.routines)
            RoutineRow(
              routine: routine,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RoutineEditPage(routineId: routine.id),
                  ),
                );
              },
            ),
      ],
    );
  }
}
