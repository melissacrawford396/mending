import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/custom_catalog.dart';
import '../domain/body_area.dart';
import '../domain/effective.dart';
import '../domain/movement_id.dart';
import '../domain/movement_type.dart';
import '../state/mending_scope.dart';
import 'movement_visual_view.dart';
import 'theme.dart';

/// A photo or video chosen for a new exercise. [kind] is `image` or `video`.
class PickedMedia {
  const PickedMedia({required this.path, required this.kind});

  final String path;
  final String kind;
}

typedef PickExerciseMedia = Future<PickedMedia?> Function(String kind);

/// Opens the photo library. Tests replace [pickExerciseMedia].
Future<PickedMedia?> pickLibraryMedia(String kind) async {
  final picker = ImagePicker();
  final file = kind == mediaKindVideo
      ? await picker.pickVideo(source: ImageSource.gallery)
      : await picker.pickImage(source: ImageSource.gallery);
  if (file == null) return null;
  return PickedMedia(
    path: file.path,
    kind: kind == mediaKindVideo ? mediaKindVideo : mediaKindImage,
  );
}

PickExerciseMedia pickExerciseMedia = pickLibraryMedia;

class AddExercisePage extends StatefulWidget {
  const AddExercisePage({super.key});

  @override
  State<AddExercisePage> createState() => _AddExercisePageState();
}

class _AddExercisePageState extends State<AddExercisePage> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  var _area = BodyArea.feet;
  var _sets = 1;
  var _reps = 30;
  var _rest = 30;
  var _timed = true;
  var _cooldown = const Frequency();
  PickedMedia? _media;
  String? _nameError;
  String? _descriptionError;
  var _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _setTimed(bool value) {
    setState(() {
      _timed = value;
      if (value) {
        final snapped = (_reps / holdStepSeconds).round() * holdStepSeconds;
        _reps = snapped.clamp(minHoldSeconds, maxHoldSeconds);
      } else if (_reps > maxReps) {
        _reps = maxReps;
      }
    });
  }

  Future<void> _pick(String kind) async {
    final picked = await pickExerciseMedia(kind);
    if (!mounted || picked == null) return;
    setState(() => _media = picked);
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final description = _description.text.trim();
    final nameError = movementSlug(name).isEmpty ? 'Enter a name' : null;
    final descriptionError = description.isEmpty ? 'Enter a description' : null;
    if (nameError != null || descriptionError != null) {
      setState(() {
        _nameError = nameError;
        _descriptionError = descriptionError;
      });
      return;
    }
    if (_saving) return;
    setState(() {
      _nameError = null;
      _descriptionError = null;
      _saving = true;
    });
    final model = MendingScope.of(context);
    final id = nextMovementId(name, model.takenMovementIds());
    final movement = MovementType(
      id: id,
      name: name,
      area: _area,
      defaultSets: _sets,
      defaultReps: _reps,
      defaultFrequency: _cooldown.days,
      defaultPerDay: _cooldown.perDay,
      defaultRestSeconds: _rest,
      timed: _timed,
      description: description,
    );
    try {
      await model.addExercise(
        movement,
        mediaPath: _media?.path,
        mediaKind: _media?.kind,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _nameError = 'Could not save the exercise';
      });
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    final media = _media;
    return Scaffold(
      appBar: AppBar(title: const Text('Add exercise')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          TextField(
            key: const Key('add-exercise-name'),
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(color: ink),
            decoration: InputDecoration(
              labelText: 'Name',
              errorText: _nameError,
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<BodyArea>(
            key: const Key('add-exercise-area'),
            initialValue: _area,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Body area'),
            items: [
              for (final area in BodyArea.values)
                DropdownMenuItem(value: area, child: Text(area.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _area = value);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('add-exercise-description'),
            controller: _description,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(color: ink),
            decoration: InputDecoration(
              labelText: 'Description',
              alignLabelWithHint: true,
              errorText: _descriptionError,
            ),
          ),
          const SizedBox(height: 8),
          _Stepper(
            label: 'Sets',
            value: '$_sets',
            canRemove: _sets > 1,
            canAdd: _sets < maxSets,
            addKey: const Key('new-sets-add'),
            onChanged: (delta) =>
                setState(() => _sets = (_sets + delta).clamp(1, maxSets)),
          ),
          SwitchListTile(
            key: const Key('add-exercise-timed'),
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Hold',
              style: TextStyle(color: ink, fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              _timed
                  ? 'Hold for a set time. Turn off to count reps'
                  : 'Count each rep. Turn on for a timed hold',
              style: TextStyle(color: ink.withValues(alpha: 0.72)),
            ),
            value: _timed,
            onChanged: _setTimed,
          ),
          _Stepper(
            label: _timed ? 'Hold' : 'Reps',
            value: _timed ? restLabel(_reps) : '$_reps',
            canRemove: _timed ? _reps > minHoldSeconds : _reps > 1,
            canAdd: _timed ? _reps < maxHoldSeconds : _reps < maxReps,
            addKey: const Key('new-reps-add'),
            onChanged: (delta) => setState(() {
              _reps = _timed
                  ? (_reps + delta * holdStepSeconds).clamp(
                      minHoldSeconds,
                      maxHoldSeconds,
                    )
                  : (_reps + delta).clamp(1, maxReps);
            }),
          ),
          _Stepper(
            label: 'Rest',
            value: restLabel(_rest),
            canRemove: _rest > 0,
            canAdd: _rest < maxRestSeconds,
            addKey: const Key('new-rest-add'),
            onChanged: (delta) => setState(
              () => _rest = (_rest + delta * 5).clamp(0, maxRestSeconds),
            ),
          ),
          _Stepper(
            label: 'Frequency',
            value: _cooldown.frequency,
            canRemove: _cooldown.step > 0,
            canAdd: _cooldown.step < Frequency.lastStep,
            addKey: const Key('new-cooldown-add'),
            onChanged: (delta) => setState(
              () => _cooldown = Frequency.atStep(_cooldown.step + delta),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('add-exercise-photo'),
                  onPressed: () => _pick(mediaKindImage),
                  icon: const Icon(Icons.photo_outlined),
                  label: const Text('Photo'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('add-exercise-video'),
                  onPressed: () => _pick(mediaKindVideo),
                  icon: const Icon(Icons.videocam_outlined),
                  label: const Text('Video'),
                ),
              ),
            ],
          ),
          if (media != null) ...[
            const SizedBox(height: 16),
            Center(
              child: SizedBox(
                width: 160,
                height: 160,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: media.kind == mediaKindImage
                      ? buildLocalStill(
                          media.path,
                          const ColoredBox(color: Color(0xFFE7ECF5)),
                        )
                      : ColoredBox(
                          color: const Color(0xFFE7ECF5),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.videocam_rounded,
                                color: ink,
                                size: 40,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Video',
                                style: TextStyle(
                                  color: ink,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('save-exercise'),
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              textStyle: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.canRemove,
    required this.canAdd,
    required this.onChanged,
    required this.addKey,
  });

  final String label;
  final String value;
  final bool canRemove;
  final bool canAdd;
  final ValueChanged<int> onChanged;
  final Key addKey;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 108,
          child: Text(
            label,
            style: TextStyle(
              color: context.mending.ink,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.mending.ink, fontSize: 16),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: canRemove ? () => onChanged(-1) : null,
          icon: const Icon(Icons.remove),
        ),
        IconButton(
          key: addKey,
          visualDensity: VisualDensity.compact,
          onPressed: canAdd ? () => onChanged(1) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}
