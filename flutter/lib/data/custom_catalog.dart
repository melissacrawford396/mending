import 'dart:convert';
import 'dart:io';

import '../domain/exercise_bundle.dart';
import '../domain/movement_type.dart';
import '../domain/movement_visual.dart';
import 'catalog.dart';

const mediaKindImage = 'image';
const mediaKindVideo = 'video';

/// Movements added on this device, separate from the bundled catalog.
class CustomCatalogData {
  const CustomCatalogData({required this.movements, required this.visuals});

  final List<MovementType> movements;
  final List<MovementVisual> visuals;
}

/// Reads and writes [CustomCatalogData]. Media bytes are loaded only for export.
abstract class CustomCatalogStore {
  Future<CustomCatalogData> load();

  /// Inserts [movement], or replaces the row with the same id.
  /// A null [mediaPath] keeps the media already stored for that id.
  Future<void> save(
    MovementType movement, {
    String? mediaPath,
    String? mediaKind,
  });

  Future<List<BundleMedia>> exportMedia();
}

class _StoredVisual {
  const _StoredVisual({
    required this.movementId,
    required this.file,
    required this.kind,
  });

  factory _StoredVisual.fromJson(Map<String, dynamic> json) {
    return _StoredVisual(
      movementId: json['movementId'] as String,
      file: json['file'] as String,
      kind: json['kind'] as String,
    );
  }

  final String movementId;
  final String file;
  final String kind;

  Map<String, dynamic> toJson() => {
    'movementId': movementId,
    'file': file,
    'kind': kind,
  };
}

bool _knownKind(String? kind) =>
    kind == mediaKindImage || kind == mediaKindVideo;

String _mediaExtension(String path, String kind) {
  final dot = path.lastIndexOf('.');
  final raw = dot >= 0 ? path.substring(dot).toLowerCase() : '';
  if (RegExp(r'^\.[a-z0-9]+$').hasMatch(raw)) return raw;
  return kind == mediaKindVideo ? '.mp4' : '.jpg';
}

class _CatalogFile {
  const _CatalogFile({required this.movements, required this.visuals});

  final List<MovementType> movements;
  final List<_StoredVisual> visuals;
}

_CatalogFile _parseCatalog(Map<String, dynamic> json) {
  final version = json['schemaVersion'] as int? ?? 1;
  if (version > catalogSchemaVersion) {
    throw FormatException(
      'Catalog schema $version is newer than $catalogSchemaVersion',
    );
  }
  return _CatalogFile(
    movements: [
      for (final row in json['movements'] as List? ?? const [])
        MovementType.fromJson(row as Map<String, dynamic>),
    ],
    visuals: [
      for (final row in json['visuals'] as List? ?? const [])
        if (row case final Map<String, dynamic> row)
          if (_knownKind(row['kind'] as String?)) _StoredVisual.fromJson(row),
    ],
  );
}

Map<String, dynamic> _catalogJson(
  List<MovementType> movements,
  List<_StoredVisual> visuals,
) {
  return {
    'schemaVersion': catalogSchemaVersion,
    'movements': [for (final movement in movements) movement.toJson()],
    'visuals': [for (final visual in visuals) visual.toJson()],
  };
}

List<MovementType> _replaced(
  List<MovementType> movements,
  MovementType movement,
) {
  final next = [...movements];
  final index = next.indexWhere((row) => row.id == movement.id);
  if (index < 0) {
    next.add(movement);
  } else {
    next[index] = movement;
  }
  return next;
}

List<_StoredVisual> _replacedVisual(
  List<_StoredVisual> visuals,
  _StoredVisual visual,
) {
  final next = [...visuals];
  final index = next.indexWhere((row) => row.movementId == visual.movementId);
  if (index < 0) {
    next.add(visual);
  } else {
    next[index] = visual;
  }
  return next;
}

/// `custom-exercises/catalog.json` and `custom-exercises/media/` under the
/// app documents directory.
class FileCustomCatalogStore implements CustomCatalogStore {
  FileCustomCatalogStore(this.root);

  final Directory root;

  File get _catalog => File('${root.path}/catalog.json');
  Directory get _media => Directory('${root.path}/media');

  Future<_CatalogFile> _read() async {
    if (!await _catalog.exists()) {
      return const _CatalogFile(movements: [], visuals: []);
    }
    final json =
        jsonDecode(await _catalog.readAsString()) as Map<String, dynamic>;
    return _parseCatalog(json);
  }

  Future<void> _write(
    List<MovementType> movements,
    List<_StoredVisual> visuals,
  ) async {
    await root.create(recursive: true);
    await _catalog.writeAsString(
      const JsonEncoder.withIndent(
        '  ',
      ).convert(_catalogJson(movements, visuals)),
    );
  }

  MovementVisual _visual(_StoredVisual visual) {
    final path = '${_media.path}/${visual.file}';
    return MovementVisual(
      movementId: visual.movementId,
      localRepresentation: visual.kind == mediaKindVideo ? path : null,
      localThumbnail: visual.kind == mediaKindImage ? path : null,
    );
  }

  @override
  Future<CustomCatalogData> load() async {
    final file = await _read();
    return CustomCatalogData(
      movements: file.movements,
      visuals: [for (final visual in file.visuals) _visual(visual)],
    );
  }

  @override
  Future<void> save(
    MovementType movement, {
    String? mediaPath,
    String? mediaKind,
  }) async {
    final current = await _read();
    var visuals = current.visuals;
    if (mediaPath != null && _knownKind(mediaKind)) {
      final fileName =
          '${movement.id}${_mediaExtension(mediaPath, mediaKind!)}';
      await _media.create(recursive: true);
      _StoredVisual? previous;
      for (final visual in visuals) {
        if (visual.movementId == movement.id) previous = visual;
      }
      final old = previous;
      if (old != null && old.file != fileName) {
        final stale = File('${_media.path}/${old.file}');
        if (await stale.exists()) await stale.delete();
      }
      await File(mediaPath).copy('${_media.path}/$fileName');
      visuals = _replacedVisual(
        visuals,
        _StoredVisual(movementId: movement.id, file: fileName, kind: mediaKind),
      );
    }
    await _write(_replaced(current.movements, movement), visuals);
  }

  @override
  Future<List<BundleMedia>> exportMedia() async {
    final file = await _read();
    final media = <BundleMedia>[];
    for (final visual in file.visuals) {
      final source = File('${_media.path}/${visual.file}');
      if (!await source.exists()) continue;
      media.add(
        BundleMedia(
          movementId: visual.movementId,
          fileName: visual.file,
          kind: visual.kind,
          bytes: await source.readAsBytes(),
        ),
      );
    }
    return media;
  }
}

class _MemoryRow {
  const _MemoryRow({
    required this.movement,
    this.kind,
    this.fileName,
    this.path,
    this.bytes,
  });

  final MovementType movement;
  final String? kind;
  final String? fileName;
  final String? path;
  final List<int>? bytes;
}

/// In-memory store for tests.
class MemoryCustomCatalogStore implements CustomCatalogStore {
  final _rows = <_MemoryRow>[];

  _MemoryRow? _find(String id) {
    for (final row in _rows) {
      if (row.movement.id == id) return row;
    }
    return null;
  }

  @override
  Future<CustomCatalogData> load() async {
    return CustomCatalogData(
      movements: [for (final row in _rows) row.movement],
      visuals: [
        for (final row in _rows)
          if (row.path != null && _knownKind(row.kind))
            MovementVisual(
              movementId: row.movement.id,
              localRepresentation: row.kind == mediaKindVideo ? row.path : null,
              localThumbnail: row.kind == mediaKindImage ? row.path : null,
            ),
      ],
    );
  }

  @override
  Future<void> save(
    MovementType movement, {
    String? mediaPath,
    String? mediaKind,
  }) async {
    var kind = mediaKind;
    var path = mediaPath;
    String? fileName;
    List<int>? bytes;
    if (mediaPath != null && _knownKind(mediaKind)) {
      fileName = '${movement.id}${_mediaExtension(mediaPath, mediaKind!)}';
    } else {
      final previous = _find(movement.id);
      kind = previous?.kind;
      path = previous?.path;
      fileName = previous?.fileName;
      bytes = previous?.bytes;
    }
    _rows.removeWhere((row) => row.movement.id == movement.id);
    _rows.add(
      _MemoryRow(
        movement: movement,
        kind: kind,
        fileName: fileName,
        path: path,
        bytes: bytes,
      ),
    );
  }

  @override
  Future<List<BundleMedia>> exportMedia() async {
    final media = <BundleMedia>[];
    for (final row in _rows) {
      if (row.fileName == null || !_knownKind(row.kind)) continue;
      final bytes =
          row.bytes ??
          (row.path == null ? null : await File(row.path!).readAsBytes());
      if (bytes == null) continue;
      media.add(
        BundleMedia(
          movementId: row.movement.id,
          fileName: row.fileName!,
          kind: row.kind!,
          bytes: bytes,
        ),
      );
    }
    return media;
  }
}
