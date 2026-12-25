import 'package:flutter/material.dart';

import '../domain/rank.dart';
import '../domain/routine.dart';
import 'routine_marks.dart';
import 'theme.dart';

/// Glyph size matching the old rank word.
const _starSize = 13.0;

/// Stars on one row. Four and five stars stack above a row of this many.
const _starRowMax = 3;

class RoutineRow extends StatelessWidget {
  const RoutineRow({
    super.key,
    required this.routine,
    required this.onTap,
    this.checked = false,
    this.waiting,
  });

  final Routine routine;
  final VoidCallback onTap;

  /// A green check beside the name. The waiting list uses this for a finished routine.
  final bool checked;

  /// Time until this routine is ready again, such as "Ready in 18h 0m".
  final String? waiting;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    final done = context.mending.isDark
        ? paletteDoneCheckDark
        : paletteDoneCheck;
    final times = routine.playedAt.length;
    final stars = routineStars(times);
    return ListTile(
      key: Key('routine-${routine.id}'),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _nameLine(ink: ink, done: done, times: times, stars: stars),
          _marksLine(ink),
          if (waiting != null) ...[
            const SizedBox(height: 4),
            Text(
              waiting!,
              key: Key('routine-ready-${routine.id}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: ink.withValues(alpha: paletteMutedAlpha),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
      onTap: onTap,
    );
  }

  Widget _nameLine({
    required Color ink,
    required Color done,
    required int times,
    required int? stars,
  }) {
    return Row(
      children: [
        if (checked) ...[
          Icon(
            Icons.check_rounded,
            key: Key('routine-check-${routine.id}'),
            color: done,
            size: 32,
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            routine.name,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: ink,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (stars != null) ...[
          const SizedBox(width: 8),
          _RoutineStars(
            key: Key('routine-rank-${routine.id}'),
            count: stars,
            label: routineStarsLabel(times),
            color: ink.withValues(alpha: paletteMutedAlpha),
          ),
        ],
      ],
    );
  }

  Widget _marksLine(Color ink) {
    return Row(
      children: [
        Expanded(
          child: RoutineMarks(
            key: Key('routine-marks-${routine.id}'),
            slots: routine.slots,
          ),
        ),
        const SizedBox(width: 8),
        Icon(
          Icons.chevron_right,
          key: Key('routine-open-${routine.id}'),
          color: ink.withValues(alpha: paletteAlpha45),
        ),
      ],
    );
  }
}

/// Up to five stars. Four sit as one over three. Five sit as two over three.
class _RoutineStars extends StatelessWidget {
  const _RoutineStars({
    super.key,
    required this.count,
    required this.label,
    required this.color,
  });

  final int count;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final stacked = count > _starRowMax;
    final top = stacked ? count - _starRowMax : 0;
    final bottom = stacked ? _starRowMax : count;
    final ink = context.mending.ink;
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: StadiumBorder(
            side: BorderSide(color: ink.withValues(alpha: paletteAlpha45)),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: SizedBox(
            width: stacked ? _starRowMax * _starSize : null,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [if (top > 0) _starRow(top), _starRow(bottom)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _starRow(int n) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < n; i++)
          Icon(Icons.star_rounded, size: _starSize, color: color),
      ],
    );
  }
}
