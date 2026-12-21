import 'package:flutter/material.dart';

import '../domain/body_area.dart';
import '../domain/review_prompt.dart';
import '../domain/review_row.dart';
import '../domain/sensation.dart';
import '../state/mending_scope.dart';
import 'how_it_feels.dart';
import 'theme.dart';

/// Records how body parts felt on [day], including parts not exercised.
class TrackFeelingsPage extends StatefulWidget {
  const TrackFeelingsPage({super.key, required this.day});

  final DateTime day;

  @override
  State<TrackFeelingsPage> createState() => _TrackFeelingsPageState();
}

class _TrackFeelingsPageState extends State<TrackFeelingsPage> {
  var _ready = false;
  BodyArea? _open;
  final _saved = <BodyArea, Sensation?>{};
  final _picked = <BodyArea, Sensation?>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final model = MendingScope.of(context);
    for (final area in BodyArea.values) {
      final feeling = latestFeeling(
        model.reviews,
        model.activeProfileId,
        area,
        widget.day,
      );
      _saved[area] = feeling?.sensation;
      _picked[area] = feeling?.sensation;
    }
  }

  bool get _canSave {
    for (final area in BodyArea.values) {
      final next = _picked[area];
      if (next != null && next != _saved[area]) return true;
    }
    return false;
  }

  Future<void> _save() async {
    final model = MendingScope.of(context);
    final reviewedAt = model.now();
    final when = trackedMoment(widget.day);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(monthDay(widget.day))),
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
            onPressed: _canSave ? _save : null,
            child: const Text('Save'),
          ),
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
