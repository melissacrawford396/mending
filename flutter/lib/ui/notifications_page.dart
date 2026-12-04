import 'package:flutter/material.dart';

import '../data/exercise_timer.dart';
import '../domain/exercise_timer.dart';
import '../state/mending_scope.dart';
import 'theme.dart';

/// Turns the outside exercise timer on, and chooses the surfaces this phone
/// can actually split.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage>
    with WidgetsBindingObserver {
  TimerCapabilities? _caps;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final caps = await exerciseTimerCapabilities();
    if (!mounted) return;
    setState(() => _caps = caps);
  }

  @override
  Widget build(BuildContext context) {
    final caps = _caps;
    final colors = context.mending;
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: caps == null
          ? const Center(child: CircularProgressIndicator())
          : !caps.available
          ? Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Text(
                "This phone can't show a timer outside the app.",
                key: const Key('timer-unavailable'),
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(color: colors.ink),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
              children: [
                _TimerControls(caps: caps, onChanged: _load),
              ],
            ),
    );
  }
}

class _TimerControls extends StatelessWidget {
  const _TimerControls({required this.caps, required this.onChanged});

  final TimerCapabilities caps;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final ink = context.mending.ink;
    final title = TextStyle(color: ink);
    final placement = timerPlacement(
      enabled: model.exerciseTimer,
      notificationsAllowed: caps.notificationsAllowed,
      canPromote: caps.canPromote,
      lockScreen: model.timerLockScreen,
      statusBar: model.timerStatusBar,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          key: const Key('exercise-timer'),
          title: Text('Show exercise timer', style: title),
          subtitle: Text(
            'Counts while Mending is in the background',
            style: TextStyle(color: ink.withValues(alpha: 0.72)),
          ),
          value: model.exerciseTimer,
          onChanged: (value) async {
            if (!value) {
              await model.setExerciseTimer(false);
              return;
            }
            final allowed = await requestExerciseTimerPermission();
            if (!context.mounted) return;
            await model.setExerciseTimer(allowed);
            await onChanged();
          },
        ),
        SwitchListTile(
          key: const Key('timer-lock-screen'),
          title: Text('Lock screen', style: title),
          value: model.timerLockScreen,
          onChanged: model.exerciseTimer
              ? (value) async {
                  await model.setTimerLockScreen(value);
                  await onChanged();
                }
              : null,
        ),
        if (caps.canPromote)
          SwitchListTile(
            key: const Key('timer-status-bar'),
            title: Text('Status bar', style: title),
            value: model.timerStatusBar,
            onChanged: model.exerciseTimer
                ? (value) async {
                    await model.setTimerStatusBar(value);
                    await onChanged();
                  }
                : null,
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text(
            placement,
            key: const Key('timer-placement'),
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: ink),
          ),
        ),
        ListTile(
          key: const Key('timer-system-settings'),
          title: Text('System settings', style: title),
          subtitle: Text(
            'Turn notification permission off for Mending',
            style: TextStyle(color: ink.withValues(alpha: 0.72)),
          ),
          trailing: Icon(Icons.open_in_new, color: ink),
          onTap: openExerciseTimerSettings,
        ),
      ],
    );
  }
}
