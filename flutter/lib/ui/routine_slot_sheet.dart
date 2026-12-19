part of 'routine_edit_page.dart';

class _SlotBounds {
  const _SlotBounds({
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.label,
  });

  final int value;
  final int min;
  final int max;
  final int step;
  final String label;
}

/// A card as tall as its contents, whose top starts at the tapped row.
class _AnchoredSlotEditor extends StatelessWidget {
  const _AnchoredSlotEditor({required this.anchorTop, required this.child});

  final double anchorTop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final media = MediaQuery.sizeOf(context);
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : media.width;
        final fullHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : media.height;
        const topLimit = 16.0;
        final bottomLimit = fullHeight - 16;
        return SizedBox(
          width: width,
          height: fullHeight,
          child: CustomSingleChildLayout(
            delegate: _SlotAnchorDelegate(
              anchorTop: anchorTop,
              topLimit: topLimit,
              bottomLimit: bottomLimit,
              maxHeight: bottomLimit - topLimit,
            ),
            child: Material(
              color: context.mending.paper,
              elevation: 8,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class _SlotAnchorDelegate extends SingleChildLayoutDelegate {
  const _SlotAnchorDelegate({
    required this.anchorTop,
    required this.topLimit,
    required this.bottomLimit,
    required this.maxHeight,
  });

  final double anchorTop;
  final double topLimit;
  final double bottomLimit;
  final double maxHeight;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final width = constraints.maxWidth - 32;
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: maxHeight,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    var top = anchorTop;
    if (top + childSize.height > bottomLimit) {
      top = bottomLimit - childSize.height;
    }
    if (top < topLimit) top = topLimit;
    return Offset(16, top);
  }

  @override
  bool shouldRelayout(_SlotAnchorDelegate oldDelegate) {
    return anchorTop != oldDelegate.anchorTop ||
        topLimit != oldDelegate.topLimit ||
        bottomLimit != oldDelegate.bottomLimit ||
        maxHeight != oldDelegate.maxHeight;
  }
}

class _SlotSheet extends StatefulWidget {
  const _SlotSheet({
    required this.routineId,
    required this.slotId,
    required this.boundsFor,
    required this.onApply,
    required this.onDelete,
    required this.onInfo,
  });

  final String routineId;
  final String slotId;
  final _SlotBounds? Function(RoutineSlot slot) boundsFor;
  final ValueChanged<RoutineSlot> onApply;
  final VoidCallback onDelete;
  final ValueChanged<MovementType> onInfo;

  @override
  State<_SlotSheet> createState() => _SlotSheetState();
}

class _SlotSheetState extends State<_SlotSheet> {
  RoutineSlot? _draft;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _draft ??= _saved();
  }

  RoutineSlot? _saved() {
    final routine = MendingScope.of(context).findRoutine(widget.routineId);
    if (routine == null) return null;
    for (final item in routine.slots) {
      if (item.id == widget.slotId) return item;
    }
    return null;
  }

  void _step(int direction) {
    final slot = _draft;
    if (slot == null) return;
    final bounds = widget.boundsFor(slot);
    if (bounds == null) return;
    final value = (bounds.value + direction * bounds.step).clamp(
      bounds.min,
      bounds.max,
    );
    if (value == bounds.value) return;
    _setLength(value);
  }

  void _setLength(int value) {
    final slot = _draft;
    if (slot == null) return;
    setState(() {
      _draft = slot.isRest
          ? slot.copyWith(seconds: value)
          : slot.copyWith(count: value);
    });
  }

  void _setTimed(bool timed) {
    final slot = _draft;
    if (slot == null || slot.isRest) return;
    final bounds = widget.boundsFor(slot);
    if (bounds == null) return;
    final model = MendingScope.of(context);
    final movement = model.catalog.find(slot.movementId!);
    if (movement == null) return;
    final current =
        slot.timed ?? effectiveTimed(movement, model.findExercise(movement.id));
    if (current == timed && slot.timed != null) return;
    final converted = timed
        ? ((bounds.value / holdStepSeconds).round() * holdStepSeconds).clamp(
            minRoutineSlotSeconds,
            routineSlotSecondsMax(bounds.value),
          )
        : bounds.value.clamp(1, maxReps);
    setState(() {
      _draft = slot.copyWith(count: converted, timed: timed);
    });
  }

  void _setSide(SlotSide side) {
    final slot = _draft;
    if (slot == null || slot.isRest) return;
    setState(() {
      _draft = slot.copyWith(side: slot.side == side ? null : side);
    });
  }

  Future<void> _typeValue() async {
    final slot = _draft;
    if (slot == null) return;
    final bounds = widget.boundsFor(slot);
    if (bounds == null) return;
    final model = MendingScope.of(context);
    final movement = slot.movementId == null
        ? null
        : model.catalog.find(slot.movementId!);
    final timed =
        slot.isRest ||
        (movement != null &&
            (slot.timed ??
                effectiveTimed(movement, model.findExercise(movement.id))));
    final ink = context.mending.ink;
    final next = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        final field = TextEditingController(text: '${bounds.value}');
        return AlertDialog(
          content: TextField(
            key: const Key('slot-duration-field'),
            controller: field,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              hintText: timed ? '90 or 1:30' : 'Reps',
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: stadiumOutline(ink),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              key: const Key('slot-duration-save'),
              onPressed: () {
                final parsed = parseSlotTime(field.text);
                Navigator.of(dialogContext).pop(parsed);
              },
              style: stadiumOutline(ink),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    if (next == null || !mounted) return;
    final value = next.clamp(bounds.min, bounds.max);
    if (value == bounds.value) return;
    _setLength(value);
  }

  @override
  Widget build(BuildContext context) {
    final slot = _draft;
    final model = MendingScope.of(context);
    final bounds = slot == null ? null : widget.boundsFor(slot);
    final movement = slot?.movementId == null
        ? null
        : model.catalog.find(slot!.movementId!);
    final exercise = movement == null ? null : model.findExercise(movement.id);
    final timed =
        slot != null &&
        !slot.isRest &&
        movement != null &&
        (slot.timed ?? effectiveTimed(movement, exercise));
    final ink = context.mending.ink;
    final title = slot == null
        ? 'Exercise'
        : slot.isRest
        ? 'Rest'
        : movement?.name ?? 'Exercise';
    final seconds = bounds?.value;
    final counting = movement != null && !timed;
    final lengthLabel = counting ? 'Reps' : 'Duration';
    final lengthValue = seconds == null || !counting ? '' : '$seconds';
    final titleStyle = TextStyle(
      color: ink,
      fontSize: 22,
      fontWeight: FontWeight.w800,
    );
    final lineStyle = TextStyle(
      color: ink,
      fontSize: 22,
      fontWeight: FontWeight.w700,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _slotTitle(
            title: title,
            movement: movement,
            ink: ink,
            titleStyle: titleStyle,
          ),
          const SizedBox(height: 8),
          _DottedRule(color: ink.withValues(alpha: 0.35)),
          if (movement != null) ...[
            const SizedBox(height: 20),
            _slotType(timed: timed, ink: ink, lineStyle: lineStyle),
          ],
          const SizedBox(height: 20),
          _slotLength(
            counting: counting,
            lengthLabel: lengthLabel,
            lengthValue: lengthValue,
            seconds: seconds,
            bounds: bounds,
            ink: ink,
            lineStyle: lineStyle,
          ),
          if (slot != null && !slot.isRest) ...[
            const SizedBox(height: 20),
            _slotSide(slot: slot, ink: ink, lineStyle: lineStyle),
          ],
          const SizedBox(height: 40),
          _slotActions(ink: ink),
        ],
      ),
    );
  }

  Widget _slotTitle({
    required String title,
    required MovementType? movement,
    required Color ink,
    required TextStyle titleStyle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: Text(
                  title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: titleStyle,
                ),
              ),
              if (movement != null) ...[
                const SizedBox(width: 4),
                IconButton(
                  key: const Key('slot-info'),
                  tooltip: 'Exercise info',
                  onPressed: () => widget.onInfo(movement),
                  style: IconButton.styleFrom(
                    foregroundColor: ink,
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.info_outline, size: 28),
                ),
              ],
            ],
          ),
        ),
        IconButton(
          key: const Key('slot-close'),
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).pop(),
          style: IconButton.styleFrom(
            foregroundColor: ink,
            side: BorderSide(color: ink.withValues(alpha: 0.45)),
            shape: const CircleBorder(),
            fixedSize: const Size.square(36),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: EdgeInsets.zero,
          ),
          icon: const Icon(Icons.close, size: 20),
        ),
      ],
    );
  }

  Widget _slotType({
    required bool timed,
    required Color ink,
    required TextStyle lineStyle,
  }) {
    return Row(
      children: [
        Text('Type', style: lineStyle),
        const SizedBox(width: 8),
        Expanded(
          child: _DurationTypeButton(
            buttonKey: const Key('slot-type-time'),
            label: 'Time',
            selected: timed,
            ink: ink,
            onPressed: () => _setTimed(true),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _DurationTypeButton(
            buttonKey: const Key('slot-type-reps'),
            label: 'Reps',
            selected: !timed,
            ink: ink,
            onPressed: () => _setTimed(false),
          ),
        ),
      ],
    );
  }

  Widget _slotLength({
    required bool counting,
    required String lengthLabel,
    required String lengthValue,
    required int? seconds,
    required _SlotBounds? bounds,
    required Color ink,
    required TextStyle lineStyle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(lengthLabel, style: lineStyle),
        const SizedBox(height: 8),
        if (counting)
          _repsStepper(
            lengthValue: lengthValue,
            bounds: bounds,
            lineStyle: lineStyle,
          )
        else
          _SlotDurationEditor(
            seconds: seconds ?? 0,
            enabled: bounds != null,
            ink: ink,
            lineStyle: lineStyle,
            onChanged: _setLength,
          ),
      ],
    );
  }

  Widget _repsStepper({
    required String lengthValue,
    required _SlotBounds? bounds,
    required TextStyle lineStyle,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fitted = _stepperSlotWidth(context, lineStyle);
        final maxSlot = constraints.maxWidth - 128;
        final width = maxSlot < fitted ? maxSlot : fitted;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _HoldStep(
              buttonKey: const Key('slot-duration-remove'),
              tooltip: 'Less',
              icon: Icons.remove,
              onStep: bounds == null || bounds.value <= bounds.min
                  ? null
                  : () => _step(-1),
            ),
            SizedBox(
              width: width < 0 ? 0 : width,
              child: Center(
                child: GestureDetector(
                  key: const Key('slot-duration'),
                  onTap: bounds == null ? null : _typeValue,
                  child: Text(
                    lengthValue,
                    textAlign: TextAlign.center,
                    style: lineStyle,
                  ),
                ),
              ),
            ),
            _HoldStep(
              buttonKey: const Key('slot-duration-add'),
              tooltip: 'More',
              icon: Icons.add,
              onStep: bounds == null || bounds.value >= bounds.max
                  ? null
                  : () => _step(1),
            ),
          ],
        );
      },
    );
  }

  Widget _slotSide({
    required RoutineSlot slot,
    required Color ink,
    required TextStyle lineStyle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Which Side?', style: lineStyle),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final choice in SlotSide.values) ...[
              if (choice != SlotSide.both) const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  key: Key('slot-side-${choice.name}'),
                  onPressed: () => _setSide(choice),
                  style: stadiumOutline(ink).copyWith(
                    minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    textStyle: const WidgetStatePropertyAll(
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    side: WidgetStatePropertyAll(
                      BorderSide(
                        color: slot.side == choice
                            ? context.mending.blue
                            : ink.withValues(alpha: 0.45),
                        width: slot.side == choice ? 4 : 1,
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
    );
  }

  Widget _slotActions({required Color ink}) {
    return Row(
      children: [
        IconButton(
          key: const Key('slot-delete'),
          tooltip: 'Delete',
          onPressed: widget.onDelete,
          style: IconButton.styleFrom(
            foregroundColor: ink,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
          ),
          icon: const Icon(Icons.delete_outline, size: 24),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton(
            key: const Key('slot-cancel'),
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
            key: const Key('slot-apply'),
            onPressed: () {
              final current = _draft;
              if (current == null) return;
              widget.onApply(current);
            },
            style: FilledButton.styleFrom(
              backgroundColor: context.mending.blue,
              foregroundColor: Colors.white,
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
    );
  }
}

/// Minutes and seconds for a hold or a rest. The pencil opens typed fields.
class _SlotDurationEditor extends StatefulWidget {
  const _SlotDurationEditor({
    required this.seconds,
    required this.enabled,
    required this.ink,
    required this.lineStyle,
    required this.onChanged,
  });

  final int seconds;
  final bool enabled;
  final Color ink;
  final TextStyle lineStyle;
  final ValueChanged<int> onChanged;

  @override
  State<_SlotDurationEditor> createState() => _SlotDurationEditorState();
}

class _SlotDurationEditorState extends State<_SlotDurationEditor> {
  var _typing = false;
  var _minutes = 0;
  var _seconds = 0;
  var _showMax = false;
  Timer? _maxFlash;
  late final TextEditingController _minutesField;
  late final TextEditingController _secondsField;

  @override
  void initState() {
    super.initState();
    _readSeconds(widget.seconds);
    _minutesField = TextEditingController(text: '$_minutes');
    _secondsField = TextEditingController(text: '$_seconds');
  }

  @override
  void didUpdateWidget(_SlotDurationEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_typing || widget.seconds == oldWidget.seconds) return;
    _readSeconds(widget.seconds);
  }

  @override
  void dispose() {
    _maxFlash?.cancel();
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
    return Column(
      key: const Key('slot-duration'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _typing
                  ? _durationField(
                      fieldKey: const Key('slot-duration-minutes-field'),
                      controller: _minutesField,
                      suffix: 'min',
                      onChanged: _typeMinutes,
                    )
                  : _durationMenu(
                      buttonKey: const Key('slot-duration-minutes'),
                      tooltip: 'Minutes',
                      value: _minutes,
                      label: '$_minutes min',
                      values: _minuteChoices(_minutes),
                      itemLabel: (value) => '$value min',
                      onSelected: _pickMinutes,
                    ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _typing
                  ? _durationField(
                      fieldKey: const Key('slot-duration-seconds-field'),
                      controller: _secondsField,
                      suffix: 's',
                      onChanged: _typeSeconds,
                    )
                  : _durationMenu(
                      buttonKey: const Key('slot-duration-seconds'),
                      tooltip: 'Seconds',
                      value: _seconds,
                      label: '$_seconds s',
                      values: _secondChoices(_seconds),
                      itemLabel: (value) => '$value s',
                      onSelected: _pickSeconds,
                    ),
            ),
            const SizedBox(width: 8),
            CircleIconButton(
              buttonKey: const Key('slot-duration-edit'),
              tooltip: 'Type duration',
              icon: Icons.edit,
              compact: true,
              onPressed: widget.enabled && !_typing ? _startTyping : null,
            ),
          ],
        ),
        if (_showMax) ...[
          const SizedBox(height: 4),
          Text(
            'Max value',
            key: const Key('slot-duration-max'),
            textAlign: TextAlign.right,
            style: widget.lineStyle.copyWith(fontSize: 16),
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
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: StadiumBorder(
            side: BorderSide(color: widget.ink.withValues(alpha: 0.45)),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: widget.lineStyle,
                ),
              ),
              Icon(Icons.arrow_drop_down_rounded, color: widget.ink, size: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _durationField({
    required Key fieldKey,
    required TextEditingController controller,
    required String suffix,
    required ValueChanged<String> onChanged,
  }) {
    return TextField(
      key: fieldKey,
      controller: controller,
      enabled: widget.enabled,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: widget.lineStyle,
      onChanged: onChanged,
      decoration: InputDecoration(
        isDense: true,
        suffixText: suffix,
        suffixStyle: widget.lineStyle,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide(color: widget.ink.withValues(alpha: 0.45)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide(color: widget.ink.withValues(alpha: 0.45)),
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
