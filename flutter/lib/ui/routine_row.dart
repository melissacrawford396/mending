import 'package:flutter/material.dart';

import '../domain/routine.dart';
import 'routine_marks.dart';
import 'theme.dart';

class RoutineRow extends StatelessWidget {
  const RoutineRow({super.key, required this.routine, required this.onTap});

  final Routine routine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    return ListTile(
      key: Key('routine-${routine.id}'),
      title: Text(
        routine.name,
        style: TextStyle(color: ink, fontWeight: FontWeight.w700),
      ),
      subtitle: RoutineMarks(slots: routine.slots),
      trailing: Icon(Icons.chevron_right, color: ink.withValues(alpha: 0.45)),
      onTap: onTap,
    );
  }
}
