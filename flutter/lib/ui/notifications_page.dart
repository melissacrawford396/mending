import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/exercise_timer.dart';
import '../domain/reminders.dart';
import '../state/mending_scope.dart';
import 'alert_sound_page.dart';
import 'collapsing_title_bar.dart';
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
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
    final caps = await MendingScope.of(context).timerCapabilities();
    if (!mounted) return;
    setState(() => _caps = caps);
  }

  @override
  Widget build(BuildContext context) {
    final caps = _caps;
    final colors = context.mending;
    final ink = colors.ink;
    final model = MendingScope.of(context);
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: caps == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
              children: [
                ListTile(
                  key: const Key('notifications-alert-sound'),
                  title: Text('Alert sound', style: TextStyle(color: ink)),
                  subtitle: Text(
                    model.alertSoundTitle,
                    style: TextStyle(
                      color: ink.withValues(alpha: paletteMutedAlpha),
                    ),
                  ),
                  trailing: Icon(Icons.chevron_right, color: ink),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AlertSoundPage(),
                      ),
                    );
                  },
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: _DottedRule(
                    color: ink.withValues(alpha: paletteAlpha45),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(
                    'During a workout',
                    style: TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w700,
                      fontSize: exerciseTitleSize(width),
                    ),
                  ),
                ),
                if (caps.available)
                  _TimerControls(caps: caps, onChanged: _load)
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Text(
                      "This phone can't show a timer outside the app.",
                      key: const Key('timer-unavailable'),
                      style: Theme.of(
                        context,
                      ).textTheme.bodyLarge?.copyWith(color: ink),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: _DottedRule(
                    color: ink.withValues(alpha: paletteAlpha45),
                  ),
                ),
                const _RemindersSection(),
              ],
            ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(color: context.mending.ink),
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
            style: TextStyle(color: ink.withValues(alpha: paletteMutedAlpha)),
          ),
          value: model.exerciseTimer,
          onChanged: (value) async {
            if (!value) {
              await model.setExerciseTimer(false);
              return;
            }
            final allowed = await model.askTimerPermission();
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
            style: TextStyle(color: ink.withValues(alpha: paletteMutedAlpha)),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Switch(
                key: const Key('timer-notifications-allowed'),
                value: caps.notificationsAllowed,
                onChanged: (_) => model.openTimerSettings(),
              ),
              Icon(Icons.open_in_new, color: ink),
            ],
          ),
          onTap: () => model.openTimerSettings(),
        ),
      ],
    );
  }
}

class _RemindersSection extends StatefulWidget {
  const _RemindersSection();

  @override
  State<_RemindersSection> createState() => _RemindersSectionState();
}

class _RemindersSectionState extends State<_RemindersSection>
    with WidgetsBindingObserver {
  var _allowed = true;
  final _message = TextEditingController();
  final _messageFocus = FocusNode();
  var _sawModel = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _messageFocus.addListener(_onMessageFocus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final message = MendingScope.of(context).reminders.message;
    if (!_sawModel) {
      _message.text = message;
      _sawModel = true;
      unawaited(_loadPermission());
      return;
    }
    if (!_messageFocus.hasFocus && _message.text != message) {
      _message.text = message;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _messageFocus.removeListener(_onMessageFocus);
    _messageFocus.dispose();
    _message.dispose();
    super.dispose();
  }

  void _onMessageFocus() {
    if (!_messageFocus.hasFocus) _saveMessage();
  }

  void _saveMessage() {
    final model = MendingScope.of(context);
    if (_message.text == model.reminders.message) return;
    model.setReminders(model.reminders.copyWith(message: _message.text));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadPermission();
  }

  Future<void> _loadPermission() async {
    final allowed = await MendingScope.of(context).remindersAllowed();
    if (!mounted) return;
    setState(() => _allowed = allowed);
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final settings = model.reminders;
    final ink = context.mending.ink;
    final title = TextStyle(color: ink);
    final muted = TextStyle(color: ink.withValues(alpha: paletteMutedAlpha));
    final use24Hour = model.use24Hour;
    final custom = settings.cadence == ReminderCadence.chooseDays;
    final width = MediaQuery.sizeOf(context).width;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reminders',
                      style: TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w700,
                        fontSize: exerciseTitleSize(width),
                      ),
                    ),
                    Text('Send reminders to help your MiMi move', style: muted),
                  ],
                ),
              ),
              Switch(
                key: const Key('reminder-enabled'),
                value: settings.enabled,
                onChanged: (value) async {
                  await model.setReminders(settings.copyWith(enabled: value));
                  await _loadPermission();
                },
              ),
            ],
          ),
        ),
        if (settings.enabled)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              key: const Key('reminder-message'),
              controller: _message,
              focusNode: _messageFocus,
              style: title.copyWith(fontSize: 14),
              decoration: InputDecoration(
                isDense: true,
                labelText: 'message',
                floatingLabelBehavior: FloatingLabelBehavior.always,
                labelStyle: muted.copyWith(fontSize: 14),
                floatingLabelStyle: muted.copyWith(fontSize: 14),
                hintText: defaultReminderMessage,
                hintStyle: muted.copyWith(fontSize: 14),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onTapOutside: (_) => _saveMessage(),
              onEditingComplete: _saveMessage,
            ),
          ),
        if (model.reminderPrompted && !_allowed)
          ListTile(
            key: const Key('reminder-permission'),
            title: Text('Notifications are off for Mending', style: title),
            trailing: Icon(Icons.open_in_new, color: ink),
            onTap: () => MendingScope.of(context).openReminderSettingsPage(),
          ),
        if (settings.enabled) ...[
          _SectionTitle('Schedule'),
          _ChoiceCard(
            key: const Key('reminder-default'),
            title: 'Default',
            selected: !custom,
            onTap: () {
              model.setReminders(
                settings.copyWith(cadence: ReminderCadence.matchYesterday),
              );
            },
            body: custom
                ? null
                : Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Text(
                        'Remind me at yesterday\'s exercise time, or at',
                        style: muted,
                      ),
                      _ReminderClock(
                        hour: settings.fallbackHour,
                        minute: settings.fallbackMinute,
                        use24Hour: use24Hour,
                        onChanged: (hour, minute) {
                          model.setReminders(
                            settings.copyWith(
                              fallbackHour: hour,
                              fallbackMinute: minute,
                            ),
                          );
                        },
                      ),
                      Text('if you didn\'t exercise.', style: muted),
                    ],
                  ),
          ),
          const SizedBox(height: 8),
          _ChoiceCard(
            key: const Key('reminder-custom'),
            title: 'Custom',
            selected: custom,
            onTap: () {
              model.setReminders(
                settings.copyWith(cadence: ReminderCadence.chooseDays),
              );
            },
            body: custom
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (
                        var index = 0;
                        index < settings.custom.length;
                        index++
                      ) ...[
                        if (index > 0)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: _DottedRule(
                              key: Key('reminder-divider-$index'),
                              color: ink.withValues(alpha: paletteAlpha45),
                            ),
                          ),
                        _ReminderBlock(
                          reminder: settings.custom[index],
                          use24Hour: use24Hour,
                          onChanged: (next) {
                            model.setReminders(
                              settings.copyWith(
                                custom: [
                                  for (final row in settings.custom)
                                    if (row.id == settings.custom[index].id)
                                      next
                                    else
                                      row,
                                ],
                              ),
                            );
                          },
                          onRemove: () {
                            final id = settings.custom[index].id;
                            model.setReminders(
                              settings.copyWith(
                                custom: [
                                  for (final row in settings.custom)
                                    if (row.id != id) row,
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: OutlinedButton(
                          key: const Key('add-reminder'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: ink,
                            side: BorderSide(
                              color: ink.withValues(alpha: paletteAlpha45),
                            ),
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                          ),
                          onPressed: () {
                            model.setReminders(
                              settings.copyWith(
                                custom: [...settings.custom, freshReminder()],
                              ),
                            );
                          },
                          child: const Text('Add new reminder'),
                        ),
                      ),
                    ],
                  )
                : null,
          ),
        ],
      ],
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.body,
  });

  final String title;
  final bool selected;
  final VoidCallback onTap;
  final Widget? body;

  @override
  Widget build(BuildContext context) {
    final colors = context.mending;
    final ink = colors.ink;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: colors.paper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected
                ? colors.blue
                : ink.withValues(alpha: paletteAlpha45),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Text(
                  title,
                  style: TextStyle(
                    color: selected ? colors.blue : ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (selected && body != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: body,
              ),
          ],
        ),
      ),
    );
  }
}

class _ReminderBlock extends StatelessWidget {
  const _ReminderBlock({
    required this.reminder,
    required this.use24Hour,
    required this.onChanged,
    required this.onRemove,
  });

  final DayReminder reminder;
  final bool use24Hour;
  final ValueChanged<DayReminder> onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final stackGap = (width < 600 ? width * 0.04 : width * 0.02).clamp(
          12.0,
          20.0,
        );
        const gap = 6.0;
        final wide = width >= 600;
        final raw = (width - gap * 6) / 7;
        final filled = wide ? raw.clamp(32.0, 44.0) : raw.clamp(28.0, 48.0);
        final size = filled * 0.85;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Flexible(
                  child: _ReminderClock(
                    hour: reminder.hour,
                    minute: reminder.minute,
                    use24Hour: use24Hour,
                    onChanged: (hour, minute) {
                      onChanged(reminder.copyWith(hour: hour, minute: minute));
                    },
                  ),
                ),
                Switch(
                  key: Key('reminder-on-${reminder.id}'),
                  value: reminder.enabled,
                  onChanged: (value) =>
                      onChanged(reminder.copyWith(enabled: value)),
                ),
                Text(
                  reminder.enabled ? 'ON' : 'OFF',
                  style: TextStyle(color: ink),
                ),
              ],
            ),
            SizedBox(height: stackGap),
            Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (var day = 0; day < weekdayOrder.length; day++)
                  _DayBubble(
                    key: Key(
                      'reminder-day-${reminder.id}-${weekdayOrder[day]}',
                    ),
                    label: weekdayBubbles[day],
                    name: weekdayNames[day],
                    selected: reminder.weekdays.contains(weekdayOrder[day]),
                    size: size,
                    onTap: () => _toggle(weekdayOrder[day]),
                  ),
              ],
            ),
            SizedBox(height: stackGap),
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                key: Key('reminder-remove-${reminder.id}'),
                tooltip: 'Remove reminder',
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline),
                style: IconButton.styleFrom(
                  foregroundColor: ink,
                  side: BorderSide(
                    color: ink.withValues(alpha: paletteAlpha45),
                  ),
                  shape: const CircleBorder(),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _toggle(int weekday) {
    final days = {...reminder.weekdays};
    if (!days.remove(weekday)) days.add(weekday);
    onChanged(reminder.copyWith(weekdays: days));
  }
}

class _ReminderClock extends StatelessWidget {
  const _ReminderClock({
    required this.hour,
    required this.minute,
    required this.use24Hour,
    required this.onChanged,
  });

  final int hour;
  final int minute;
  final bool use24Hour;
  final void Function(int hour, int minute) onChanged;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    final width = MediaQuery.sizeOf(context).width;
    final font = width < 600
        ? (width * 0.05).clamp(18.0, 26.0)
        : (width * 0.022).clamp(18.0, 26.0);
    final style = TextStyle(color: ink, fontSize: font);
    final dial = hour % 12 == 0 ? 12 : hour % 12;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        _ClockChoice<int>(
          value: use24Hour ? hour : dial,
          style: style,
          items: [
            if (use24Hour)
              for (var value = 0; value < 24; value++)
                _clockItem(value, value.toString().padLeft(2, '0'), style)
            else
              for (var value = 1; value <= 12; value++)
                _clockItem(value, '$value', style),
          ],
          onChanged: (picked) {
            if (use24Hour) {
              onChanged(picked, minute);
              return;
            }
            final afternoon = hour >= 12;
            onChanged(picked % 12 + (afternoon ? 12 : 0), minute);
          },
        ),
        Text(':', style: style),
        _ClockChoice<int>(
          value: minute,
          style: style,
          items: [
            for (var value = 0; value < 60; value++)
              _clockItem(value, value.toString().padLeft(2, '0'), style),
          ],
          onChanged: (picked) => onChanged(hour, picked),
        ),
        if (!use24Hour)
          _ClockChoice<bool>(
            value: hour >= 12,
            style: style,
            items: [
              _clockItem(false, 'AM', style),
              _clockItem(true, 'PM', style),
            ],
            onChanged: (afternoon) {
              if (afternoon == hour >= 12) return;
              final next = afternoon ? hour + 12 : hour - 12;
              onChanged(next, minute);
            },
          ),
      ],
    );
  }
}

DropdownMenuItem<T> _clockItem<T>(T value, String label, TextStyle style) {
  return DropdownMenuItem(
    value: value,
    child: Text(label, style: style),
  );
}

class _ClockChoice<T> extends StatelessWidget {
  const _ClockChoice({
    required this.value,
    required this.style,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final TextStyle style;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.mending;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.paper,
        shape: StadiumBorder(
          side: BorderSide(color: colors.ink.withValues(alpha: paletteQuiet)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: DropdownButton<T>(
          value: value,
          isDense: true,
          icon: const SizedBox.shrink(),
          iconSize: 0,
          underline: const SizedBox.shrink(),
          style: style,
          items: items,
          onChanged: (picked) {
            if (picked != null) onChanged(picked);
          },
        ),
      ),
    );
  }
}

class _DayBubble extends StatelessWidget {
  const _DayBubble({
    super.key,
    required this.label,
    required this.name,
    required this.selected,
    required this.size,
    required this.onTap,
  });

  final String label;
  final String name;
  final bool selected;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.mending;
    final color = selected
        ? colors.blue
        : colors.ink.withValues(alpha: paletteAlpha45);
    return Tooltip(
      message: name,
      child: Material(
        color: selected
            ? colors.blue.withValues(alpha: paletteWash)
            : paletteTransparent,
        shape: CircleBorder(side: BorderSide(color: color)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? colors.blue : colors.ink,
                  fontSize: size * 0.5,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DottedRule extends StatelessWidget {
  const _DottedRule({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      child: CustomPaint(painter: _DottedRulePainter(color)),
    );
  }
}

class _DottedRulePainter extends CustomPainter {
  const _DottedRulePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    const dot = 2.0;
    const gap = 4.0;
    final y = size.height / 2;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, y), Offset(x + dot, y), paint);
      x += dot + gap;
    }
  }

  @override
  bool shouldRepaint(_DottedRulePainter oldDelegate) =>
      color != oldDelegate.color;
}
