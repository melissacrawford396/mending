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
  });

  final Routine routine;
  final VoidCallback onTap;

  /// A green check beside the name. The waiting list uses this for a finished routine.
  final bool checked;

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
              style: TextStyle(color: ink, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      subtitle: RoutineMarks(slots: routine.slots),
      trailing: Icon(Icons.chevron_right, color: ink.withValues(alpha: 0.45)),
      onTap: onTap,
    );
  }
}
