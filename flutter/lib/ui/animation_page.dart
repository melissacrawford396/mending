import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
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

class _AnimationPageState extends State<AnimationPage>
    with SingleTickerProviderStateMixin {
  HoldSettings? _draft;
  late final Ticker _ticker;
  var _playing = false;
  var _buttonPhase = 0.0;
  var _backgroundPhase = 0.0;
  Duration? _lastTick;

  HoldSettings _saved() => MendingScope.of(context).hold;

  void _ensureDraft() {
    _draft ??= _saved();
  }

  void _set(HoldSettings next) => setState(() => _draft = next);

  void _leave() => Navigator.of(context).pop();

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ensureDraft();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final last = _lastTick ?? elapsed;
    final seconds = (elapsed - last).inMicroseconds / 1000000;
    _lastTick = elapsed;
    final draft = _draft;
    if (draft == null) return;
    setState(() {
      _buttonPhase += seconds * draft.buttonPerSecond;
      _backgroundPhase += seconds * draft.backgroundPerSecond;
    });
  }

  void _togglePlay() {
    setState(() {
      if (_playing) {
        _playing = false;
        _ticker.stop();
        _buttonPhase = 0;
        _backgroundPhase = 0;
        _lastTick = null;
        return;
      }
      _playing = true;
      _lastTick = null;
      _ticker.start();
    });
  }

  double _wave(double phase, double perSecond) {
    if (!_playing || perSecond <= 0) return 0;
    return (math.sin(phase * math.pi * 2) + 1) / 2;
  }

  void _applyColor({
    required Color value,
    required Color fallback,
    required HoldSettings Function(String? hex) write,
  }) {
    final same =
        (value.toARGB32() & 0xFFFFFF) == (fallback.toARGB32() & 0xFFFFFF);
    _set(write(same ? null : colorHex(value)));
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final draft = _draft!;
    final look = HoldLook.resolve(draft, dark: model.darkMode);
    final dark = model.darkMode;
    final width = MediaQuery.sizeOf(context).width;
    final title = width < 600
        ? width * 0.055
        : (width * 0.022).clamp(18.0, 28.0);
    final gap = width * 0.04;
    final buttonWave = _wave(_buttonPhase, draft.buttonPerSecond);
    final backgroundWave = _wave(_backgroundPhase, draft.backgroundPerSecond);

    void edit({
      required String name,
      required Color color,
      required Color fallback,
      required bool text,
      required Color shown,
      required HoldSettings Function(String? hex) write,
    }) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _ColorEditor(
            title: name,
            color: color,
            fallback: fallback,
            textColor: text ? color : shown,
            grounds: text
                ? [
                    look.button,
                    look.buttonFlash,
                    look.background,
                    look.backgroundFlash,
                  ]
                : [color],
            textFollowsEdit: text,
            onApply: (value) =>
                _applyColor(value: value, fallback: fallback, write: write),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Colors')),
      body: ListView(
        key: const Key('colors-list'),
        padding: EdgeInsets.fromLTRB(gap, gap * 0.5, gap, gap),
        children: [
          Text(
            'Animations',
            style: TextStyle(
              color: context.mending.ink,
              fontSize: title,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: gap * 0.35),
          Text(
            'Done button',
            style: TextStyle(
              color: context.mending.ink,
              fontSize: title,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: gap * 0.35),
          _ColorPair(
            first: _ColorBox(
              fillKey: const Key('button-color-fill'),
              caption: 'color 1',
              fill: Color.lerp(look.button, look.buttonFlash, buttonWave)!,
              onTap: () => edit(
                name: 'Color 1',
                color: look.button,
                fallback: dark ? HoldLook.darkButton : HoldLook.lightButton,
                text: false,
                shown: look.text,
                write: (hex) => _draft!.copyWith(buttonColor: hex),
              ),
            ),
            second: _ColorBox(
              fillKey: const Key('button-flash-fill'),
              caption: 'color 2',
              fill: Color.lerp(look.buttonFlash, look.button, buttonWave)!,
              onTap: () => edit(
                name: 'Color 2',
                color: look.buttonFlash,
                fallback: dark
                    ? HoldLook.darkButtonFlash
                    : HoldLook.lightButtonFlash,
                text: false,
                shown: look.textFlash,
                write: (hex) => _draft!.copyWith(buttonFlashColor: hex),
              ),
            ),
          ),
          _SpeedLine(
            fieldKey: const Key('button-speed'),
            lineKey: const Key('button-speed-line'),
            presetPrefix: 'button-preset',
            stops: buttonSpeedStops,
            value: draft.buttonPerSecond,
            maxRate: screenRefreshRate(context),
            onChanged: (value) => _set(draft.copyWith(buttonPerSecond: value)),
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
          SizedBox(height: gap * 0.35),
          _ColorPair(
            first: _ColorBox(
              fillKey: const Key('background-color-fill'),
              caption: 'color 1',
              fill: Color.lerp(
                look.background,
                look.backgroundFlash,
                backgroundWave,
              )!,
              onTap: () => edit(
                name: 'Color 1',
                color: look.background,
                fallback: dark
                    ? HoldLook.darkBackground
                    : HoldLook.lightBackground,
                text: false,
                shown: look.text,
                write: (hex) => _draft!.copyWith(backgroundColor: hex),
              ),
            ),
            second: _ColorBox(
              fillKey: const Key('background-flash-fill'),
              caption: 'color 2',
              fill: Color.lerp(
                look.backgroundFlash,
                look.background,
                backgroundWave,
              )!,
              onTap: () => edit(
                name: 'Color 2',
                color: look.backgroundFlash,
                fallback: dark
                    ? HoldLook.darkBackgroundFlash
                    : HoldLook.lightBackgroundFlash,
                text: false,
                shown: look.textFlash,
                write: (hex) => _draft!.copyWith(backgroundFlashColor: hex),
              ),
            ),
          ),
          _SpeedLine(
            fieldKey: const Key('background-speed'),
            lineKey: const Key('background-speed-line'),
            presetPrefix: 'background-preset',
            stops: backgroundSpeedStops,
            value: draft.backgroundPerSecond,
            maxRate: screenRefreshRate(context),
            onChanged: (value) =>
                _set(draft.copyWith(backgroundPerSecond: value)),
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
          SizedBox(height: gap * 0.35),
          _ColorPair(
            first: _ColorBox(
              fillKey: const Key('text-color-fill'),
              caption: 'text 1',
              fill: look.text,
              onTap: () => edit(
                name: 'Text 1',
                color: look.text,
                fallback: dark ? HoldLook.darkText : HoldLook.lightText,
                text: true,
                shown: look.text,
                write: (hex) => _draft!.copyWith(textColor: hex),
              ),
            ),
            second: _ColorBox(
              fillKey: const Key('text-flash-fill'),
              caption: 'text 2',
              fill: look.textFlash,
              onTap: () => edit(
                name: 'Text 2',
                color: look.textFlash,
                fallback: dark
                    ? HoldLook.darkTextFlash
                    : HoldLook.lightTextFlash,
                text: true,
                shown: look.textFlash,
                write: (hex) => _draft!.copyWith(textFlashColor: hex),
              ),
            ),
          ),
          SizedBox(height: gap),
          FilledButton(
            key: const Key('animation-play'),
            onPressed: _togglePlay,
            child: Text(_playing ? 'Stop' : 'Play Animation'),
          ),
          SizedBox(height: gap),
          Text(
            'Other colors',
            style: TextStyle(
              color: context.mending.ink,
              fontSize: title,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: gap * 0.35),
          for (var i = 0; i < otherPaletteSwatches.length; i += 2)
            Padding(
              padding: EdgeInsets.only(bottom: gap * 0.5),
              child: _ColorPair(
                first: _ReadOnlySwatch(
                  swatch: otherPaletteSwatches[i],
                  dark: dark,
                ),
                second: i + 1 < otherPaletteSwatches.length
                    ? _ReadOnlySwatch(
                        swatch: otherPaletteSwatches[i + 1],
                        dark: dark,
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          for (final note in otherPaletteNotes)
            Padding(
              padding: EdgeInsets.only(bottom: gap * 0.35),
              child: Text(
                note,
                style: TextStyle(
                  color: context.mending.ink,
                  fontSize: title * 0.7,
                ),
              ),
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

class _ColorBox extends StatelessWidget {
  const _ColorBox({
    required this.fillKey,
    required this.caption,
    required this.fill,
    this.onTap,
  });

  final Key fillKey;
  final String caption;
  final Color fill;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final font = width < 600 ? width * 0.04 : (width * 0.018).clamp(14.0, 22.0);
    final hex = paletteSwatchHex(fill);
    final box = Material(
      color: fill,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: paletteBlack, width: 2),
      ),
      child: InkWell(
        onTap: onTap,
        child: AspectRatio(
          aspectRatio: 3,
          child: ColoredBox(
            key: fillKey,
            color: fill,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  hex,
                  style: TextStyle(
                    color: paletteHexInk(fill),
                    fontSize: font,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Column(
      children: [
        box,
        SizedBox(height: width * 0.015 < 4 ? 4 : width * 0.015),
        Text(
          caption,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: context.mending.ink,
            fontSize: font * 0.85,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _ReadOnlySwatch extends StatelessWidget {
  const _ReadOnlySwatch({required this.swatch, required this.dark});

  final PaletteSwatch swatch;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final font = width < 600
        ? width * 0.035
        : (width * 0.016).clamp(13.0, 18.0);
    final fill = swatch.color(darkMode: dark);
    final lightHex = paletteSwatchHex(swatch.light);
    final darkHex = swatch.dark == null ? null : paletteSwatchHex(swatch.dark!);
    final caption = darkHex == null || darkHex == lightHex
        ? swatch.name
        : '${swatch.name}  $lightHex / $darkHex';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ColorBox(
          fillKey: Key('palette-${swatch.name}'),
          caption: caption,
          fill: fill,
        ),
        SizedBox(height: width * 0.01 < 4 ? 4 : width * 0.01),
        Text(
          swatch.usage,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.mending.ink, fontSize: font),
        ),
      ],
    );
  }
}

class _SpeedLine extends StatefulWidget {
  const _SpeedLine({
    required this.fieldKey,
    required this.lineKey,
    required this.presetPrefix,
    required this.stops,
    required this.value,
    required this.maxRate,
    required this.onChanged,
  });

  final Key fieldKey;
  final Key lineKey;
  final String presetPrefix;
  final List<double> stops;
  final double value;
  final double maxRate;
  final ValueChanged<double> onChanged;

  @override
  State<_SpeedLine> createState() => _SpeedLineState();
}

class _SpeedLineState extends State<_SpeedLine> {
  late final TextEditingController _controller;
  late final FocusNode _focus;

  bool get _active => speedIsPreset(widget.value, widget.stops);

  double get _index {
    var best = 0;
    for (var i = 1; i < widget.stops.length; i++) {
      final closer =
          (widget.stops[i] - widget.value).abs() <
          (widget.stops[best] - widget.value).abs();
      if (closer) best = i;
    }
    return best.toDouble();
  }

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _speedText(widget.value));
    _focus = FocusNode();
  }

  @override
  void didUpdateWidget(_SpeedLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focus.hasFocus && oldWidget.value != widget.value) {
      _controller.text = _speedText(widget.value);
    }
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
      _controller.text = _speedText(widget.value);
      return;
    }
    final capped = typed < 0
        ? 0.0
        : (typed > widget.maxRate ? widget.maxRate : typed);
    for (final stop in widget.stops) {
      if ((stop - capped).abs() < 0.001) {
        _controller.text = _speedText(stop);
        widget.onChanged(stop);
        return;
      }
    }
    _controller.text = _speedText(capped);
    widget.onChanged(capped);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final note = width < 600
        ? width * 0.035
        : (width * 0.016).clamp(13.0, 18.0);
    final dot = width < 600
        ? (width * 0.04).clamp(16.0, 28.0)
        : (width * 0.018).clamp(14.0, 22.0);
    final ink = context.mending.ink;
    final blue = context.mending.blue;
    final grey = ink.withValues(alpha: paletteAlpha35);
    final active = _active;
    final selected = _index.round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: width * 0.03),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'animation speed: ',
              style: TextStyle(
                color: ink,
                fontSize: note,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(
              width: width * 0.18,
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
                style: TextStyle(color: ink, fontSize: note),
                decoration: const InputDecoration(isDense: true),
                onTapOutside: (_) => _commit(),
                onSubmitted: (_) => _commit(),
              ),
            ),
            Text(
              ' times a second',
              style: TextStyle(
                color: ink,
                fontSize: note,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        SizedBox(
          height: dot * 2.6,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: active ? blue : grey,
                  inactiveTrackColor: active
                      ? blue.withValues(alpha: paletteAlpha28)
                      : grey.withValues(alpha: paletteAlpha40),
                  thumbColor: active ? blue : grey,
                  disabledActiveTrackColor: grey,
                  disabledInactiveTrackColor: grey.withValues(
                    alpha: paletteAlpha40,
                  ),
                  disabledThumbColor: grey,
                  overlayShape: RoundSliderOverlayShape(overlayRadius: dot),
                  thumbShape: RoundSliderThumbShape(
                    enabledThumbRadius: dot * 0.28,
                    disabledThumbRadius: dot * 0.28,
                  ),
                  tickMarkShape: const RoundSliderTickMarkShape(
                    tickMarkRadius: 0,
                  ),
                  trackHeight: 2,
                ),
                child: Slider(
                  key: widget.lineKey,
                  value: _index,
                  min: 0,
                  max: (widget.stops.length - 1).toDouble(),
                  divisions: widget.stops.length - 1,
                  onChanged: active
                      ? (next) => widget.onChanged(widget.stops[next.round()])
                      : null,
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: dot),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < widget.stops.length; i++)
                      GestureDetector(
                        key: Key('${widget.presetPrefix}-$i'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => widget.onChanged(widget.stops[i]),
                        child: Container(
                          width: dot,
                          height: dot,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: !active
                                ? grey.withValues(alpha: paletteAlpha45)
                                : (i == selected ? blue : paletteWhite),
                            border: Border.all(
                              color: active ? blue : grey,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _speedText(double value) {
  if ((value - value.round()).abs() < 0.0001) return value.round().toString();
  var text = value.toStringAsFixed(3);
  while (text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) text = text.substring(0, text.length - 1);
  return text;
}

class _ColorEditor extends StatefulWidget {
  const _ColorEditor({
    required this.title,
    required this.color,
    required this.fallback,
    required this.textColor,
    required this.grounds,
    required this.textFollowsEdit,
    required this.onApply,
  });

  final String title;
  final Color color;
  final Color fallback;
  final Color textColor;
  final List<Color> grounds;
  final bool textFollowsEdit;
  final ValueChanged<Color> onApply;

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
    _read(widget.color);
    _hex = TextEditingController(text: colorHex(widget.color));
    _focus = FocusNode();
  }

  @override
  void dispose() {
    _hex.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _read(Color color) {
    final argb = color.toARGB32();
    _red = (argb >> 16) & 0xFF;
    _green = (argb >> 8) & 0xFF;
    _blue = argb & 0xFF;
  }

  Color get _color => Color.fromARGB(255, _red, _green, _blue);

  void _syncHex() {
    _hex.text = colorHex(_color);
  }

  void _commitHex() {
    final parsed = tryParseHex(_hex.text);
    if (parsed == null) {
      _hex.text = colorHex(_color);
      return;
    }
    setState(() => _read(parsed));
    _hex.text = colorHex(parsed);
  }

  void _revert() {
    setState(() => _read(widget.fallback));
    _hex.text = colorHex(widget.fallback);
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
              _syncHex();
            }),
          ),
          _Channel(
            name: 'Green',
            value: _green,
            onChanged: (value) => setState(() {
              _green = value;
              _syncHex();
            }),
          ),
          _Channel(
            name: 'Blue',
            value: _blue,
            onChanged: (value) => setState(() {
              _blue = value;
              _syncHex();
            }),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(gap, gap * 0.3, gap, gap * 0.4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  key: const Key('color-revert'),
                  onPressed: _revert,
                  child: const Text('Revert'),
                ),
              ),
              SizedBox(height: gap * 0.4),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('color-cancel'),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  SizedBox(width: gap),
                  Expanded(
                    child: FilledButton(
                      key: const Key('color-apply'),
                      onPressed: () {
                        widget.onApply(_color);
                        Navigator.of(context).pop();
                      },
                      child: const Text('Apply'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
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
