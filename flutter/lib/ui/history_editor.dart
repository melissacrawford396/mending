import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/completion.dart';
import '../domain/effective.dart';
import '../domain/weight_unit.dart';
import '../state/mending_scope.dart';
import 'confirm_delete.dart';
import 'outline_controls.dart';
import 'theme.dart';

/// Opens the editor for one logged session.
Future<void> showHistoryEditor(BuildContext context, Completion completion) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: mendingPaper,
    builder: (context) {
      final inset = MediaQuery.viewInsetsOf(context).bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: inset),
        child: _HistoryEditor(completion: completion),
      );
    },
  );
}

class _HistoryEditor extends StatefulWidget {
  const _HistoryEditor({required this.completion});

  final Completion completion;

  @override
  State<_HistoryEditor> createState() => _HistoryEditorState();
}

class _HistoryEditorState extends State<_HistoryEditor> {
  var _ready = false;
  var _busy = false;
  var _timed = false;
  var _name = '';
  late DateTime _date;
  late TimeOfDay _time;
  late int _sets;
  late int _reps;
  late bool _assisted;
  final _weight = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final local = widget.completion.completedAt.toLocal();
    _date = DateTime(local.year, local.month, local.day);
    _time = TimeOfDay(hour: local.hour, minute: local.minute);
    final model = MendingScope.of(context);
    final movement = model.catalog.find(widget.completion.movementId);
    _timed = movement == null
        ? false
        : effectiveTimed(
            movement,
            model.findExercise(widget.completion.movementId),
          );
    _name = movement?.name ?? widget.completion.movementId;
    final count = widget.completion.setReps.isEmpty
        ? widget.completion.reps
        : widget.completion.setReps.first;
    _sets = widget.completion.sets.clamp(1, maxSets);
    _reps = _timed
        ? count.clamp(minHoldSeconds, maxHoldSeconds)
        : count.clamp(1, maxReps);
    final kg = widget.completion.weight;
    _assisted = (kg ?? 0) < 0;
    _weight.text = kg == null
        ? ''
        : formatWeightAmount(amountFromKilograms(kg.abs(), model.weightUnit));
  }

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _date = DateTime(picked.year, picked.month, picked.day);
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked == null) return;
    setState(() => _time = picked);
  }

  void _changeSets(int delta) {
    setState(() => _sets = (_sets + delta).clamp(1, maxSets));
  }

  void _changeReps(int delta) {
    setState(() {
      _reps = _timed
          ? (_reps + delta * holdStepSeconds).clamp(
              minHoldSeconds,
              maxHoldSeconds,
            )
          : (_reps + delta).clamp(1, maxReps);
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final when = DateTime(
      _date.year,
      _date.month,
      _date.day,
      _time.hour,
      _time.minute,
    );
    final model = MendingScope.of(context);
    final typed = parseWeightAmount(_weight.text);
    final kg = typed == null
        ? null
        : kilogramsFrom(typed.abs(), model.weightUnit);
    await model.updateCompletion(
      widget.completion.copyWith(
        completedAt: when,
        reps: _reps,
        setReps: List<int>.filled(_sets, _reps),
        weight: kg == null ? null : (_assisted ? -kg : kg),
      ),
    );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    if (_busy) return;
    final confirmed = await confirmDelete(
      context,
      title: 'Delete this exercise?',
      message: 'You can restore it from Trash for 7 days.',
      outlined: false,
    );
    if (!mounted || confirmed != true) return;
    setState(() => _busy = true);
    await MendingScope.of(context).deleteCompletion(widget.completion.id);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SizedBox(height: 48);
    final use24Hour = MendingScope.of(context).use24Hour;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 12, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _name,
                    style: const TextStyle(
                      color: mendingInk,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('history-delete'),
                  tooltip: 'Delete',
                  onPressed: _delete,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            _PickerRow(
              label: 'Date',
              value: monthDayYear(_date),
              onTap: _pickDate,
            ),
            _PickerRow(
              label: 'Time',
              value: clockLabel(_time.hour, _time.minute, use24Hour: use24Hour),
              onTap: _pickTime,
            ),
            _StepperRow(
              label: 'Sets',
              value: '$_sets',
              onRemove: _sets > 1 ? () => _changeSets(-1) : null,
              onAdd: _sets < maxSets ? () => _changeSets(1) : null,
            ),
            _StepperRow(
              label: _timed ? 'Hold' : 'Reps',
              value: _timed ? restLabel(_reps) : '$_reps',
              onRemove: _reps > (_timed ? minHoldSeconds : 1)
                  ? () => _changeReps(-1)
                  : null,
              onAdd: _reps < (_timed ? maxHoldSeconds : maxReps)
                  ? () => _changeReps(1)
                  : null,
            ),
            _WeightRow(
              controller: _weight,
              unit: MendingScope.of(context).weightUnit,
              assisted: _assisted,
              onAssisted: () => setState(() => _assisted = !_assisted),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            SizedBox(width: 64, child: Text(label, style: _labelStyle)),
            Expanded(
              child: Text(
                value,
                style: const TextStyle(color: mendingInk, fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.value,
    required this.onRemove,
    required this.onAdd,
  });

  final String label;
  final String value;
  final VoidCallback? onRemove;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 64, child: Text(label, style: _labelStyle)),
        IconButton(onPressed: onRemove, icon: const Icon(Icons.remove)),
        SizedBox(
          width: 72,
          child: Text(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(color: mendingInk, fontSize: 16),
          ),
        ),
        IconButton(onPressed: onAdd, icon: const Icon(Icons.add)),
      ],
    );
  }
}

class _WeightRow extends StatelessWidget {
  const _WeightRow({
    required this.controller,
    required this.unit,
    required this.assisted,
    required this.onAssisted,
  });

  final TextEditingController controller;
  final WeightUnit unit;
  final bool assisted;
  final VoidCallback onAssisted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const SizedBox(width: 64, child: Text('Weight', style: _labelStyle)),
          Expanded(
            child: TextField(
              key: const Key('history-weight-field'),
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              style: const TextStyle(color: mendingInk, fontSize: 16),
              decoration: InputDecoration(
                isDense: true,
                suffixText: unit.suffix,
                suffixStyle: const TextStyle(color: mendingInk, fontSize: 16),
              ),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            key: const Key('history-weight-assisted'),
            onPressed: onAssisted,
            style: stadiumOutline(mendingInk).copyWith(
              minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              ),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              side: WidgetStatePropertyAll(
                BorderSide(
                  color: assisted
                      ? mendingBlue
                      : mendingInk.withValues(alpha: 0.45),
                  width: assisted ? 4 : 1,
                ),
              ),
            ),
            child: const Text('Assisted'),
          ),
        ],
      ),
    );
  }
}

const _labelStyle = TextStyle(color: mendingInk, fontWeight: FontWeight.w700);
