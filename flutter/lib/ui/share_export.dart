import 'dart:convert';
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// Opens the system share sheet. Tests replace this.
Future<void> Function(String json) shareExport = _shareExport;

Future<void> _shareExport(String json) {
  return SharePlus.instance.share(
    ShareParams(
      title: 'Mending',
      files: [
        XFile.fromData(
          utf8.encode(json),
          mimeType: 'application/json',
          name: 'mending.json',
        ),
      ],
      fileNameOverrides: const ['mending.json'],
    ),
  );
}

/// Opens the share sheet with the added-exercise zip. Tests replace this.
Future<void> Function(Uint8List bytes) shareExerciseBundle =
    _shareExerciseBundle;

Future<void> _shareExerciseBundle(Uint8List bytes) {
  return SharePlus.instance.share(
    ShareParams(
      title: 'Mending exercises',
      files: [
        XFile.fromData(
          bytes,
          mimeType: 'application/zip',
          name: 'mending-exercises.zip',
        ),
      ],
      fileNameOverrides: const ['mending-exercises.zip'],
    ),
  );
}
