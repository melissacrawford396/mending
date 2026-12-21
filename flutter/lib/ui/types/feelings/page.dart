import 'package:flutter/material.dart';

import '../../../domain/body_area.dart';
import '../../../domain/effective.dart';
import '../../../domain/review_prompt.dart';
import '../../../domain/review_row.dart';
import '../../../domain/sensation.dart';
import '../../../state/app_model.dart';
import '../../../state/mending_scope.dart';
import '../../how_it_feels.dart';
import '../../theme.dart';
import 'configs.dart';

/// Last time after a session. Skip or Save returns to Home.
class ReviewPage extends StatelessWidget {
  const ReviewPage({super.key, required this.pending});

  final PendingReview pending;

  @override
  Widget build(BuildContext context) {
    return FeelingsPage(config: FeelingsConfig.review(pending));
  }
}

/// Records how body parts felt on [day], including parts not exercised.
class TrackFeelingsPage extends StatelessWidget {
  const TrackFeelingsPage({super.key, required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    return FeelingsPage(config: FeelingsConfig.track(day));
  }
}

/// Shared feelings page. Review lists the pending parts. A history day lists
/// every body part, and a tap opens that part.
class FeelingsPage extends StatefulWidget {
  const FeelingsPage({super.key, required this.config});

  final FeelingsConfig config;

  @override
  State<FeelingsPage> createState() => _FeelingsPageState();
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

class _FeelingsPageState extends State<FeelingsPage> {
  Map<BodyArea, _Answer>? _review;
  var _trackReady = false;
  BodyArea? _open;
  final _saved = <BodyArea, Sensation?>{};
  final _picked = <BodyArea, Sensation?>{};

  FeelingsConfig get _config => widget.config;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_config.skip) {
      _review ??= _byPart();
    } else {
      _loadTrack();
    }
  }

  void _loadTrack() {
    if (_trackReady) return;
    _trackReady = true;
    final model = MendingScope.of(context);
    final day = _config.day!;
    for (final area in BodyArea.values) {
      final feeling = latestFeeling(
        model.reviews,
        model.activeProfileId,
        area,
        day,
      );
      _saved[area] = feeling?.sensation;
      _picked[area] = feeling?.sensation;
    }
  }

  Map<BodyArea, _Answer> _byPart() {
    final model = MendingScope.of(context);
    final byArea = <BodyArea, _Part>{};
    for (final item in _config.pending!.items) {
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
    final parts = _review!.values.toList();
    parts.sort((a, b) => a.part.area.index.compareTo(b.part.area.index));
    return parts;
  }

  bool get _canSaveReview =>
      _review!.values.any((answer) => answer.sensation != null);

  bool get _canSaveTrack {
    for (final area in BodyArea.values) {
      final next = _picked[area];
      if (next != null && next != _saved[area]) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return _config.skip ? _reviewPage(context) : _track(context);
  }

  Widget _reviewPage(BuildContext context) {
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
                onPressed: _canSaveReview ? () => _saveReview(model) : null,
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _track(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(monthDay(_config.day!))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          for (final area in BodyArea.values)
            _PartTile(
              area: area,
              open: _open == area,
              sensation: _picked[area],
              onTap: () => setState(() {
                _open = _open == area ? null : area;
              }),
              onChanged: (sensation) =>
                  setState(() => _picked[area] = sensation),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            key: const Key('track-save'),
            onPressed: _canSaveTrack ? _saveTrack : null,
            child: const Text('Save'),
          ),
        ),
      ),
    );
  }

  Future<void> _skip(AppModel model) async {
    await model.skipReview(_config.pending!.sessionKey);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _saveReview(AppModel model) async {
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

  Future<void> _saveTrack() async {
    final model = MendingScope.of(context);
    final reviewedAt = model.now();
    final when = trackedMoment(_config.day!);
    final rows = <ReviewRow>[
      for (final area in BodyArea.values)
        if (_picked[area] case final sensation?)
          if (sensation != _saved[area])
            ReviewRow(
              user: model.activeProfileId,
              movementId: '',
              area: area,
              reviewedAt: reviewedAt,
              exercisedAt: when,
              sensation: sensation,
            ),
    ];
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

class _PartTile extends StatelessWidget {
  const _PartTile({
    required this.area,
    required this.open,
    required this.sensation,
    required this.onTap,
    required this.onChanged,
  });

  final BodyArea area;
  final bool open;
  final Sensation? sensation;
  final VoidCallback onTap;
  final ValueChanged<Sensation?> onChanged;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    return Card(
      color: context.mending.surface,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: ink.withValues(alpha: paletteAlpha12)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BodyPartHeading(
                    area: area,
                    trailing: open ? howItFeelsLabel(context) : null,
                  ),
                  if (!open && sensation != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      sensation!.label,
                      style: TextStyle(
                        color: ink.withValues(alpha: paletteAlpha70),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (open) ...[
              const SizedBox(height: 12),
              HowItFeels(value: sensation, onChanged: onChanged),
            ],
          ],
        ),
      ),
    );
  }
}
