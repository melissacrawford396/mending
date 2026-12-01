import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../data/catalog.dart';
import 'movement_type.dart';

/// One photo or video inside an added-exercise zip.
class BundleMedia {
  const BundleMedia({
    required this.movementId,
    required this.fileName,
    required this.kind,
    required this.bytes,
  });

  final String movementId;
  final String fileName;

  /// `image` or `video`.
  final String kind;
  final List<int> bytes;
}

/// `mending-exercises.zip`: `manifest.json` plus `media/` files.
///
/// Movements use the catalog shape. Visual rows point at the zip path.
/// Completions and overrides are not included.
Uint8List exerciseBundleZip({
  required List<MovementType> movements,
  required List<BundleMedia> media,
}) {
  final manifest = {
    'schemaVersion': catalogSchemaVersion,
    'movements': [for (final movement in movements) movement.toJson()],
    'visuals': [
      for (final item in media)
        {
          'movementId': item.movementId,
          'file': 'media/${item.fileName}',
          'kind': item.kind,
        },
    ],
  };
  final archive = Archive();
  archive.addFile(
    ArchiveFile.string(
      'manifest.json',
      const JsonEncoder.withIndent('  ').convert(manifest),
    ),
  );
  for (final item in media) {
    archive.addFile(ArchiveFile.bytes('media/${item.fileName}', item.bytes));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
