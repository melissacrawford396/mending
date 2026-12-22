import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'data/catalog_source.dart';
import 'data/custom_catalog.dart';
import 'data/store.dart';
import 'domain/reminders.dart';
import 'domain/text_size.dart';
import 'state/app_model.dart';
import 'state/mending_scope.dart';
import 'ui/disclaimer_page.dart';
import 'ui/home_page.dart';
import 'ui/login_page.dart';
import 'ui/snooze_page.dart';
import 'ui/theme.dart';

final mendingNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final catalog = await AssetCatalogSource().load();
  final docs = await getApplicationDocumentsDirectory();
  final model = AppModel(
    store: PrefsMendingStore(),
    catalog: catalog,
    customCatalog: FileCustomCatalogStore(
      Directory('${docs.path}/custom-exercises'),
    ),
  );
  await model.load();
  runApp(MendingApp(model: model));
}

class MendingApp extends StatelessWidget {
  const MendingApp({
    super.key,
    required this.model,
    this.showDisclaimer = true,
  });

  final AppModel model;

  /// Tests that are not about the waiver pass false.
  final bool showDisclaimer;

  @override
  Widget build(BuildContext context) {
    return MendingScope(
      notifier: model,
      child: ListenableBuilder(
        listenable: model,
        builder: (context, _) {
          return MaterialApp(
            navigatorKey: mendingNavigatorKey,
            title: 'Mending',
            debugShowCheckedModeBanner: false,
            theme: mendingTheme(
              model.darkMode ? MendingColors.dark : MendingColors.light,
            ),
            scrollBehavior: const BouncingScrollBehavior(),
            builder: (context, child) {
              final system = MediaQuery.textScalerOf(context);
              return _ReminderRefresh(
                model: model,
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    alwaysUse24HourFormat: model.use24Hour,
                    textScaler: TextScaler.linear(
                      system.scale(textSizeScales[model.textSize]),
                    ),
                  ),
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
            home: showDisclaimer && !model.liabilityAgreed
                ? LiabilityWaiver(onAgree: model.agreeToLiability)
                : model.signedIn
                ? const HomePage()
                : const LoginPage(),
          );
        },
      ),
    );
  }
}

/// Arms the next reminders when the app comes back to the foreground.
class _ReminderRefresh extends StatefulWidget {
  const _ReminderRefresh({required this.model, required this.child});

  final AppModel model;
  final Widget child;

  @override
  State<_ReminderRefresh> createState() => _ReminderRefreshState();
}

class _ReminderRefreshState extends State<_ReminderRefresh>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.model.readReminderLaunch();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.model.refreshReminders();
      widget.model.readReminderLaunch();
    }
  }

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    if (model.liabilityAgreed &&
        model.signedIn &&
        model.reminderLaunch == reminderLaunchSnooze) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (model.reminderLaunch != reminderLaunchSnooze) return;
        model.clearReminderLaunch();
        mendingNavigatorKey.currentState?.push(
          MaterialPageRoute<void>(builder: (_) => const SnoozePage()),
        );
      });
    }
    if (model.reminderLaunch == reminderLaunchOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        mendingNavigatorKey.currentState?.popUntil((route) => route.isFirst);
      });
    }
    return widget.child;
  }
}

/// Slides past the end, then stops. The slack is a tenth of the screen.
/// Letting go starts back toward the edge on the next frame.
class LimitedBouncingScrollPhysics extends BouncingScrollPhysics {
  const LimitedBouncingScrollPhysics({super.parent});

  static const overscrollFraction = 0.10;

  /// Stiff enough that a release is moving on the next frame, and damped so
  /// it settles on the edge instead of bouncing past it.
  static final SpringDescription returnSpring =
      SpringDescription.withDampingRatio(
        mass: 0.25,
        stiffness: 400,
        ratio: 1.05,
      );

  @override
  SpringDescription get spring => returnSpring;

  @override
  LimitedBouncingScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return LimitedBouncingScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final limit = position.viewportDimension * overscrollFraction;
    final min = position.minScrollExtent - limit;
    final max = position.maxScrollExtent + limit;
    if (value < position.pixels && position.pixels <= min) {
      return value - position.pixels;
    }
    if (max <= position.pixels && position.pixels < value) {
      return value - position.pixels;
    }
    if (value < min && min < position.pixels) return value - min;
    if (position.pixels < max && max < value) return value - max;
    return 0.0;
  }

  /// Already past an edge. Spring straight back, and do not keep traveling
  /// further out — that hold is what makes the release look stuck.
  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final tolerance = toleranceFor(position);
    if (position.pixels < position.minScrollExtent) {
      final overscroll = position.minScrollExtent - position.pixels;
      return ScrollSpringSimulation(
        spring,
        position.pixels,
        position.minScrollExtent,
        math.max(velocity, overscroll * 12),
        tolerance: tolerance,
      );
    }
    if (position.pixels > position.maxScrollExtent) {
      final overscroll = position.pixels - position.maxScrollExtent;
      return ScrollSpringSimulation(
        spring,
        position.pixels,
        position.maxScrollExtent,
        math.min(velocity, -overscroll * 12),
        tolerance: tolerance,
      );
    }
    return super.createBallisticSimulation(position, velocity);
  }
}

/// Pulling past the end slides the content instead of stretching it.
class BouncingScrollBehavior extends MaterialScrollBehavior {
  const BouncingScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const LimitedBouncingScrollPhysics();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}
