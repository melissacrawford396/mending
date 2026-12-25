part of 'page.dart';

/// Light blue-grey for the Sets pill outline and the minus and plus ends.
Color _slotSetsFill(BuildContext context) {
  final colors = context.mending;
  final mutedBlue = Color.lerp(colors.blue, paletteGrey, paletteMutedBlueMix)!;
  return Color.lerp(colors.paper, mutedBlue, paletteSetsFillMix)!;
}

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
    required this.onCopy,
    required this.onInfo,
  });

  final String routineId;
  final String slotId;
  final _SlotBounds? Function(RoutineSlot slot) boundsFor;
  final ValueChanged<RoutineSlot> onApply;
  final VoidCallback onDelete;
  final ValueChanged<RoutineSlot> onCopy;
  final ValueChanged<MovementType> onInfo;

  @override
  State<_SlotSheet> createState() => _SlotSheetState();
}

/// First reps shown after switching a hold to counts.
const _defaultTypeReps = 10;

/// First seconds shown after switching counts to a hold.
const _defaultTypeSeconds = 30;

class _SlotSheetState extends State<_SlotSheet> {
  RoutineSlot? _draft;
  var _timeSeconds = _defaultTypeSeconds;
  var _repCount = _defaultTypeReps;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_draft != null) return;
    _draft = _saved();
    _seedLengths();
  }

  RoutineSlot? _saved() {
    final routine = MendingScope.of(context).findRoutine(widget.routineId);
    if (routine == null) return null;
    for (final item in routine.slots) {
      if (item.id == widget.slotId) return item;
    }
    return null;
  }

  void _seedLengths() {
    final slot = _draft;
    if (slot == null || slot.isRest) return;
    final timed = _slotTimed(slot);
    final bounds = widget.boundsFor(slot);
    if (timed == null || bounds == null) return;
    if (timed) {
      _timeSeconds = bounds.value;
      _repCount = _defaultTypeReps;
    } else {
      _repCount = bounds.value;
      _timeSeconds = _defaultTypeSeconds;
    }
  }

  bool? _slotTimed(RoutineSlot slot) {
    if (slot.isRest || slot.movementId == null) return null;
    final model = MendingScope.of(context);
    final movement = model.catalog.find(slot.movementId!);
    if (movement == null) return null;
    return slot.timed ??
        effectiveTimed(movement, model.findExercise(movement.id));
  }

  void _rememberLength(RoutineSlot slot, int value) {
    final timed = _slotTimed(slot);
    if (timed == true) {
      _timeSeconds = value;
    } else if (timed == false) {
      _repCount = value;
    }
  }

  void _setLength(int value) {
    final slot = _draft;
    if (slot == null) return;
    setState(() {
      if (slot.isRest) {
        _draft = slot.copyWith(seconds: value);
      } else {
        _rememberLength(slot, value);
        _draft = slot.copyWith(count: value);
      }
    });
  }

  void _setTimed(bool timed) {
    final slot = _draft;
    if (slot == null || slot.isRest) return;
    final bounds = widget.boundsFor(slot);
    if (bounds == null) return;
    final current = _slotTimed(slot);
    if (current == null) return;
    if (current == timed && slot.timed != null) return;
    _rememberLength(slot, bounds.value);
    setState(() {
      _draft = slot.copyWith(
        count: timed ? _timeSeconds : _repCount,
        timed: timed,
      );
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
      fontSize: 22,
      fontWeight: FontWeight.w800,
    );
    final headingStyle = TextStyle(
      color: ink,
      fontSize: 18,
      fontWeight: FontWeight.w700,
    );
    final fieldStyle = TextStyle(
      color: ink,
      fontSize: 18,
      fontWeight: FontWeight.w700,
    );
    final labelWidth = exerciseHeadingWidth(context, headingStyle);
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
          _DottedRule(color: ink.withValues(alpha: paletteFaintLine)),
          if (movement != null) ...[
            const SizedBox(height: 20),
            ExerciseTypeControl(
              timed: timed,
              ink: ink,
              headingStyle: headingStyle,
              labelWidth: labelWidth,
              timeKey: const Key('slot-type-time'),
              repsKey: const Key('slot-type-reps'),
              onTimed: _setTimed,
            ),
          ],
          const SizedBox(height: 20),
          ExerciseLengthControl(
            counting: counting,
            lengthLabel: lengthLabel,
            lengthLabelKey: const Key('slot-length-label'),
            labelWidth: labelWidth,
            value: seconds ?? (counting ? 1 : 0),
            min: bounds?.min ?? (counting ? 1 : 0),
            max: bounds?.max ?? (counting ? maxReps : 0),
            enabled: bounds != null,
            ink: ink,
            headingStyle: headingStyle,
            fieldStyle: fieldStyle,
            onChanged: _setLength,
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
              labelWidth: labelWidth,
            ),
            const SizedBox(height: 20),
            _slotSets(
              slot: slot,
              headingStyle: headingStyle,
              fieldStyle: fieldStyle,
            ),
            const SizedBox(height: 20),
            Visibility(
              key: const Key('slot-set-rest-space'),
              visible: slot.setCount >= 2,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: _slotSetRest(
                slot: slot,
                ink: ink,
                headingStyle: headingStyle,
                fieldStyle: fieldStyle,
                labelWidth: labelWidth,
              ),
            ),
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
            side: BorderSide(color: ink.withValues(alpha: paletteAlpha45)),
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
        ExerciseSegmented(
          ink: ink,
          segments: [
            for (final choice in SlotSide.values)
              ExerciseSegment(
                buttonKey: Key('slot-side-${choice.name}'),
                label: choice.label,
                selected: slot.side == choice,
                onPressed: () => _setSide(choice),
              ),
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
    required double labelWidth,
  }) {
    return Row(
      children: [
        SizedBox(
          width: labelWidth,
          child: Text(
            'Weight',
            key: const Key('slot-weight-label'),
            style: headingStyle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SlotWeightEditor(
            kg: slot.weight,
            unit: unit,
            ink: ink,
            lineStyle: fieldStyle,
            onChanged: _setWeight,
          ),
        ),
      ],
    );
  }

  Widget _slotSets({
    required RoutineSlot slot,
    required TextStyle headingStyle,
    required TextStyle fieldStyle,
  }) {
    final outline = _slotSetsFill(context);
    return Row(
      children: [
        Text('Sets', style: headingStyle),
        const SizedBox(width: 8),
        Expanded(
          child: SizedBox(
            height: exercisePillHeight,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: StadiumBorder(side: BorderSide(color: outline)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(exercisePillHeight / 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SlotTubeIcon(
                      buttonKey: const Key('slot-sets-remove'),
                      tooltip: 'Fewer sets',
                      icon: Icons.remove,
                      onPressed: slot.setCount <= 1
                          ? null
                          : () => _setSets(slot.setCount - 1),
                    ),
                    Container(width: 1, color: outline),
                    Expanded(
                      child: Center(
                        child: Text(
                          '${slot.setCount}',
                          key: const Key('slot-sets'),
                          style: fieldStyle.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    Container(width: 1, color: outline),
                    _SlotTubeIcon(
                      buttonKey: const Key('slot-sets-add'),
                      tooltip: 'More sets',
                      icon: Icons.add,
                      onPressed: slot.setCount >= maxSlotSets
                          ? null
                          : () => _setSets(slot.setCount + 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _slotSetRest({
    required RoutineSlot slot,
    required Color ink,
    required TextStyle headingStyle,
    required TextStyle fieldStyle,
    required double labelWidth,
  }) {
    return Row(
      children: [
        SizedBox(
          width: labelWidth,
          child: Text(
            'Rest',
            key: const Key('slot-rest-label'),
            style: headingStyle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ExerciseDurationEditor(
            keyPrefix: 'slot-set-rest',
            seconds: slot.restSeconds,
            enabled: true,
            ink: ink,
            lineStyle: fieldStyle,
            onChanged: _setSetRest,
          ),
        ),
      ],
    );
  }

  Widget _slotActions({required Color ink}) {
    final canCopy = _draft != null && !_draft!.isRest;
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
        if (canCopy) ...[
          const SizedBox(width: 8),
          IconButton(
            key: const Key('slot-copy'),
            tooltip: 'Copy',
            onPressed: () {
              final current = _draft;
              if (current == null || current.isRest) return;
              widget.onCopy(current);
            },
            style: IconButton.styleFrom(
              foregroundColor: ink,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
            ),
            icon: const Icon(Icons.copy_outlined, size: 24),
          ),
        ],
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
                TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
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
              foregroundColor: paletteWhite,
              shape: const StadiumBorder(),
              minimumSize: const Size(0, 40),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              textStyle: const TextStyle(
                fontSize: 18,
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

  double _weightFieldWidth(BuildContext context) {
    final digits = _field.text.isEmpty ? '0' : _field.text;
    final painter = TextPainter(
      text: TextSpan(text: digits, style: widget.lineStyle),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    return painter.width.ceilToDouble() + 8;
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
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_typing) return;
      if (_focus.hasFocus) return;
      _stopTyping();
    });
  }

  void _typeWeight(String raw) {
    setState(() {});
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
    final shown = _shownAmount();
    return LayoutBuilder(
      builder: (context, constraints) {
        final pillWidth = constraints.maxWidth * 0.5;
        return Row(
          key: const Key('slot-weight'),
          children: [
            SizedBox(
              key: const Key('slot-weight-pill'),
              width: pillWidth,
              height: exercisePillHeight,
              child: _typing
                  ? TapRegion(
                      groupId: _fieldGroup,
                      onTapOutside: (_) => _stopTyping(),
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          shape: StadiumBorder(
                            side: BorderSide(
                              color: context.mending.blue,
                              width: 2,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: _weightFieldWidth(context),
                                    child: TextField(
                                      key: const Key('slot-weight-field'),
                                      controller: _field,
                                      focusNode: _focus,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      inputFormatters: [
                                        FilteringTextInputFormatter.allow(
                                          RegExp(r'[0-9.]'),
                                        ),
                                      ],
                                      style: widget.lineStyle,
                                      textAlign: TextAlign.left,
                                      textAlignVertical:
                                          TextAlignVertical.center,
                                      onChanged: _typeWeight,
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        border: InputBorder.none,
                                        contentPadding: EdgeInsets.zero,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    _field.text.isEmpty
                                        ? widget.unit.suffix
                                        : ' ${widget.unit.suffix}',
                                    style: widget.lineStyle,
                                  ),
                                ],
                              ),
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
                              color: widget.ink.withValues(
                                alpha: paletteAlpha45,
                              ),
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
            const Spacer(),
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
      },
    );
  }
}

/// Minus or plus on the end of the Sets tube.
class _SlotTubeIcon extends StatelessWidget {
  const _SlotTubeIcon({
    required this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final Key buttonKey;
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.mending;
    final fill = _slotSetsFill(context);
    return SizedBox(
      width: 48,
      height: exercisePillHeight,
      child: IconButton(
        key: buttonKey,
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        style: IconButton.styleFrom(
          backgroundColor: fill,
          foregroundColor: colors.ink,
          disabledBackgroundColor: fill.withValues(alpha: paletteAlpha45),
          disabledForegroundColor: colors.ink.withValues(
            alpha: paletteFaintLine,
          ),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: EdgeInsets.zero,
          minimumSize: const Size(48, exercisePillHeight),
          maximumSize: const Size(48, exercisePillHeight),
          fixedSize: const Size(48, exercisePillHeight),
          shape: const RoundedRectangleBorder(),
        ),
      ),
    );
  }
}
