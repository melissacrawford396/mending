import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../domain/body_area.dart';
import '../domain/effective.dart';
import '../domain/media_kind.dart';
import '../domain/movement_id.dart';
import '../domain/movement_type.dart';
import '../state/mending_scope.dart';
import 'body_area_icon.dart';
import 'exercise_length_controls.dart';
import 'movement_visual_view.dart';
import 'theme.dart';

/// A photo or video chosen for a new exercise.
class PickedMedia {
  const PickedMedia({required this.path, required this.kind});

  final String path;
  final MediaKind kind;
}

typedef PickExerciseMedia = Future<PickedMedia?> Function(MediaKind kind);

/// Opens the photo library. Tests replace [pickExerciseMedia].
Future<PickedMedia?> pickLibraryMedia(MediaKind kind) async {
  final picker = ImagePicker();
  final file = kind == MediaKind.video
      ? await picker.pickVideo(source: ImageSource.gallery)
      : await picker.pickImage(source: ImageSource.gallery);
  if (file == null) return null;
  return PickedMedia(path: file.path, kind: kind);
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
  var _reps = 30;
  var _timed = true;
  PickedMedia? _thumbnail;
  PickedMedia? _video;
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
        _reps = snapped.clamp(minRoutineSlotSeconds, maxRoutineSlotSeconds);
      } else {
        _reps = _reps.clamp(1, maxReps);
      }
    });
  }

  Future<void> _pick(MediaKind kind) async {
    final picked = await pickExerciseMedia(kind);
    if (!mounted || picked == null) return;
    setState(() {
      if (kind == MediaKind.video) {
        _video = picked;
      } else {
        _thumbnail = picked;
      }
    });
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
      defaultSets: 1,
      defaultReps: _reps,
      defaultFrequency: 1,
      timed: _timed,
      description: description,
    );
    try {
      await model.addExercise(
        movement,
        thumbnailPath: _thumbnail?.path,
        videoPath: _video?.path,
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
    return Scaffold(
      appBar: AppBar(title: const Text('Add exercise')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          _nameField(),
          const SizedBox(height: 12),
          _areaField(),
          const SizedBox(height: 12),
          _descriptionField(),
          const SizedBox(height: 20),
          _typeAndLength(),
          const SizedBox(height: 20),
          _mediaRow(),
          const SizedBox(height: 24),
          _saveButton(),
        ],
      ),
    );
  }

  InputDecoration _outlined({
    required String label,
    String? errorText,
    bool alignLabelWithHint = false,
  }) {
    final ink = context.mending.ink;
    final outline = BorderSide(color: ink.withValues(alpha: paletteAlpha45));
    return InputDecoration(
      labelText: label,
      errorText: errorText,
      alignLabelWithHint: alignLabelWithHint,
      border: OutlineInputBorder(borderSide: outline),
      enabledBorder: OutlineInputBorder(borderSide: outline),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: context.mending.blue, width: 2),
      ),
    );
  }

  Widget _nameField() {
    return TextField(
      key: const Key('add-exercise-name'),
      controller: _name,
      textCapitalization: TextCapitalization.sentences,
      style: TextStyle(color: context.mending.ink),
      decoration: _outlined(label: 'Name', errorText: _nameError),
    );
  }

  Widget _areaField() {
    return DropdownButtonFormField<BodyArea>(
      key: const Key('add-exercise-area'),
      initialValue: _area,
      isExpanded: true,
      decoration: _outlined(label: 'Body area'),
      items: [
        for (final area in BodyArea.values)
          DropdownMenuItem(value: area, child: _areaChoice(area)),
      ],
      selectedItemBuilder: (context) => [
        for (final area in BodyArea.values) _areaChoice(area),
      ],
      onChanged: (value) {
        if (value != null) setState(() => _area = value);
      },
    );
  }

  Widget _areaChoice(BodyArea area) {
    return Row(
      children: [
        BodyAreaIcon(area: area, size: 24),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            area.label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.mending.ink),
          ),
        ),
      ],
    );
  }

  Widget _descriptionField() {
    return TextField(
      key: const Key('add-exercise-description'),
      controller: _description,
      minLines: 3,
      maxLines: 6,
      textCapitalization: TextCapitalization.sentences,
      style: TextStyle(color: context.mending.ink),
      decoration: _outlined(
        label: 'Description',
        alignLabelWithHint: true,
        errorText: _descriptionError,
      ),
    );
  }

  Widget _typeAndLength() {
    final ink = context.mending.ink;
    final headingStyle = TextStyle(
      color: ink,
      fontSize: 18,
      fontWeight: FontWeight.w700,
    );
    final fieldStyle = TextStyle(
      color: ink,
      fontSize: 18,
      fontWeight: FontWeight.w700,
    );
    final labelWidth = exerciseHeadingWidth(context, headingStyle);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExerciseTypeControl(
          timed: _timed,
          ink: ink,
          headingStyle: headingStyle,
          labelWidth: labelWidth,
          timeKey: const Key('add-exercise-type-time'),
          repsKey: const Key('add-exercise-type-reps'),
          onTimed: _setTimed,
        ),
        const SizedBox(height: 20),
        ExerciseLengthControl(
          counting: !_timed,
          lengthLabel: _timed ? 'Duration' : 'Reps',
          lengthLabelKey: const Key('add-exercise-length-label'),
          labelWidth: labelWidth,
          value: _reps,
          min: _timed ? minRoutineSlotSeconds : 1,
          max: _timed ? maxRoutineSlotSeconds : maxReps,
          enabled: true,
          ink: ink,
          headingStyle: headingStyle,
          fieldStyle: fieldStyle,
          durationKeyPrefix: 'add-exercise-duration',
          repsKeyPrefix: 'add-exercise',
          repsSuffix: 'r',
          onChanged: (value) => setState(() => _reps = value),
        ),
      ],
    );
  }

  Widget _mediaRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _MediaHalf(
            buttonKey: const Key('add-exercise-thumbnail'),
            label: 'Thumbnail',
            icon: Icons.photo_outlined,
            media: _thumbnail,
            onPressed: () => _pick(MediaKind.image),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _MediaHalf(
            buttonKey: const Key('add-exercise-video'),
            label: 'Video',
            icon: Icons.videocam_outlined,
            media: _video,
            onPressed: () => _pick(MediaKind.video),
          ),
        ),
      ],
    );
  }

  Widget _saveButton() {
    return FilledButton(
      key: const Key('save-exercise'),
      onPressed: _saving ? null : _save,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      child: const Text('Save'),
    );
  }
}

class _MediaHalf extends StatelessWidget {
  const _MediaHalf({
    required this.buttonKey,
    required this.label,
    required this.icon,
    required this.media,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final IconData icon;
  final PickedMedia? media;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final picked = media;
    if (picked == null) {
      return OutlinedButton.icon(
        key: buttonKey,
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
      );
    }
    return AspectRatio(
      aspectRatio: 1,
      child: Material(
        key: buttonKey,
        color: paletteClipGround,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: context.mending.ink.withValues(alpha: paletteAlpha45),
          ),
        ),
        child: InkWell(
          onTap: onPressed,
          child: picked.kind == MediaKind.image
              ? buildLocalStill(
                  picked.path,
                  const ColoredBox(color: paletteClipGround),
                )
              : buildVideoFirstFrame(
                  picked.path,
                  ColoredBox(
                    color: paletteClipGround,
                    child: Center(
                      child: Icon(
                        Icons.videocam_rounded,
                        color: context.mending.ink,
                        size: 40,
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
