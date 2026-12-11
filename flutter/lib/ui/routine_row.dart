import 'package:flutter/material.dart';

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
        ? const Color(0xFF8EE0B0)
        : const Color(0xFF1B7A45);
    return ListTile(
      key: Key('routine-${routine.id}'),
      title: Row(
        children: [
          if (checked) ...[
            Icon(
              Icons.check_rounded,
              key: Key('routine-check-${routine.id}'),
              color: done,
              size: 22,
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
        ],
      ),
      subtitle: _MarksLine(
        slots: routine.slots,
        waiting: waiting,
        waitingId: routine.id,
      ),
      trailing: Icon(Icons.chevron_right, color: ink.withValues(alpha: 0.45)),
      onTap: onTap,
    );
  }
}

/// Exercise marks, with the time until ready on the line under them.
class _MarksLine extends StatelessWidget {
  const _MarksLine({
    required this.slots,
    required this.waitingId,
    this.waiting,
  });

  final List<RoutineSlot> slots;
  final String waitingId;
  final String? waiting;

  @override
  Widget build(BuildContext context) {
    final marks = RoutineMarks(slots: slots);
    if (waiting == null) return marks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        marks,
        const SizedBox(height: 4),
        Text(
          waiting!,
          key: Key('routine-ready-$waitingId'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: context.mending.ink.withValues(alpha: 0.72),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
