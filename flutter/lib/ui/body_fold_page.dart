import 'package:flutter/material.dart';

import '../domain/body_area.dart';
import 'body_figure.dart';
import 'figure_layout.dart';

/// The body figure as a multi-select filter. No parts chosen means every
/// exercise. Apply returns the chosen set. Cancel leaves the filter as it was.
class BodyFoldPage extends StatefulWidget {
  const BodyFoldPage({super.key, required this.initial});

  final Set<BodyArea> initial;

  @override
  State<BodyFoldPage> createState() => _BodyFoldPageState();
}

class _BodyFoldPageState extends State<BodyFoldPage> {
  FigureSide side = FigureSide.front;
  BodyArea? hovered;
  late final Set<BodyArea> picked = {...widget.initial};

  void _hover(BodyArea? area) {
    if (hovered == area) return;
    setState(() => hovered = area);
  }

  void _toggle(BodyArea area) {
    setState(() {
      if (!picked.add(area)) picked.remove(area);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Body')),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: BodyFigure(
                side: side,
                hovered: hovered,
                selected: null,
                picked: picked,
                onHover: _hover,
                onSelected: _toggle,
                besideHeadLeft: _control(BodyArea.wholeBody),
                besideHeadRight: _control(BodyArea.other),
                besideFeet: SegmentedButton<FigureSide>(
                  direction: Axis.vertical,
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: FigureSide.front,
                      label: Text('Front'),
                    ),
                    ButtonSegment(value: FigureSide.back, label: Text('Back')),
                  ],
                  selected: {side},
                  onSelectionChanged: (value) {
                    setState(() {
                      side = value.first;
                      hovered = null;
                    });
                  },
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('body-fold-cancel'),
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const Key('body-fold-apply'),
                      onPressed: () =>
                          Navigator.of(context).pop(Set<BodyArea>.of(picked)),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        textStyle: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Text('Apply'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _control(BodyArea area) {
    return AreaControl(
      label: area.label,
      selected: picked.contains(area),
      onHover: (on) => _hover(on ? area : null),
      onTap: () => _toggle(area),
    );
  }
}
