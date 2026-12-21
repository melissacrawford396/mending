part of 'routine_edit_page.dart';

class _GroupEdit {
  const _GroupEdit({
    this.timed,
    this.length,
    this.side,
    this.applySide = false,
  });

  final bool? timed;
  final int? length;
  final SlotSide? side;
  final bool applySide;
}

/// Type, length, and side for the selected rows. Nothing is written here.
class _SelectionEditDialog extends StatefulWidget {
  const _SelectionEditDialog({
    required this.timeStart,
    required this.repStart,
    required this.timeMax,
    required this.initialTimed,
    required this.initialSide,
    required this.showSide,
  });

  final int timeStart;
  final int repStart;
  final int timeMax;
  final bool? initialTimed;
  final SlotSide? initialSide;
  final bool showSide;

  @override
  State<_SelectionEditDialog> createState() => _SelectionEditDialogState();
}

class _SelectionEditDialogState extends State<_SelectionEditDialog> {
  bool? _timed;
  late int _value;
  SlotSide? _side;
  var _applySide = false;

  @override
  void initState() {
    super.initState();
    _timed = widget.initialTimed;
    _value = _timed == false ? widget.repStart : widget.timeStart;
    if (widget.initialSide != null) {
      _side = widget.initialSide;
      _applySide = true;
    }
  }

  void _chooseType(bool timed) {
    setState(() {
      _timed = timed;
      _value = timed ? widget.timeStart : widget.repStart;
    });
  }

  void _move(int direction) {
    final timed = _timed != false;
    final min = timed ? minHoldSeconds : 1;
    final max = timed ? widget.timeMax : maxReps;
    final step = timed ? holdStepSeconds : 1;
    final next = (_value + direction * step).clamp(min, max);
    if (next == _value) return;
    setState(() => _value = next);
  }

  Future<void> _apply() async {
    if (_timed == null && !_applySide) {
      Navigator.of(context).pop();
      return;
    }
    final ink = context.mending.ink;
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          content: const Text('This changes every selected exercise.'),
          actions: [
            OutlinedButton(
              key: const Key('selection-edit-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              style: stadiumOutline(ink),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              key: const Key('selection-edit-confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: stadiumOutline(ink),
              child: const Text('Change'),
            ),
          ],
        );
      },
    );
    if (yes != true || !mounted) return;
    Navigator.of(context).pop(
      _GroupEdit(
        timed: _timed,
        length: _timed == null ? null : _value,
        side: _side,
        applySide: _applySide,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    final lineStyle = TextStyle(
      color: ink,
      fontSize: 22,
      fontWeight: FontWeight.w700,
    );
    final timed = _timed == true;
    final counting = _timed == false;
    final shown = counting ? '$_value' : _minutesAndSeconds(_value);
    final min = counting ? 1 : minHoldSeconds;
    final max = counting ? maxReps : widget.timeMax;
    return Dialog(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Type', style: lineStyle),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _DurationTypeButton(
                    buttonKey: const Key('selection-type-time'),
                    label: 'Time',
                    selected: timed,
                    ink: ink,
                    onPressed: () => _chooseType(true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DurationTypeButton(
                    buttonKey: const Key('selection-type-reps'),
                    label: 'Reps',
                    selected: counting,
                    ink: ink,
                    onPressed: () => _chooseType(false),
                  ),
                ),
              ],
            ),
            if (_timed != null) ...[
              const SizedBox(height: 20),
              Text(counting ? 'Reps' : 'Duration', style: lineStyle),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final slot = _stepperSlotWidth(context, lineStyle);
                  final maxSlot = constraints.maxWidth - 128;
                  final width = maxSlot < slot ? maxSlot : slot;
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _HoldStep(
                        buttonKey: const Key('selection-duration-remove'),
                        tooltip: 'Less',
                        icon: Icons.remove,
                        onStep: _value <= min ? null : () => _move(-1),
                      ),
                      SizedBox(
                        width: width < 0 ? 0 : width,
                        child: Center(
                          child: Text(
                            shown,
                            key: const Key('selection-duration'),
                            textAlign: TextAlign.center,
                            style: lineStyle,
                          ),
                        ),
                      ),
                      _HoldStep(
                        buttonKey: const Key('selection-duration-add'),
                        tooltip: 'More',
                        icon: Icons.add,
                        onStep: _value >= max ? null : () => _move(1),
                      ),
                    ],
                  );
                },
              ),
            ],
            if (widget.showSide) ...[
              const SizedBox(height: 20),
              Text('Which Side?', style: lineStyle),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final choice in SlotSide.values) ...[
                    if (choice != SlotSide.both) const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        key: Key('selection-side-${choice.name}'),
                        onPressed: () => setState(() {
                          if (_applySide && _side == choice) {
                            _applySide = false;
                            _side = null;
                          } else {
                            _applySide = true;
                            _side = choice;
                          }
                        }),
                        style: stadiumOutline(ink).copyWith(
                          minimumSize: const WidgetStatePropertyAll(
                            Size(0, 40),
                          ),
                          padding: const WidgetStatePropertyAll(
                            EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          textStyle: const WidgetStatePropertyAll(
                            TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          side: WidgetStatePropertyAll(
                            BorderSide(
                              color: _applySide && _side == choice
                                  ? context.mending.blue
                                  : ink.withValues(alpha: paletteAlpha45),
                              width: _applySide && _side == choice ? 4 : 1,
                            ),
                          ),
                        ),
                        child: Text(choice.label, maxLines: 1, softWrap: false),
                      ),
                    ),
                  ],
                ],
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('selection-duration-cancel'),
                    onPressed: () => Navigator.of(context).pop(),
                    style: stadiumOutline(ink).copyWith(
                      minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      textStyle: const WidgetStatePropertyAll(
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    key: const Key('selection-duration-apply'),
                    onPressed: _apply,
                    style: FilledButton.styleFrom(
                      backgroundColor: context.mending.blue,
                      foregroundColor: paletteWhite,
                      shape: const StadiumBorder(),
                      minimumSize: const Size(0, 40),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      textStyle: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('Apply'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "0 m, 45 s" or "1 m, 30 s".
String _minutesAndSeconds(int seconds) {
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return '$minutes m, $rest s';
}
