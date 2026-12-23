import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/effective.dart';
import 'outline_controls.dart';
import 'theme.dart';

/// Height of Type, side, duration, reps, and weight pills.
const exercisePillHeight = 40.0;

/// Corner radius of the Type and Side segmented rectangles.
const exerciseSegmentRadius = 8.0;

/// Width of the Duration label, so Reps, Weight, and Rest start in the same place.
double exerciseHeadingWidth(BuildContext context, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: 'Duration', style: style),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  return painter.width.ceilToDouble() + 1;
}

class ExerciseSegment {
  const ExerciseSegment({
    required this.buttonKey,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final bool selected;
  final VoidCallback onPressed;
}

/// One rounded rectangle split by hairline dividers.
class ExerciseSegmented extends StatelessWidget {
  const ExerciseSegmented({
    super.key,
    required this.ink,
    required this.segments,
  });

  final Color ink;
  final List<ExerciseSegment> segments;

  @override
  Widget build(BuildContext context) {
    final outline = ink.withValues(alpha: paletteAlpha45);
    return SizedBox(
      height: exercisePillHeight,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(exerciseSegmentRadius),
            side: BorderSide(color: outline),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(exerciseSegmentRadius),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < segments.length; i++) ...[
                if (i > 0) Container(width: 1, color: outline),
                Expanded(
                  child: _ExerciseSegmentButton(
                    segment: segments[i],
                    first: i == 0,
                    last: i == segments.length - 1,
                    ink: ink,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ExerciseSegmentButton extends StatelessWidget {
  const _ExerciseSegmentButton({
    required this.segment,
    required this.first,
    required this.last,
    required this.ink,
  });

  final ExerciseSegment segment;
  final bool first;
  final bool last;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    const radius = Radius.circular(exerciseSegmentRadius);
    final corners = BorderRadius.only(
      topLeft: first ? radius : Radius.zero,
      bottomLeft: first ? radius : Radius.zero,
      topRight: last ? radius : Radius.zero,
      bottomRight: last ? radius : Radius.zero,
    );
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: segment.buttonKey,
        onTap: segment.onPressed,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: corners,
            border: segment.selected
                ? Border.all(color: context.mending.blue, width: 4)
                : null,
          ),
          child: Center(
            child: Text(
              segment.label,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: ink,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Time or Reps, on the same line as the Type label.
class ExerciseTypeControl extends StatelessWidget {
  const ExerciseTypeControl({
    super.key,
    required this.timed,
    required this.ink,
    required this.headingStyle,
    required this.labelWidth,
    required this.timeKey,
    required this.repsKey,
    required this.onTimed,
  });

  final bool timed;
  final Color ink;
  final TextStyle headingStyle;
  final double labelWidth;
  final Key timeKey;
  final Key repsKey;
  final ValueChanged<bool> onTimed;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: labelWidth,
          child: Text('Type', style: headingStyle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ExerciseSegmented(
            ink: ink,
            segments: [
              ExerciseSegment(
                buttonKey: timeKey,
                label: 'Time',
                selected: timed,
                onPressed: () => onTimed(true),
              ),
              ExerciseSegment(
                buttonKey: repsKey,
                label: 'Reps',
                selected: !timed,
                onPressed: () => onTimed(false),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Duration or Reps, on the same line as the length label.
class ExerciseLengthControl extends StatelessWidget {
  const ExerciseLengthControl({
    super.key,
    required this.counting,
    required this.lengthLabel,
    required this.labelWidth,
    required this.value,
    required this.min,
    required this.max,
    required this.enabled,
    required this.ink,
    required this.headingStyle,
    required this.fieldStyle,
    required this.onChanged,
    this.lengthLabelKey,
    this.durationKeyPrefix = 'slot-duration',
    this.repsKeyPrefix = 'slot',
    this.repsSuffix,
  });

  final bool counting;
  final String lengthLabel;
  final Key? lengthLabelKey;
  final double labelWidth;
  final int value;
  final int min;
  final int max;
  final bool enabled;
  final Color ink;
  final TextStyle headingStyle;
  final TextStyle fieldStyle;
  final ValueChanged<int> onChanged;
  final String durationKeyPrefix;
  final String repsKeyPrefix;

  /// Shown after the rep count, such as `r`. Empty leaves the number alone.
  final String? repsSuffix;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: labelWidth,
          child: Text(
            lengthLabel,
            key: lengthLabelKey,
            maxLines: 1,
            softWrap: false,
            style: headingStyle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: counting
              ? ExerciseRepsEditor(
                  keyPrefix: repsKeyPrefix,
                  reps: value,
                  min: min,
                  max: max,
                  enabled: enabled,
                  ink: ink,
                  lineStyle: fieldStyle,
                  suffix: repsSuffix,
                  onChanged: onChanged,
                )
              : ExerciseDurationEditor(
                  keyPrefix: durationKeyPrefix,
                  seconds: value,
                  enabled: enabled,
                  ink: ink,
                  lineStyle: fieldStyle,
                  onChanged: onChanged,
                ),
        ),
      ],
    );
  }
}

/// Minutes and seconds for a hold or a rest. The pencil opens typed fields.
class ExerciseDurationEditor extends StatefulWidget {
  const ExerciseDurationEditor({
    super.key,
    this.keyPrefix = 'slot-duration',
    required this.seconds,
    required this.enabled,
    required this.ink,
    required this.lineStyle,
    required this.onChanged,
  });

  final String keyPrefix;
  final int seconds;
  final bool enabled;
  final Color ink;
  final TextStyle lineStyle;
  final ValueChanged<int> onChanged;

  @override
  State<ExerciseDurationEditor> createState() => _ExerciseDurationEditorState();
}

class _ExerciseDurationEditorState extends State<ExerciseDurationEditor> {
  var _typing = false;
  var _minutes = 0;
  var _seconds = 0;
  var _showMax = false;
  Timer? _maxFlash;
  late final TextEditingController _minutesField;
  late final TextEditingController _secondsField;
  late final FocusNode _minutesFocus;
  late final FocusNode _secondsFocus;
  final _fieldGroup = Object();

  @override
  void initState() {
    super.initState();
    _readSeconds(widget.seconds);
    _minutesField = TextEditingController(text: '$_minutes');
    _secondsField = TextEditingController(text: '$_seconds');
    _minutesFocus = FocusNode()..addListener(_onFocusChange);
    _secondsFocus = FocusNode()..addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(ExerciseDurationEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_typing || widget.seconds == oldWidget.seconds) return;
    _readSeconds(widget.seconds);
  }

  @override
  void dispose() {
    _maxFlash?.cancel();
    _minutesFocus
      ..removeListener(_onFocusChange)
      ..dispose();
    _secondsFocus
      ..removeListener(_onFocusChange)
      ..dispose();
    _minutesField.dispose();
    _secondsField.dispose();
    super.dispose();
  }

  void _readSeconds(int total) {
    _minutes = total ~/ 60;
    _seconds = total % 60;
  }

  void _pickMinutes(int minutes) {
    setState(() => _minutes = minutes);
    widget.onChanged(_minutes * 60 + _seconds);
  }

  void _pickSeconds(int seconds) {
    setState(() => _seconds = seconds);
    widget.onChanged(_minutes * 60 + _seconds);
  }

  void _startTyping() {
    _minutesField.text = '$_minutes';
    _secondsField.text = '$_seconds';
    setState(() => _typing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_typing) return;
      _minutesFocus.requestFocus();
    });
  }

  void _stopTyping() {
    if (!_typing) return;
    _minutesFocus.unfocus();
    _secondsFocus.unfocus();
    final total = _minutes * 60 + _seconds;
    _readSeconds(total);
    widget.onChanged(total);
    setState(() => _typing = false);
  }

  void _onFocusChange() {
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_typing) return;
      if (_minutesFocus.hasFocus || _secondsFocus.hasFocus) return;
      _stopTyping();
    });
  }

  void _toggleTyping() {
    if (_typing) {
      _stopTyping();
    } else {
      _startTyping();
    }
  }

  void _typeMinutes(String raw) {
    final parsed = int.tryParse(raw) ?? 0;
    var minutes = parsed;
    if (minutes > maxRoutineSlotMinutes) {
      minutes = maxRoutineSlotMinutes;
      _minutesField.value = TextEditingValue(
        text: '$minutes',
        selection: TextSelection.collapsed(offset: '$minutes'.length),
      );
      _flashMax();
    }
    setState(() => _minutes = minutes);
    widget.onChanged(_minutes * 60 + _seconds);
  }

  void _typeSeconds(String raw) {
    final seconds = int.tryParse(raw) ?? 0;
    setState(() => _seconds = seconds);
    widget.onChanged(_minutes * 60 + _seconds);
  }

  void _flashMax() {
    _maxFlash?.cancel();
    setState(() => _showMax = true);
    _maxFlash = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() => _showMax = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final prefix = widget.keyPrefix;
    return Column(
      key: Key(prefix),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: SizedBox(
                key: Key('$prefix-tube'),
                height: exercisePillHeight,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: StadiumBorder(
                      side: BorderSide(
                        color: _typing
                            ? context.mending.blue
                            : widget.ink.withValues(alpha: paletteAlpha45),
                        width: _typing ? 2 : 1,
                      ),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(exercisePillHeight / 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _typing
                              ? TapRegion(
                                  groupId: _fieldGroup,
                                  onTapOutside: (_) => _stopTyping(),
                                  child: _durationField(
                                    pillKey: Key('$prefix-minutes-pill'),
                                    fieldKey: Key('$prefix-minutes-field'),
                                    controller: _minutesField,
                                    focusNode: _minutesFocus,
                                    suffix: 'm',
                                    onChanged: _typeMinutes,
                                  ),
                                )
                              : _durationMenu(
                                  buttonKey: Key('$prefix-minutes'),
                                  tooltip: 'Minutes',
                                  value: _minutes,
                                  label: '$_minutes m',
                                  values: _minuteChoices(_minutes),
                                  itemLabel: (value) => '$value m',
                                  onSelected: _pickMinutes,
                                ),
                        ),
                        Container(
                          width: 1,
                          color: _typing
                              ? context.mending.blue
                              : widget.ink.withValues(alpha: paletteAlpha45),
                        ),
                        Expanded(
                          child: _typing
                              ? TapRegion(
                                  groupId: _fieldGroup,
                                  onTapOutside: (_) => _stopTyping(),
                                  child: _durationField(
                                    pillKey: Key('$prefix-seconds-pill'),
                                    fieldKey: Key('$prefix-seconds-field'),
                                    controller: _secondsField,
                                    focusNode: _secondsFocus,
                                    suffix: 's',
                                    onChanged: _typeSeconds,
                                  ),
                                )
                              : _durationMenu(
                                  buttonKey: Key('$prefix-seconds'),
                                  tooltip: 'Seconds',
                                  value: _seconds,
                                  label: '$_seconds s',
                                  values: _secondChoices(_seconds),
                                  itemLabel: (value) => '$value s',
                                  onSelected: _pickSeconds,
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            TapRegion(
              groupId: _fieldGroup,
              child: CircleIconButton(
                buttonKey: Key('$prefix-edit'),
                tooltip: 'Type duration',
                icon: Icons.edit,
                compact: true,
                onPressed: widget.enabled ? _toggleTyping : null,
              ),
            ),
          ],
        ),
        if (_showMax) ...[
          const SizedBox(height: 4),
          Text(
            'Max value',
            key: Key('$prefix-max'),
            textAlign: TextAlign.right,
            style: widget.lineStyle,
          ),
        ],
      ],
    );
  }

  Widget _durationMenu({
    required Key buttonKey,
    required String tooltip,
    required int value,
    required String label,
    required List<int> values,
    required String Function(int value) itemLabel,
    required ValueChanged<int> onSelected,
  }) {
    return PopupMenuButton<int>(
      key: buttonKey,
      tooltip: tooltip,
      enabled: widget.enabled,
      initialValue: value,
      color: context.mending.paper,
      padding: EdgeInsets.zero,
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final choice in values)
          PopupMenuItem(value: choice, child: Text(itemLabel(choice))),
      ],
      child: SizedBox(
        height: exercisePillHeight,
        width: double.infinity,
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: widget.lineStyle,
          ),
        ),
      ),
    );
  }

  Widget _durationField({
    required Key pillKey,
    required Key fieldKey,
    required TextEditingController controller,
    required FocusNode focusNode,
    required String suffix,
    required ValueChanged<String> onChanged,
  }) {
    final digits = controller.text.isEmpty ? '0' : controller.text;
    final painter = TextPainter(
      text: TextSpan(text: digits, style: widget.lineStyle),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final fieldWidth = painter.width.ceilToDouble() + 8;
    return SizedBox(
      key: pillKey,
      height: exercisePillHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: fieldWidth,
                  child: TextField(
                    key: fieldKey,
                    controller: controller,
                    focusNode: focusNode,
                    enabled: widget.enabled,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: widget.lineStyle,
                    textAlign: TextAlign.center,
                    textAlignVertical: TextAlignVertical.center,
                    onChanged: onChanged,
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                Text(' $suffix', style: widget.lineStyle),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

List<int> _minuteChoices(int current) {
  final values = [for (var minute = 0; minute <= 10; minute++) minute];
  if (!values.contains(current)) values.add(current);
  return values;
}

List<int> _secondChoices(int current) {
  final values = [for (var second = 0; second <= 55; second += 5) second];
  if (!values.contains(current)) values.add(current);
  values.sort();
  return values;
}

/// A rep count in a pill. A tap on the pill, or the pencil, opens a typed field.
class ExerciseRepsEditor extends StatefulWidget {
  const ExerciseRepsEditor({
    super.key,
    this.keyPrefix = 'slot',
    required this.reps,
    required this.min,
    required this.max,
    required this.enabled,
    required this.ink,
    required this.lineStyle,
    required this.onChanged,
    this.suffix,
  });

  final String keyPrefix;
  final int reps;
  final int min;
  final int max;
  final bool enabled;
  final Color ink;
  final TextStyle lineStyle;
  final ValueChanged<int> onChanged;
  final String? suffix;

  @override
  State<ExerciseRepsEditor> createState() => _ExerciseRepsEditorState();
}

class _ExerciseRepsEditorState extends State<ExerciseRepsEditor> {
  var _typing = false;
  late int _reps;
  late final TextEditingController _field;
  late final FocusNode _focus;
  final _fieldGroup = Object();

  @override
  void initState() {
    super.initState();
    _reps = widget.reps;
    _field = TextEditingController(text: '$_reps');
    _focus = FocusNode()..addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(ExerciseRepsEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_typing || widget.reps == oldWidget.reps) return;
    _reps = widget.reps;
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocusChange)
      ..dispose();
    _field.dispose();
    super.dispose();
  }

  void _startTyping() {
    _field.text = '$_reps';
    setState(() => _typing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_typing) return;
      _focus.requestFocus();
    });
  }

  void _stopTyping() {
    if (!_typing) return;
    _focus.unfocus();
    final typed = int.tryParse(_field.text);
    final next = (typed ?? _reps).clamp(widget.min, widget.max);
    _reps = next;
    _field.text = '$next';
    widget.onChanged(next);
    setState(() => _typing = false);
  }

  void _toggleTyping() {
    if (_typing) {
      _stopTyping();
    } else {
      _startTyping();
    }
  }

  void _onFocusChange() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_typing) return;
      if (_focus.hasFocus) return;
      _stopTyping();
    });
  }

  void _typeReps(String raw) {
    final parsed = int.tryParse(raw);
    if (parsed == null) return;
    var next = parsed;
    if (next > widget.max) {
      next = widget.max;
      _field.value = TextEditingValue(
        text: '$next',
        selection: TextSelection.collapsed(offset: '$next'.length),
      );
    }
    if (next < widget.min) return;
    setState(() => _reps = next);
    widget.onChanged(next);
  }

  String get _repsLabel {
    final suffix = widget.suffix;
    if (suffix == null || suffix.isEmpty) return '$_reps';
    return '$_reps $suffix';
  }

  Widget _repsField(BorderRadius pillRadius) {
    final suffix = widget.suffix;
    final field = TextField(
      key: Key('${widget.keyPrefix}-reps-field'),
      controller: _field,
      focusNode: _focus,
      enabled: widget.enabled,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: widget.lineStyle,
      textAlign: TextAlign.center,
      textAlignVertical: TextAlignVertical.center,
      onChanged: _typeReps,
      decoration: InputDecoration(
        isDense: true,
        contentPadding: suffix == null || suffix.isEmpty
            ? const EdgeInsets.symmetric(horizontal: 16)
            : EdgeInsets.zero,
        border: suffix == null || suffix.isEmpty
            ? OutlineInputBorder(
                borderRadius: pillRadius,
                borderSide: BorderSide(
                  color: widget.ink.withValues(alpha: paletteAlpha45),
                ),
              )
            : InputBorder.none,
        enabledBorder: suffix == null || suffix.isEmpty
            ? OutlineInputBorder(
                borderRadius: pillRadius,
                borderSide: BorderSide(
                  color: widget.ink.withValues(alpha: paletteAlpha45),
                ),
              )
            : InputBorder.none,
        focusedBorder: suffix == null || suffix.isEmpty
            ? null
            : InputBorder.none,
      ),
    );
    if (suffix == null || suffix.isEmpty) return field;
    final digits = _field.text.isEmpty ? '0' : _field.text;
    final painter = TextPainter(
      text: TextSpan(text: digits, style: widget.lineStyle),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final fieldWidth = painter.width.ceilToDouble() + 8;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: StadiumBorder(
          side: BorderSide(color: widget.ink.withValues(alpha: paletteAlpha45)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(width: fieldWidth, child: field),
                Text(' $suffix', style: widget.lineStyle),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const pillRadius = BorderRadius.all(Radius.circular(999));
    final prefix = widget.keyPrefix;
    return LayoutBuilder(
      builder: (context, constraints) {
        final pillWidth = constraints.maxWidth * 0.5;
        return Row(
          key: Key(prefix == 'slot' ? 'slot-duration' : '$prefix-reps'),
          children: [
            SizedBox(
              key: Key('$prefix-reps-pill'),
              width: pillWidth,
              height: exercisePillHeight,
              child: _typing
                  ? TapRegion(
                      groupId: _fieldGroup,
                      onTapOutside: (_) => _stopTyping(),
                      child: _repsField(pillRadius),
                    )
                  : GestureDetector(
                      onTap: widget.enabled ? _startTyping : null,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          shape: StadiumBorder(
                            side: BorderSide(
                              color: widget.ink.withValues(
                                alpha: paletteAlpha45,
                              ),
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Align(
                            alignment: Alignment.center,
                            child: Text(
                              _repsLabel,
                              textAlign: TextAlign.center,
                              style: widget.lineStyle,
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
            const Spacer(),
            TapRegion(
              groupId: _fieldGroup,
              child: CircleIconButton(
                buttonKey: Key('$prefix-reps-edit'),
                tooltip: 'Type reps',
                icon: Icons.edit,
                compact: true,
                onPressed: widget.enabled ? _toggleTyping : null,
              ),
            ),
          ],
        );
      },
    );
  }
}
