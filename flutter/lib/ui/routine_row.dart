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

/// Exercise marks on the left, and the time until ready on the right.
///
/// The time can sit on top of the marks. Its background matches the card, so
/// the words stay readable where they overlap.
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
    final card = Material.maybeOf(context)?.color ?? context.mending.surface;
    return SizedBox(
      width: double.infinity,
      height: 32,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          marks,
          Align(
            alignment: Alignment.centerRight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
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
              ),
            ),
          ),
        ],
      ),
    );
  }
}
