import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/exercise_timer.dart';
import '../data/reminders.dart';
import '../domain/exercise_timer.dart';
import '../domain/reminders.dart';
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
    final ink = colors.ink;
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: caps == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
              children: [
                _SectionTitle('During a workout'),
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
                  child: _DottedRule(color: ink.withValues(alpha: 0.45)),
                ),
                _SectionTitle('Reminders'),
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
    _loadPermission();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final message = MendingScope.of(context).reminders.message;
    if (!_sawModel) {
      _message.text = message;
      _sawModel = true;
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
    final allowed = await reminderNotificationsAllowed();
    if (!mounted) return;
    setState(() => _allowed = allowed);
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final settings = model.reminders;
    final ink = context.mending.ink;
    final title = TextStyle(color: ink);
    final muted = TextStyle(color: ink.withValues(alpha: 0.72));
    final use24Hour = model.use24Hour;
    final custom = settings.cadence == ReminderCadence.chooseDays;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          key: const Key('reminder-enabled'),
          title: Text('Remind me', style: title),
          value: settings.enabled,
          onChanged: (value) async {
            await model.setReminders(settings.copyWith(enabled: value));
            await _loadPermission();
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            key: const Key('reminder-message'),
            controller: _message,
            focusNode: _messageFocus,
            style: title,
            decoration: InputDecoration(
              isDense: true,
              hintText: defaultReminderMessage,
              hintStyle: muted,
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
            onTap: openReminderSettings,
          ),
        if (settings.enabled) ...[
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
                              color: ink.withValues(alpha: 0.45),
                            ),
                          ),
                        _ReminderBlock(
                          index: index,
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
                              color: ink.withValues(alpha: 0.45),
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
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Material(
        color: selected
            ? colors.blue.withValues(alpha: 0.16)
            : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? colors.blue : ink.withValues(alpha: 0.45),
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
    required this.index,
    required this.reminder,
    required this.use24Hour,
    required this.onChanged,
    required this.onRemove,
  });

  final int index;
  final DayReminder reminder;
  final bool use24Hour;
  final ValueChanged<DayReminder> onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Reminder ${index + 1}',
                style: TextStyle(color: ink, fontWeight: FontWeight.w700),
              ),
            ),
            Switch(
              key: Key('reminder-on-${reminder.id}'),
              value: reminder.enabled,
              onChanged: (value) =>
                  onChanged(reminder.copyWith(enabled: value)),
            ),
            Text(reminder.enabled ? 'ON' : 'OFF', style: TextStyle(color: ink)),
          ],
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 6.0;
            final wide = constraints.maxWidth >= 600;
            final raw = (constraints.maxWidth - gap * 6) / 7;
            final size = wide ? raw.clamp(32.0, 44.0) : raw.clamp(28.0, 48.0);
            return Wrap(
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
            );
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Text('Remind at:', style: TextStyle(color: ink)),
            _ReminderClock(
              hour: reminder.hour,
              minute: reminder.minute,
              use24Hour: use24Hour,
              onChanged: (hour, minute) {
                onChanged(reminder.copyWith(hour: hour, minute: minute));
              },
            ),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            key: Key('reminder-remove-${reminder.id}'),
            tooltip: 'Remove reminder',
            onPressed: onRemove,
            icon: const Icon(Icons.close),
            style: IconButton.styleFrom(
              foregroundColor: ink,
              side: BorderSide(color: ink.withValues(alpha: 0.45)),
              shape: const CircleBorder(),
            ),
          ),
        ),
      ],
    );
  }

  void _toggle(int weekday) {
    final days = {...reminder.weekdays};
    if (!days.remove(weekday)) days.add(weekday);
    onChanged(reminder.copyWith(weekdays: days));
  }
}

class _ReminderClock extends StatefulWidget {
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
  State<_ReminderClock> createState() => _ReminderClockState();
}

class _ReminderClockState extends State<_ReminderClock> {
  late final TextEditingController _clock;
  late final FocusNode _focus;

  @override
  void initState() {
    super.initState();
    _clock = TextEditingController(text: _fieldText());
    _focus = FocusNode()..addListener(_onFocus);
  }

  @override
  void didUpdateWidget(_ReminderClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _fieldText();
    if (!_focus.hasFocus && _clock.text != next) _clock.text = next;
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    _clock.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (!_focus.hasFocus) _commit();
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: ink.withValues(alpha: 0.45)),
    );
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        SizedBox(
          width: 72,
          child: TextField(
            controller: _clock,
            focusNode: _focus,
            textAlign: TextAlign.center,
            style: TextStyle(color: ink),
            keyboardType: TextInputType.datetime,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[0-9:]')),
              LengthLimitingTextInputFormatter(5),
            ],
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 10,
              ),
              border: border,
              enabledBorder: border,
              focusedBorder: border,
            ),
            onTapOutside: (_) => _commit(),
            onEditingComplete: _commit,
          ),
        ),
        if (!widget.use24Hour)
          DropdownButton<bool>(
            value: widget.hour >= 12,
            isDense: true,
            underline: const SizedBox.shrink(),
            style: TextStyle(color: ink),
            items: const [
              DropdownMenuItem(value: false, child: Text('AM')),
              DropdownMenuItem(value: true, child: Text('PM')),
            ],
            onChanged: (pm) {
              if (pm == null || pm == widget.hour >= 12) return;
              final hour = pm ? widget.hour + 12 : widget.hour - 12;
              widget.onChanged(hour, widget.minute);
            },
          ),
        PopupMenuButton<int>(
          tooltip: '15 minute times',
          onSelected: (slot) {
            widget.onChanged(slot ~/ 60, slot % 60);
          },
          itemBuilder: (context) {
            return [
              for (var slot = 0; slot < 24 * 60; slot += 15)
                PopupMenuItem(
                  value: slot,
                  child: Text(
                    clockLabel(
                      slot ~/ 60,
                      slot % 60,
                      use24Hour: widget.use24Hour,
                    ),
                  ),
                ),
            ];
          },
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: ink.withValues(alpha: 0.45)),
            ),
            child: Icon(Icons.arrow_drop_down, color: ink),
          ),
        ),
      ],
    );
  }

  String _fieldText() {
    final minute = widget.minute.toString().padLeft(2, '0');
    if (widget.use24Hour) {
      return '${widget.hour.toString().padLeft(2, '0')}:$minute';
    }
    final onDial = widget.hour % 12 == 0 ? 12 : widget.hour % 12;
    return '$onDial:$minute';
  }

  void _commit() {
    final parsed = _parse(_clock.text);
    if (parsed == null) {
      _clock.text = _fieldText();
      return;
    }
    if (parsed.$1 == widget.hour && parsed.$2 == widget.minute) return;
    widget.onChanged(parsed.$1, parsed.$2);
  }

  (int, int)? _parse(String raw) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(raw.trim());
    if (match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (minute > 59) return null;
    if (widget.use24Hour) {
      if (hour > 23) return null;
      return (hour, minute);
    }
    if (hour < 1 || hour > 12) return null;
    final afternoon = widget.hour >= 12;
    final on24 = hour % 12 + (afternoon ? 12 : 0);
    return (on24, minute);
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
    final color = selected ? colors.blue : colors.ink.withValues(alpha: 0.45);
    return Tooltip(
      message: name,
      child: Material(
        color: selected
            ? colors.blue.withValues(alpha: 0.16)
            : Colors.transparent,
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
                  fontSize: 12,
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
