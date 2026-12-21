import 'package:flutter/material.dart';

import '../domain/effective.dart';
import '../domain/movement_type.dart';
import '../state/mending_scope.dart';
import 'movement_page.dart';
import 'movement_visual_view.dart';
import 'note.dart';
import 'theme.dart';

/// Grey for a passed or hidden exercise, otherwise the list surface.
Color? movementMarkColor(
  BuildContext context, {
  required bool passed,
  bool hidden = false,
}) {
  final dark = context.mending.isDark;
  if (hidden || passed) {
    return dark ? palettePassedRowDark : palettePassedRow;
  }
  return null;
}

class MovementTile extends StatelessWidget {
  const MovementTile({
    super.key,
    required this.movement,
    required this.active,
    this.onTap,
    this.showActions,
    this.showPass = true,
    this.onChecked,
  });

  final MovementType movement;
  final bool active;

  /// Replaces opening the movement while set.
  final VoidCallback? onTap;

  /// Star and pass stay tappable. Defaults to on when [onTap] is unset, so a
  /// preview that only substitutes the tap does not change the marks.
  final bool? showActions;

  /// The exercises list hides the pass mark. Other lists keep it.
  final bool showPass;

  /// When set, the row toggles a checkbox instead of opening the movement.
  final VoidCallback? onChecked;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final exercise = model.findExercise(movement.id);
    final starred = exercise?.starred ?? false;
    final passed = exercise?.passed ?? false;
    final hidden = exercise?.hidden ?? false;
    final muted = passed || hidden;
    final area = effectiveArea(movement, exercise);
    final ink = muted
        ? context.mending.ink.withValues(alpha: paletteAlpha45)
        : context.mending.ink;
    final starIcon = Icon(
      starred ? Icons.star_rounded : Icons.star_border_rounded,
      color: starred ? context.mending.blue : ink,
    );
    final passIcon = Icon(Icons.block_rounded, color: ink);
    final buttons = active && (showActions ?? onTap == null);
    return ListTile(
      titleAlignment: ListTileTitleAlignment.center,
      tileColor: movementMarkColor(context, passed: passed, hidden: hidden),
      leading: MovementThumbnail(visual: model.catalog.visualFor(movement.id)),
      title: Text(
        movement.name,
        style: TextStyle(color: ink, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        area.label,
        style: TextStyle(color: ink.withValues(alpha: paletteMutedAlpha)),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showPass)
            buttons
                ? IconButton(
                    tooltip: passed ? 'Clear pass' : 'Pass',
                    onPressed: () {
                      final next = !passed;
                      model.setPassed(movement, next);
                      showPassNote(context, next);
                    },
                    icon: passIcon,
                  )
                : Padding(padding: const EdgeInsets.all(8), child: passIcon),
          buttons
              ? IconButton(
                  tooltip: starred ? 'Unstar' : 'Star',
                  onPressed: () {
                    final next = !starred;
                    model.setStarred(movement, next);
                    showStarNote(context, next);
                  },
                  icon: starIcon,
                )
              : Padding(padding: const EdgeInsets.all(8), child: starIcon),
        ],
      ),
      onTap:
          onChecked ??
          onTap ??
          (active
              ? () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MovementPage(movement: movement),
                  ),
                )
              : null),
    );
  }
}
