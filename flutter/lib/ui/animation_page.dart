import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/hold_look.dart';
import '../state/mending_scope.dart';
import 'theme.dart';

/// Fastest blink the screen can show. Unknown displays fall back to 60.
double screenRefreshRate(BuildContext context) {
  final rate = View.of(context).display.refreshRate;
  if (rate.isNaN || rate.isInfinite || rate < 1) return 60;
  return rate;
}

class AnimationPage extends StatefulWidget {
  const AnimationPage({super.key});

  @override
  State<AnimationPage> createState() => _AnimationPageState();
}

class _AnimationPageState extends State<AnimationPage> {
  HoldSettings? _draft;

  HoldSettings _saved() => MendingScope.of(context).hold;

  void _ensureDraft() {
    if (_draft != null) return;
    final saved = _saved();
    _draft = saved.copyWith(
      buttonPerSecond: nearestButtonSpeed(saved.buttonPerSecond),
    );
  }

  void _set(HoldSettings next) => setState(() => _draft = next);

  void _leave() => Navigator.of(context).pop();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ensureDraft();
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final draft = _draft!;
    final look = HoldLook.resolve(draft, dark: model.darkMode);
    final width = MediaQuery.sizeOf(context).width;
    final title = width < 600
        ? width * 0.055
        : (width * 0.022).clamp(18.0, 28.0);
    final gap = width * 0.04;

    void edit({
      required String name,
      required Color color,
      required bool text,
      required ValueChanged<Color> onChanged,
    }) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _ColorEditor(
            title: name,
            color: color,
            textColor: text ? color : look.text,
            grounds: text
                ? [
                    look.button,
                    look.buttonFlash,
                    look.background,
                    look.backgroundFlash,
                  ]
                : [color],
            textFollowsEdit: text,
            onChanged: onChanged,
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Animations')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(gap, gap * 0.5, gap, gap),
        children: [
          Text(
            'Done button',
            style: TextStyle(
              color: context.mending.ink,
              fontSize: title,
              fontWeight: FontWeight.w800,
            ),
          ),
          _ButtonSpeed(
            value: draft.buttonPerSecond,
            onChanged: (value) => _set(draft.copyWith(buttonPerSecond: value)),
          ),
          SizedBox(height: gap * 0.4),
          _ColorPair(
            first: _Swatch(
              key: const Key('button-color'),
              label: 'First',
              color: look.button,
              onTap: () => edit(
                name: 'Done button, first',
                color: look.button,
                text: false,
                onChanged: (value) =>
                    _set(_draft!.copyWith(buttonColor: colorHex(value))),
              ),
            ),
            second: _Swatch(
              key: const Key('button-flash'),
              label: 'Second',
              color: look.buttonFlash,
              onTap: () => edit(
                name: 'Done button, second',
                color: look.buttonFlash,
                text: false,
                onChanged: (value) =>
                    _set(_draft!.copyWith(buttonFlashColor: colorHex(value))),
              ),
            ),
          ),
          SizedBox(height: gap),
          Text(
            'Background',
            style: TextStyle(
              color: context.mending.ink,
              fontSize: title,
              fontWeight: FontWeight.w800,
            ),
          ),
          _SpeedControl(
            fieldKey: const Key('background-speed'),
            value: draft.backgroundPerSecond,
            maxRate: screenRefreshRate(context),
            onChanged: (value) =>
                _set(draft.copyWith(backgroundPerSecond: value)),
          ),
          SizedBox(height: gap * 0.4),
          _ColorPair(
            first: _Swatch(
              key: const Key('background-color'),
              label: 'First',
              color: look.background,
              onTap: () => edit(
                name: 'Background, first',
                color: look.background,
                text: false,
                onChanged: (value) =>
                    _set(_draft!.copyWith(backgroundColor: colorHex(value))),
              ),
            ),
            second: _Swatch(
              key: const Key('background-flash'),
              label: 'Second',
              color: look.backgroundFlash,
              onTap: () => edit(
                name: 'Background, second',
                color: look.backgroundFlash,
                text: false,
                onChanged: (value) => _set(
                  _draft!.copyWith(backgroundFlashColor: colorHex(value)),
                ),
              ),
            ),
          ),
          SizedBox(height: gap),
          Text(
            'Text',
            style: TextStyle(
              color: context.mending.ink,
              fontSize: title,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: gap * 0.3),
          Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.48,
              child: _Swatch(
                key: const Key('done-text-color'),
                label: 'Text',
                color: look.text,
                onTap: () => edit(
                  name: 'Text',
                  color: look.text,
                  text: true,
                  onChanged: (value) =>
                      _set(_draft!.copyWith(textColor: colorHex(value))),
                ),
              ),
            ),
          ),
          SizedBox(height: gap * 0.6),
          Text(
            'On your colors',
            style: TextStyle(
              color: context.mending.ink,
              fontWeight: FontWeight.w700,
              fontSize: title * 0.7,
            ),
          ),
          SizedBox(height: gap * 0.25),
          _Preview(label: 'Button', color: look.button, text: look.text),
          _Preview(
            label: 'Button flash',
            color: look.buttonFlash,
            text: look.text,
          ),
          _Preview(
            label: 'Background',
            color: look.background,
            text: look.text,
          ),
          _Preview(
            label: 'Background flash',
            color: look.backgroundFlash,
            text: look.text,
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(gap, gap * 0.3, gap, gap * 0.4),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('animation-cancel'),
                  onPressed: _leave,
                  child: const Text('Cancel'),
                ),
              ),
              SizedBox(width: gap),
              Expanded(
                child: FilledButton(
                  key: const Key('animation-apply'),
                  onPressed: () {
                    model.setHold(draft);
                    _leave();
                  },
                  child: const Text('Apply'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ButtonSpeed extends StatelessWidget {
  const _ButtonSpeed({required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final snapped = nearestButtonSpeed(value);
    final index = buttonSpeedStops.indexOf(snapped).toDouble();
    final width = MediaQuery.sizeOf(context).width;
    final note = width < 600
        ? width * 0.035
        : (width * 0.016).clamp(13.0, 18.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Slider(
          key: const Key('button-speed'),
          value: index,
          min: 0,
          max: (buttonSpeedStops.length - 1).toDouble(),
          divisions: buttonSpeedStops.length - 1,
          onChanged: (next) => onChanged(buttonSpeedStops[next.round()]),
        ),
        Text(
          buttonSpeedLabel(snapped),
          style: TextStyle(
            color: context.mending.ink,
            fontWeight: FontWeight.w700,
            fontSize: note,
          ),
        ),
      ],
    );
  }
}

class _ColorPair extends StatelessWidget {
  const _ColorPair({required this.first, required this.second});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    final gap = MediaQuery.sizeOf(context).width * 0.04;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        SizedBox(width: gap),
        Expanded(child: second),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final labelSize = width < 600
        ? width * 0.035
        : (width * 0.016).clamp(13.0, 18.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1.7,
          child: Material(
            color: color,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(width * 0.02),
              side: BorderSide(
                color: context.mending.ink.withValues(alpha: 0.25),
              ),
            ),
            child: InkWell(onTap: onTap),
          ),
        ),
        SizedBox(height: width * 0.015),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.mending.ink, fontSize: labelSize),
        ),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.label,
    required this.color,
    required this.text,
  });

  final String label;
  final Color color;
  final Color text;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final font = width < 600 ? width * 0.045 : (width * 0.02).clamp(16.0, 28.0);
    return Padding(
      padding: EdgeInsets.only(bottom: width * 0.02),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: TextStyle(
              color: context.mending.ink.withValues(alpha: 0.72),
              fontSize: font * 0.55,
            ),
          ),
          ColoredBox(
            color: color,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: width * 0.02),
              child: Text(
                'text',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: text,
                  fontSize: font,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpeedControl extends StatefulWidget {
  const _SpeedControl({
    required this.fieldKey,
    required this.value,
    required this.maxRate,
    required this.onChanged,
  });

  final Key fieldKey;
  final double value;
  final double maxRate;
  final ValueChanged<double> onChanged;

  @override
  State<_SpeedControl> createState() => _SpeedControlState();
}

class _SpeedControlState extends State<_SpeedControl> {
  late final TextEditingController _controller;
  late final FocusNode _focus;
  var _maxed = false;

  double get _shown => widget.value.clamp(0, widget.maxRate).toDouble();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _format(_shown));
    _focus = FocusNode();
  }

  @override
  void didUpdateWidget(_SpeedControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value) return;
    if (widget.value < widget.maxRate - 0.001) _maxed = false;
    if (!_focus.hasFocus) _controller.text = _format(_shown);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _commit() {
    final typed = double.tryParse(_controller.text.trim());
    if (typed == null) {
      _controller.text = _format(_shown);
      return;
    }
    if (typed > widget.maxRate) {
      setState(() => _maxed = true);
      _controller.text = _format(widget.maxRate);
      widget.onChanged(widget.maxRate);
      return;
    }
    final next = typed < 0 ? 0.0 : typed;
    setState(() => _maxed = false);
    _controller.text = _format(next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final note = width < 600
        ? width * 0.035
        : (width * 0.016).clamp(13.0, 18.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              flex: 5,
              child: Slider(
                value: _shown,
                min: 0,
                max: widget.maxRate,
                onChanged: (value) {
                  setState(() => _maxed = false);
                  widget.onChanged(value);
                },
              ),
            ),
            Expanded(
              flex: 2,
              child: TextField(
                key: widget.fieldKey,
                controller: _controller,
                focusNode: _focus,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                textAlign: TextAlign.center,
                style: TextStyle(color: context.mending.ink),
                decoration: const InputDecoration(isDense: true),
                onTapOutside: (_) => _commit(),
                onSubmitted: (_) => _commit(),
              ),
            ),
          ],
        ),
        Text(
          _maxed ? 'Maxed Out' : _pace(_shown),
          style: TextStyle(
            color: context.mending.ink,
            fontWeight: FontWeight.w700,
            fontSize: note,
          ),
        ),
      ],
    );
  }
}

String _format(double value) {
  if ((value - value.round()).abs() < 0.001) return value.round().toString();
  return value.toStringAsFixed(2);
}

String _pace(double perSecond) {
  if (perSecond <= 0) return 'Steady';
  if ((perSecond - 1).abs() < 0.05) return 'Every second';
  if (perSecond < 1) {
    return 'Every ${(1 / perSecond).toStringAsFixed(1)} s';
  }
  return '${_format(perSecond)} times a second';
}

class _ColorEditor extends StatefulWidget {
  const _ColorEditor({
    required this.title,
    required this.color,
    required this.textColor,
    required this.grounds,
    required this.textFollowsEdit,
    required this.onChanged,
  });

  final String title;
  final Color color;
  final Color textColor;
  final List<Color> grounds;
  final bool textFollowsEdit;
  final ValueChanged<Color> onChanged;

  @override
  State<_ColorEditor> createState() => _ColorEditorState();
}

class _ColorEditorState extends State<_ColorEditor> {
  late int _red;
  late int _green;
  late int _blue;
  late final TextEditingController _hex;
  late final FocusNode _focus;

  @override
  void initState() {
    super.initState();
    final argb = widget.color.toARGB32();
    _red = (argb >> 16) & 0xFF;
    _green = (argb >> 8) & 0xFF;
    _blue = argb & 0xFF;
    _hex = TextEditingController(text: colorHex(widget.color));
    _focus = FocusNode();
  }

  @override
  void dispose() {
    _hex.dispose();
    _focus.dispose();
    super.dispose();
  }

  Color get _color => Color.fromARGB(255, _red, _green, _blue);

  void _publish() {
    final next = _color;
    _hex.text = colorHex(next);
    widget.onChanged(next);
  }

  void _commitHex() {
    final parsed = tryParseHex(_hex.text);
    if (parsed == null) {
      _hex.text = colorHex(_color);
      return;
    }
    final argb = parsed.toARGB32();
    setState(() {
      _red = (argb >> 16) & 0xFF;
      _green = (argb >> 8) & 0xFF;
      _blue = argb & 0xFF;
    });
    _hex.text = colorHex(parsed);
    widget.onChanged(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final gap = width * 0.04;
    final font = width < 600 ? width * 0.045 : (width * 0.02).clamp(16.0, 28.0);
    final ink = context.mending.ink;
    final sampleText = widget.textFollowsEdit ? _color : widget.textColor;
    final grounds = widget.textFollowsEdit ? widget.grounds : [_color];
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: ListView(
        padding: EdgeInsets.all(gap),
        children: [
          for (final ground in grounds)
            Padding(
              padding: EdgeInsets.only(bottom: gap * 0.4),
              child: ColoredBox(
                color: ground,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: gap * 0.6),
                  child: Text(
                    'text',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: sampleText,
                      fontSize: font,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          TextField(
            key: const Key('color-hex'),
            controller: _hex,
            focusNode: _focus,
            textCapitalization: TextCapitalization.characters,
            style: TextStyle(color: ink, fontSize: font * 0.7),
            decoration: const InputDecoration(labelText: 'Hex'),
            onTapOutside: (_) => _commitHex(),
            onSubmitted: (_) => _commitHex(),
          ),
          _Channel(
            name: 'Red',
            value: _red,
            onChanged: (value) => setState(() {
              _red = value;
              _publish();
            }),
          ),
          _Channel(
            name: 'Green',
            value: _green,
            onChanged: (value) => setState(() {
              _green = value;
              _publish();
            }),
          ),
          _Channel(
            name: 'Blue',
            value: _blue,
            onChanged: (value) => setState(() {
              _blue = value;
              _publish();
            }),
          ),
        ],
      ),
    );
  }
}

class _Channel extends StatelessWidget {
  const _Channel({
    required this.name,
    required this.value,
    required this.onChanged,
  });

  final String name;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final font = width < 600 ? width * 0.04 : (width * 0.018).clamp(14.0, 22.0);
    return Row(
      children: [
        SizedBox(
          width: width * 0.18,
          child: Text(
            name,
            style: TextStyle(color: context.mending.ink, fontSize: font),
          ),
        ),
        Expanded(
          child: Slider(
            key: Key('color-${name.toLowerCase()}'),
            value: value.toDouble(),
            max: 255,
            label: '$value',
            onChanged: (next) => onChanged(next.round()),
          ),
        ),
        Text(
          '$value',
          style: TextStyle(color: context.mending.ink, fontSize: font),
        ),
      ],
    );
  }
}
