import 'package:flutter/material.dart';

import '../domain/rank.dart';
import '../domain/routine.dart';
import 'routine_marks.dart';
import 'theme.dart';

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
    final rank = routineRank(times);
    return ListTile(
      key: Key('routine-${routine.id}'),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
              if (rank != null) ...[
                const SizedBox(width: 8),
                Semantics(
                  key: Key('routine-rank-${routine.id}'),
                  label: routineRankLabel(times),
                  excludeSemantics: true,
                  child: Text(
                    rank,
                    style: TextStyle(
                      color: ink.withValues(alpha: paletteMutedAlpha),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          Row(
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
          ),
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
}
