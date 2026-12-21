import 'package:flutter/material.dart';

import '../domain/body_area.dart';
import '../domain/effective.dart';
import '../domain/review_prompt.dart';
import '../domain/review_row.dart';
import '../domain/sensation.dart';
import '../state/app_model.dart';
import '../state/mending_scope.dart';
import 'how_it_feels.dart';
import 'theme.dart';

class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key, required this.pending});

  final PendingReview pending;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _Part {
  const _Part({
    required this.area,
    required this.when,
    required this.movementId,
  });

  final BodyArea area;
  final DateTime when;
  final String movementId;
}

class _Answer {
  _Answer(this.part);

  final _Part part;
  Sensation? sensation;
}

class _ReviewPageState extends State<ReviewPage> {
  late final Map<BodyArea, _Answer> answers = _byPart();

  Map<BodyArea, _Answer> _byPart() {
    final model = MendingScope.of(context);
    final byArea = <BodyArea, _Part>{};
    for (final item in widget.pending.items) {
      final movement = model.catalog.find(item.movementId);
      final area = movement == null
          ? BodyArea.other
          : effectiveArea(movement, model.findExercise(item.movementId));
      final existing = byArea[area];
      if (existing == null || item.completedAt.isAfter(existing.when)) {
        byArea[area] = _Part(
          area: area,
          when: item.completedAt,
          movementId: item.movementId,
        );
      }
    }
    return {for (final part in byArea.values) part.area: _Answer(part)};
  }

  List<_Answer> get _parts {
    final parts = answers.values.toList();
    parts.sort((a, b) => a.part.area.index.compareTo(b.part.area.index));
    return parts;
  }

  bool get canSave => answers.values.any((answer) => answer.sensation != null);

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Last time')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Text(
              'Did a body part hurt, or feel off? You can skip this. Skipping saves nothing.',
              style: TextStyle(
                color: context.mending.ink,
                height: 1.35,
                fontSize: 18,
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                for (final answer in _parts)
                  _ReviewCard(
                    answer: answer,
                    when: monthDay(answer.part.when),
                    onChanged: () => setState(() {}),
                  ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              TextButton(
                onPressed: () => _skip(model),
                child: const Text('Skip'),
              ),
              const Spacer(),
              FilledButton(
                onPressed: canSave ? () => _save(model) : null,
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _skip(AppModel model) async {
    await model.skipReview(widget.pending.sessionKey);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _save(AppModel model) async {
    final reviewedAt = model.now();
    final rows = <ReviewRow>[];
    for (final answer in _parts) {
      final sensation = answer.sensation;
      if (sensation == null) continue;
      rows.add(
        ReviewRow(
          user: model.activeProfileId,
          movementId: answer.part.movementId,
          area: answer.part.area,
          reviewedAt: reviewedAt,
          exercisedAt: answer.part.when,
          sensation: sensation,
        ),
      );
    }
    await model.addReviews(rows);
    if (!mounted) return;
    Navigator.of(context).pop();
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.answer,
    required this.when,
    required this.onChanged,
  });

  final _Answer answer;
  final String when;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: context.mending.surface,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: context.mending.ink.withValues(alpha: paletteAlpha12),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BodyPartHeading(
              area: answer.part.area,
              when: when,
              trailing: howItFeelsLabel(context),
            ),
            const SizedBox(height: 12),
            HowItFeels(
              value: answer.sensation,
              onChanged: (sensation) {
                answer.sensation = sensation;
                onChanged();
              },
            ),
          ],
        ),
      ),
    );
  }
}
