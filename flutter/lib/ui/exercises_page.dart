import 'package:flutter/material.dart';

import '../state/mending_scope.dart';
import 'routine_edit_page.dart';
import 'routine_row.dart';
import 'theme.dart';

class ExercisesPage extends StatelessWidget {
  const ExercisesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final ink = context.mending.ink;
    return ListView(
      key: const Key('exercises-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const _MakeRoutineButton(),
        const Divider(height: 32),
        if (model.routines.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
            child: Text(
              'No routines yet.',
              textAlign: TextAlign.center,
              style: TextStyle(color: ink.withValues(alpha: 0.7), fontSize: 16),
            ),
          )
        else
          for (final routine in model.routines)
            RoutineRow(
              routine: routine,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RoutineEditPage(routineId: routine.id),
                  ),
                );
              },
            ),
      ],
    );
  }
}

class _MakeRoutineButton extends StatelessWidget {
  const _MakeRoutineButton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Center(
        child: InkWell(
          key: const Key('make-routine'),
          onTap: () async {
            final model = MendingScope.of(context);
            final routine = await model.createRoutine();
            if (!context.mounted) return;
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => RoutineEditPage(routineId: routine.id),
              ),
            );
          },
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: context.mending.blue,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(
                      Icons.add,
                      color: context.mending.isDark ? mendingInk : Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Make new routine',
                    style: TextStyle(
                      color: context.mending.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
