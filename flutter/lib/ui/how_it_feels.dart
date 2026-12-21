import 'package:flutter/material.dart';

import '../domain/body_area.dart';
import '../domain/sensation.dart';
import 'body_area_icon.dart';
import 'theme.dart';

/// Circle with the body-part drawing, the part name, and an optional date.
class BodyPartHeading extends StatelessWidget {
  const BodyPartHeading({
    super.key,
    required this.area,
    this.when,
    this.trailing,
  });

  final BodyArea area;
  final String? when;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: ink.withValues(alpha: paletteAlpha28)),
          ),
          clipBehavior: Clip.antiAlias,
          alignment: Alignment.center,
          child: BodyAreaIcon(area: area, size: 32),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                area.label,
                style: TextStyle(
                  color: ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              if (when != null) ...[
                const SizedBox(height: 2),
                Text(
                  when!,
                  style: TextStyle(
                    color: ink.withValues(alpha: paletteAlpha70),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
  }
}

/// Fine, Sore, and Tight on one line, then the hurt kinds.
class HowItFeels extends StatelessWidget {
  const HowItFeels({super.key, required this.value, required this.onChanged});

  final Sensation? value;
  final ValueChanged<Sensation?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: const [
            Sensation.fine,
            Sensation.sore,
            Sensation.tight,
          ].map(_chip).toList(),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: Sensation.hurtKinds.map(_chip).toList(),
        ),
      ],
    );
  }

  Widget _chip(Sensation sensation) {
    final tint = switch (sensation) {
      Sensation.tingling || Sensation.dull || Sensation.sharp => paletteHurt,
      _ => null,
    };
    return ChoiceChip(
      label: Text(sensation.label),
      selected: value == sensation,
      onSelected: (selected) => onChanged(selected ? sensation : null),
      color: tint == null
          ? null
          : WidgetStateProperty.resolveWith((states) {
              final chosen = states.contains(WidgetState.selected);
              return tint.withValues(
                alpha: chosen ? paletteAlpha42 : paletteAlpha28,
              );
            }),
    );
  }
}

Text howItFeelsLabel(BuildContext context) {
  return Text(
    'How it feels',
    style: TextStyle(
      color: context.mending.ink,
      fontWeight: FontWeight.w700,
      fontSize: 16,
    ),
  );
}
