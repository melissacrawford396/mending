import 'package:flutter/material.dart';

import '../domain/body_area.dart';
import '../domain/sensation.dart';
import 'body_area_icon.dart';
import 'theme.dart';

/// Circle with the body-part drawing, the part name, and an optional date.
class BodyPartHeading extends StatelessWidget {
  const BodyPartHeading({super.key, required this.area, this.when});

  final BodyArea area;
  final String? when;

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
            border: Border.all(color: ink.withValues(alpha: 0.28)),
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
                  style: TextStyle(color: ink.withValues(alpha: 0.7)),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Fine, then Sore and Tight, then the kinds of hurt.
class HowItFeels extends StatelessWidget {
  const HowItFeels({super.key, required this.value, required this.onChanged});

  final Sensation? value;
  final ValueChanged<Sensation?> onChanged;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'How it feels',
          style: TextStyle(color: ink, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        _chip(Sensation.fine),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: const [Sensation.sore, Sensation.tight].map(_chip).toList(),
        ),
        const SizedBox(height: 8),
        Text(
          'Hurt',
          style: TextStyle(color: ink, fontWeight: FontWeight.w700),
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
    return ChoiceChip(
      label: Text(sensation.label),
      selected: value == sensation,
      onSelected: (selected) => onChanged(selected ? sensation : null),
    );
  }
}
