import 'package:flutter/material.dart';

import '../domain/reminders.dart';
import '../state/mending_scope.dart';
import 'theme.dart';

/// Picks when the MiMi reminder should come back today.
class SnoozePage extends StatefulWidget {
  const SnoozePage({super.key});

  @override
  State<SnoozePage> createState() => _SnoozePageState();
}

class _SnoozePageState extends State<SnoozePage> {
  late int _hour;
  late int _minute;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final later = now.add(const Duration(minutes: 20));
    final pick = later.day == now.day ? later : now;
    _hour = pick.hour;
    _minute = pick.minute;
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final now = model.now();
    final ink = context.mending.ink;
    final choices = snoozeChoices(now);
    final custom = snoozeAtClock(now, _hour, _minute);
    return Scaffold(
      appBar: AppBar(title: const Text('Snooze')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text(
            'Remind me again today',
            style: TextStyle(color: ink, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          for (final minutes in choices) ...[
            OutlinedButton(
              key: Key('snooze-$minutes'),
              style: _outline(ink),
              onPressed: () => _save(snoozeAfter(now, minutes)),
              child: Text('$minutes min'),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
          Text('Or pick a time', style: TextStyle(color: ink)),
          const SizedBox(height: 8),
          _SnoozeClock(
            hour: _hour,
            minute: _minute,
            use24Hour: model.use24Hour,
            onChanged: (hour, minute) {
              setState(() {
                _hour = hour;
                _minute = minute;
              });
            },
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            key: const Key('snooze-custom'),
            style: _outline(ink),
            onPressed: custom == null ? null : () => _save(custom),
            child: const Text('Snooze until this time'),
          ),
        ],
      ),
    );
  }

  Future<void> _save(DateTime? at) async {
    if (at == null) return;
    await MendingScope.of(context).setReminderSnooze(at);
    if (!mounted) return;
    Navigator.of(context).pop();
  }
}

ButtonStyle _outline(Color ink) {
  return OutlinedButton.styleFrom(
    foregroundColor: ink,
    side: BorderSide(color: ink.withValues(alpha: paletteAlpha45)),
    shape: const StadiumBorder(),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
  );
}

class _SnoozeClock extends StatelessWidget {
  const _SnoozeClock({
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
      key: const Key('snooze-clock'),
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
