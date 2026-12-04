import 'package:flutter/material.dart';

import '../data/catalog.dart';
import '../domain/routine.dart';
import '../state/mending_scope.dart';
import 'body_area_icon.dart';

/// Up to five circles for the exercises in a routine.
///
/// The circle's contents live in [_markFor]. A filmed preview replaces that
/// picture later. The row that shows these circles does not choose the picture.
class RoutineMarks extends StatelessWidget {
  const RoutineMarks({super.key, required this.slots, this.max = 5});

  final List<RoutineSlot> slots;
  final int max;

  @override
  Widget build(BuildContext context) {
    final catalog = MendingScope.of(context).catalog;
    final circles = <Widget>[];
    for (final slot in slots) {
      final mark = _markFor(catalog, slot);
      if (mark == null) continue;
      circles.add(
        Padding(padding: const EdgeInsets.only(right: 6), child: mark),
      );
      if (circles.length == max) break;
    }
    if (circles.isEmpty) return const SizedBox.shrink();
    return Row(children: circles);
  }
}

/// The picture inside one circle. Rest slots have no mark.
Widget? _markFor(MovementCatalog catalog, RoutineSlot slot) {
  final id = slot.movementId;
  if (id == null) return null;
  final movement = catalog.find(id);
  if (movement == null) return null;
  return _Circle(child: BodyAreaIcon(area: movement.area, size: 22));
}

class _Circle extends StatelessWidget {
  const _Circle({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.2),
        ),
      ),
      child: child,
    );
  }
}
