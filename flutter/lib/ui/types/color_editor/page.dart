import 'package:flutter/material.dart';

import '../../../domain/hold_look.dart';
import '../../theme.dart';
import 'configs.dart';

/// Edits one hold color. Each animation swatch opens this page with its config.
class ColorEditorPage extends StatefulWidget {
  const ColorEditorPage({super.key, required this.config});

  final ColorEditorConfig config;

  @override
  State<ColorEditorPage> createState() => _ColorEditorPageState();
}

class _ColorEditorPageState extends State<ColorEditorPage> {
  late int _red;
  late int _green;
  late int _blue;
  late final TextEditingController _hex;
  late final FocusNode _focus;

  ColorEditorConfig get _config => widget.config;

  @override
  void initState() {
    super.initState();
    _read(_config.color);
    _hex = TextEditingController(text: colorHex(_config.color));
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
    setState(() => _read(_config.fallback));
    _hex.text = colorHex(_config.fallback);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final gap = width * 0.04;
    final font = width < 600 ? width * 0.045 : (width * 0.02).clamp(16.0, 28.0);
    final ink = context.mending.ink;
    final sampleText = _config.textFollowsEdit ? _color : _config.textColor;
    final grounds = _config.textFollowsEdit ? _config.grounds : [_color];
    return Scaffold(
      appBar: AppBar(title: Text(_config.title)),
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
                        _config.onApply(_color);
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
