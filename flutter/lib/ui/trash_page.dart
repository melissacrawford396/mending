import 'package:flutter/material.dart';

import '../domain/completion.dart';
import '../domain/effective.dart';
import '../state/app_model.dart';
import '../state/mending_scope.dart';
import 'note.dart';
import 'theme.dart';

class TrashPage extends StatefulWidget {
  const TrashPage({super.key});

  @override
  State<TrashPage> createState() => _TrashPageState();
}

class _TrashPageState extends State<TrashPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showNote(context, 'Deleted items stay here for 7 days.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final items = <_TrashRow>[
      for (final row in model.deleted)
        if (row.completion.user == model.activeProfileId)
          _TrashRow(
            deletedAt: row.deletedAt,
            title:
                model.catalog.find(row.completion.movementId)?.name ??
                row.completion.movementId,
            subtitle:
                '${shortDate(row.completion.completedAt, use24Hour: model.use24Hour)} · ${setsRepsLabel(row.completion.setReps, seconds: _loggedSeconds(model, row.completion.movementId))}',
            onRestore: () {
              model.restoreCompletion(row.completion.id);
              showNote(
                context,
                'Restored ${model.catalog.find(row.completion.movementId)?.name ?? row.completion.movementId}.',
              );
            },
          ),
      for (final row in model.deletedExercises)
        _TrashRow(
          deletedAt: row.deletedAt,
          title: row.movement.name,
          subtitle: 'Exercise',
          onRestore: () {
            model.restoreExercise(row.movement.id);
            showNote(context, 'Restored ${row.movement.name}.');
          },
        ),
    ]..sort((a, b) => b.deletedAt.compareTo(a.deletedAt));

    return Scaffold(
      appBar: AppBar(title: const Text('Trash')),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Nothing deleted in the last 7 days.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.mending.ink, fontSize: 16),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
              children: [
                for (final row in items)
                  ListTile(
                    title: Text(row.title),
                    subtitle: Text(row.subtitle),
                    trailing: Tooltip(
                      message: 'Restore',
                      child: TextButton(
                        onPressed: row.onRestore,
                        child: const Text('Restore'),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

bool _loggedSeconds(AppModel model, String movementId) {
  final movement = model.catalog.find(movementId);
  if (movement == null) return false;
  return effectiveTimed(movement, model.findExercise(movementId));
}

class _TrashRow {
  const _TrashRow({
    required this.deletedAt,
    required this.title,
    required this.subtitle,
    required this.onRestore,
  });

  final DateTime deletedAt;
  final String title;
  final String subtitle;
  final VoidCallback onRestore;
}
