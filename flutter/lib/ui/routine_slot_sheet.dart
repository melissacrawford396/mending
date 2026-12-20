part of 'routine_edit_page.dart';

/// Height of Type, side, duration, reps, and weight pills on the slot sheet.
const _slotPillHeight = 40.0;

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

  void _setWeight(double? weight) {
    final slot = _draft;
    if (slot == null || slot.isRest) return;
    setState(() {
      _draft = slot.copyWith(weight: weight);
    });
  }

  void _setSets(int sets) {
    final slot = _draft;
    if (slot == null || slot.isRest) return;
    final next = sets.clamp(1, maxSlotSets);
    setState(() {
      _draft = slot.copyWith(
        sets: next,
        seconds: next >= 2
            ? (slot.seconds ?? defaultRestSeconds)
            : slot.seconds,
      );
    });
  }

  void _setSetRest(int seconds) {
    final slot = _draft;
    if (slot == null || slot.isRest) return;
    setState(() {
      _draft = slot.copyWith(seconds: seconds);
    });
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
    final titleStyle = TextStyle(
      color: ink,
      fontSize: 24,
      fontWeight: FontWeight.w800,
    );
    final headingStyle = TextStyle(
      color: ink,
      fontSize: 20,
      fontWeight: FontWeight.w700,
    );
    final fieldStyle = TextStyle(
      color: ink,
      fontSize: 20,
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
            _slotType(timed: timed, ink: ink, headingStyle: headingStyle),
          ],
          const SizedBox(height: 20),
          _slotLength(
            counting: counting,
            lengthLabel: lengthLabel,
            seconds: seconds,
            bounds: bounds,
            ink: ink,
            headingStyle: headingStyle,
            fieldStyle: fieldStyle,
          ),
          if (slot != null && !slot.isRest) ...[
            const SizedBox(height: 20),
            _slotSide(slot: slot, ink: ink, headingStyle: headingStyle),
            const SizedBox(height: 20),
            _slotWeight(
              slot: slot,
              unit: model.weightUnit,
              ink: ink,
              headingStyle: headingStyle,
              fieldStyle: fieldStyle,
            ),
            const SizedBox(height: 20),
            _slotSets(
              slot: slot,
              ink: ink,
              headingStyle: headingStyle,
              fieldStyle: fieldStyle,
            ),
            if (slot.setCount >= 2) ...[
              const SizedBox(height: 20),
              _slotSetRest(
                slot: slot,
                ink: ink,
                headingStyle: headingStyle,
                fieldStyle: fieldStyle,
              ),
            ],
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
    required TextStyle headingStyle,
  }) {
    return Row(
      children: [
        Text('Type', style: headingStyle),
        const SizedBox(width: 8),
        Expanded(
          child: _DurationTypeButton(
            buttonKey: const Key('slot-type-time'),
            label: 'Time',
            selected: timed,
            ink: ink,
            fontSize: 20,
            height: _slotPillHeight,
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
            fontSize: 20,
            height: _slotPillHeight,
            onPressed: () => _setTimed(false),
          ),
        ),
      ],
    );
  }

  Widget _slotLength({
    required bool counting,
    required String lengthLabel,
    required int? seconds,
    required _SlotBounds? bounds,
    required Color ink,
    required TextStyle headingStyle,
    required TextStyle fieldStyle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(lengthLabel, style: headingStyle),
        const SizedBox(height: 8),
        if (counting)
          _SlotRepsEditor(
            reps: bounds?.value ?? 1,
            min: bounds?.min ?? 1,
            max: bounds?.max ?? maxReps,
            enabled: bounds != null,
            ink: ink,
            lineStyle: fieldStyle,
            onChanged: _setLength,
          )
        else
          _SlotDurationEditor(
            seconds: seconds ?? 0,
            enabled: bounds != null,
            ink: ink,
            lineStyle: fieldStyle,
            onChanged: _setLength,
          ),
      ],
    );
  }

  Widget _slotSide({
    required RoutineSlot slot,
    required Color ink,
    required TextStyle headingStyle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Which Side?', style: headingStyle),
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
                    minimumSize: const WidgetStatePropertyAll(
                      Size(0, _slotPillHeight),
                    ),
                    maximumSize: const WidgetStatePropertyAll(
                      Size(double.infinity, _slotPillHeight),
                    ),
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.standard,
                    textStyle: const WidgetStatePropertyAll(
                      TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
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

  Widget _slotWeight({
    required RoutineSlot slot,
    required WeightUnit unit,
    required Color ink,
    required TextStyle headingStyle,
    required TextStyle fieldStyle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Weight', style: headingStyle),
        const SizedBox(height: 8),
        _SlotWeightEditor(
          kg: slot.weight,
          unit: unit,
          ink: ink,
          lineStyle: fieldStyle,
          onChanged: _setWeight,
        ),
      ],
    );
  }

  Widget _slotSets({
    required RoutineSlot slot,
    required Color ink,
    required TextStyle headingStyle,
    required TextStyle fieldStyle,
  }) {
    return Row(
      children: [
        Text('Sets', style: headingStyle),
        const SizedBox(width: 10),
        Text(
          '${slot.setCount}',
          key: const Key('slot-sets'),
          style: fieldStyle.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(width: 16),
        CircleIconButton(
          buttonKey: const Key('slot-sets-remove'),
          tooltip: 'Fewer sets',
          icon: Icons.remove,
          compact: true,
          onPressed: slot.setCount <= 1
              ? null
              : () => _setSets(slot.setCount - 1),
        ),
        const SizedBox(width: 12),
        CircleIconButton(
          buttonKey: const Key('slot-sets-add'),
          tooltip: 'More sets',
          icon: Icons.add,
          compact: true,
          onPressed: slot.setCount >= maxSlotSets
              ? null
              : () => _setSets(slot.setCount + 1),
        ),
      ],
    );
  }

  Widget _slotSetRest({
    required RoutineSlot slot,
    required Color ink,
    required TextStyle headingStyle,
    required TextStyle fieldStyle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Rest', style: headingStyle),
        const SizedBox(height: 8),
        _SlotDurationEditor(
          keyPrefix: 'slot-set-rest',
          seconds: slot.restSeconds,
          enabled: true,
          ink: ink,
          lineStyle: fieldStyle,
          onChanged: _setSetRest,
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
                TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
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
                fontSize: 20,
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
  void didUpdateWidget(_SlotDurationEditor oldWidget) {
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
              child: _typing
                  ? TapRegion(
                      groupId: _fieldGroup,
                      onTapOutside: (_) => _stopTyping(),
                      child: _durationField(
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
            const SizedBox(width: 8),
            Expanded(
              child: _typing
                  ? TapRegion(
                      groupId: _fieldGroup,
                      onTapOutside: (_) => _stopTyping(),
                      child: _durationField(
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
        height: _slotPillHeight,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: StadiumBorder(
              side: BorderSide(color: widget.ink.withValues(alpha: 0.45)),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: widget.lineStyle,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Icon(
                    Icons.arrow_drop_down_rounded,
                    color: widget.ink,
                    size: 24,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _durationField({
    required Key fieldKey,
    required TextEditingController controller,
    required FocusNode focusNode,
    required String suffix,
    required ValueChanged<String> onChanged,
  }) {
    return SizedBox(
      height: _slotPillHeight,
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
        decoration: InputDecoration(
          isDense: true,
          suffixText: suffix,
          suffixStyle: widget.lineStyle,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: BorderSide(color: widget.ink.withValues(alpha: 0.45)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: BorderSide(color: widget.ink.withValues(alpha: 0.45)),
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
class _SlotRepsEditor extends StatefulWidget {
  const _SlotRepsEditor({
    required this.reps,
    required this.min,
    required this.max,
    required this.enabled,
    required this.ink,
    required this.lineStyle,
    required this.onChanged,
  });

  final int reps;
  final int min;
  final int max;
  final bool enabled;
  final Color ink;
  final TextStyle lineStyle;
  final ValueChanged<int> onChanged;

  @override
  State<_SlotRepsEditor> createState() => _SlotRepsEditorState();
}

class _SlotRepsEditorState extends State<_SlotRepsEditor> {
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
  void didUpdateWidget(_SlotRepsEditor oldWidget) {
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

  @override
  Widget build(BuildContext context) {
    const pillRadius = BorderRadius.all(Radius.circular(999));
    return LayoutBuilder(
      builder: (context, constraints) {
        final pillWidth = constraints.maxWidth * 0.5;
        return Row(
          key: const Key('slot-duration'),
          children: [
            SizedBox(
              width: pillWidth,
              height: _slotPillHeight,
              child: _typing
                  ? TapRegion(
                      groupId: _fieldGroup,
                      onTapOutside: (_) => _stopTyping(),
                      child: TextField(
                        key: const Key('slot-reps-field'),
                        controller: _field,
                        focusNode: _focus,
                        enabled: widget.enabled,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: widget.lineStyle,
                        textAlign: TextAlign.left,
                        textAlignVertical: TextAlignVertical.center,
                        onChanged: _typeReps,
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: pillRadius,
                            borderSide: BorderSide(
                              color: widget.ink.withValues(alpha: 0.45),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: pillRadius,
                            borderSide: BorderSide(
                              color: widget.ink.withValues(alpha: 0.45),
                            ),
                          ),
                        ),
                      ),
                    )
                  : GestureDetector(
                      onTap: widget.enabled ? _startTyping : null,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          shape: StadiumBorder(
                            side: BorderSide(
                              color: widget.ink.withValues(alpha: 0.45),
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '$_reps',
                              textAlign: TextAlign.left,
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
                buttonKey: const Key('slot-reps-edit'),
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

/// A typed weight in a pill.
class _SlotWeightEditor extends StatefulWidget {
  const _SlotWeightEditor({
    required this.kg,
    required this.unit,
    required this.ink,
    required this.lineStyle,
    required this.onChanged,
  });

  final double? kg;
  final WeightUnit unit;
  final Color ink;
  final TextStyle lineStyle;
  final ValueChanged<double?> onChanged;

  @override
  State<_SlotWeightEditor> createState() => _SlotWeightEditorState();
}

class _SlotWeightEditorState extends State<_SlotWeightEditor> {
  var _typing = false;
  late final TextEditingController _field;
  late final FocusNode _focus;
  final _fieldGroup = Object();

  @override
  void initState() {
    super.initState();
    _field = TextEditingController(text: _shownAmount());
    _focus = FocusNode()..addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(_SlotWeightEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_typing) return;
    if (widget.kg == oldWidget.kg && widget.unit == oldWidget.unit) return;
    _field.text = _shownAmount();
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocusChange)
      ..dispose();
    _field.dispose();
    super.dispose();
  }

  String _shownAmount() {
    final kg = widget.kg;
    if (kg == null) return '';
    return formatWeightAmount(amountFromKilograms(kg.abs(), widget.unit));
  }

  void _startTyping() {
    _field.text = _shownAmount();
    setState(() => _typing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_typing) return;
      _focus.requestFocus();
    });
  }

  void _stopTyping() {
    if (!_typing) return;
    _focus.unfocus();
    _commit(_field.text);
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

  void _typeWeight(String raw) {
    final typed = parseWeightAmount(raw);
    if (typed == null) {
      widget.onChanged(null);
      return;
    }
    widget.onChanged(kilogramsFrom(typed.abs(), widget.unit));
  }

  void _commit(String raw) {
    final typed = parseWeightAmount(raw);
    if (typed == null) {
      widget.onChanged(null);
      _field.text = '';
      return;
    }
    final amount = typed.abs();
    _field.text = formatWeightAmount(amount);
    widget.onChanged(kilogramsFrom(amount, widget.unit));
  }

  @override
  Widget build(BuildContext context) {
    const pillRadius = BorderRadius.all(Radius.circular(999));
    final shown = _shownAmount();
    return Row(
      key: const Key('slot-weight'),
      children: [
        Expanded(
          child: SizedBox(
            height: _slotPillHeight,
            child: _typing
                ? TapRegion(
                    groupId: _fieldGroup,
                    onTapOutside: (_) => _stopTyping(),
                    child: TextField(
                      key: const Key('slot-weight-field'),
                      controller: _field,
                      focusNode: _focus,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      style: widget.lineStyle,
                      textAlign: TextAlign.left,
                      textAlignVertical: TextAlignVertical.center,
                      onChanged: _typeWeight,
                      decoration: InputDecoration(
                        isDense: true,
                        suffixText: widget.unit.suffix,
                        suffixStyle: widget.lineStyle,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: pillRadius,
                          borderSide: BorderSide(
                            color: widget.ink.withValues(alpha: 0.45),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: pillRadius,
                          borderSide: BorderSide(
                            color: widget.ink.withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                    ),
                  )
                : GestureDetector(
                    onTap: _startTyping,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: StadiumBorder(
                          side: BorderSide(
                            color: widget.ink.withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            shown.isEmpty
                                ? widget.unit.suffix
                                : '$shown ${widget.unit.suffix}',
                            textAlign: TextAlign.left,
                            style: widget.lineStyle,
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 8),
        TapRegion(
          groupId: _fieldGroup,
          child: CircleIconButton(
            buttonKey: const Key('slot-weight-edit'),
            tooltip: 'Type weight',
            icon: Icons.edit,
            compact: true,
            onPressed: _toggleTyping,
          ),
        ),
      ],
    );
  }
}
