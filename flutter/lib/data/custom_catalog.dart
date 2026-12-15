import 'dart:convert';
import 'dart:io';

import '../domain/completion.dart';
import '../domain/exercise_bundle.dart';
import '../domain/movement_type.dart';
import '../domain/movement_visual.dart';
import '../domain/media_kind.dart';
import '../domain/my_exercise.dart';
import 'catalog.dart';

/// Movements added on this device, separate from the bundled catalog.
class CustomCatalogData {
  const CustomCatalogData({required this.movements, required this.visuals});

  final List<MovementType> movements;
  final List<MovementVisual> visuals;
}

/// An added exercise kept after delete, until [deletedRetention] ends.
class DeletedCustomExercise {
  const DeletedCustomExercise({
    required this.movement,
    required this.exercise,
    required this.deletedAt,
  });

  final MovementType movement;
  final MyExercise exercise;
  final DateTime deletedAt;
}

/// Reads and writes [CustomCatalogData]. Media bytes are loaded only for export.
abstract class CustomCatalogStore {
  Future<CustomCatalogData> load();

  /// Inserts [movement], or replaces the row with the same id.
  /// A null [mediaPath] keeps the media already stored for that id.
  Future<void> save(
    MovementType movement, {
    String? mediaPath,
    MediaKind? mediaKind,
  });

  Future<List<BundleMedia>> exportMedia();

  /// Live movements plus exercises still in Trash. A new exercise must not
  /// reuse one of these ids.
  Future<Set<String>> reservedIds();

  Future<List<DeletedCustomExercise>> loadTrash();

  /// Moves a live added exercise into Trash. The media file stays. No-op when
  /// [movement] is not stored here.
  Future<void> moveToTrash(
    MovementType movement,
    MyExercise exercise,
    DateTime deletedAt,
  );

  /// Puts a trashed exercise back. Returns its user row, or null when missing.
  Future<MyExercise?> restore(String id);

  /// Drops trash older than [deletedRetention] and deletes its media files.
  Future<void> purgeTrash(DateTime now);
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

class _DeletedRecord {
  const _DeletedRecord({
    required this.movement,
    required this.exercise,
    required this.deletedAt,
    this.visual,
  });

  factory _DeletedRecord.fromJson(Map<String, dynamic> json) {
    final visual = json['visual'];
    return _DeletedRecord(
      movement: MovementType.fromJson(json['movement'] as Map<String, dynamic>),
      exercise: MyExercise.fromJson(json['exercise'] as Map<String, dynamic>),
      deletedAt: DateTime.parse(json['deletedAt'] as String),
      visual:
          visual is Map<String, dynamic> &&
              _knownKind(visual['kind'] as String?)
          ? _StoredVisual.fromJson(visual)
          : null,
    );
  }

  final MovementType movement;
  final MyExercise exercise;
  final DateTime deletedAt;
  final _StoredVisual? visual;

  DeletedCustomExercise get view => DeletedCustomExercise(
    movement: movement,
    exercise: exercise,
    deletedAt: deletedAt,
  );

  Map<String, dynamic> toJson() => {
    'deletedAt': deletedAt.toUtc().toIso8601String(),
    'movement': movement.toJson(),
    'exercise': exercise.toJson(),
    if (visual != null) 'visual': visual!.toJson(),
  };
}

bool _knownKind(String? kind) => MediaKind.parse(kind) != null;

String _mediaExtension(String path, String kind) {
  final dot = path.lastIndexOf('.');
  final raw = dot >= 0 ? path.substring(dot).toLowerCase() : '';
  if (RegExp(r'^\.[a-z0-9]+$').hasMatch(raw)) return raw;
  return kind == MediaKind.video.name ? '.mp4' : '.jpg';
}

class _CatalogFile {
  const _CatalogFile({
    required this.movements,
    required this.visuals,
    this.deleted = const [],
  });

  final List<MovementType> movements;
  final List<_StoredVisual> visuals;
  final List<_DeletedRecord> deleted;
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
    deleted: [
      for (final row in json['deleted'] as List? ?? const [])
        if (row case final Map<String, dynamic> row)
          _DeletedRecord.fromJson(row),
    ],
  );
}

Map<String, dynamic> _catalogJson(
  List<MovementType> movements,
  List<_StoredVisual> visuals,
  List<_DeletedRecord> deleted,
) {
  return {
    'schemaVersion': catalogSchemaVersion,
    'movements': [for (final movement in movements) movement.toJson()],
    'visuals': [for (final visual in visuals) visual.toJson()],
    'deleted': [for (final row in deleted) row.toJson()],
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
      return const _CatalogFile(movements: [], visuals: [], deleted: []);
    }
    final json =
        jsonDecode(await _catalog.readAsString()) as Map<String, dynamic>;
    return _parseCatalog(json);
  }

  Future<void> _write(_CatalogFile file) async {
    await root.create(recursive: true);
    await _catalog.writeAsString(
      const JsonEncoder.withIndent(
        '  ',
      ).convert(_catalogJson(file.movements, file.visuals, file.deleted)),
    );
  }

  Future<void> _deleteMedia(_StoredVisual? visual) async {
    final stored = visual;
    if (stored == null) return;
    final file = File('${_media.path}/${stored.file}');
    if (await file.exists()) await file.delete();
  }

  MovementVisual _visual(_StoredVisual visual) {
    final path = '${_media.path}/${visual.file}';
    return MovementVisual(
      movementId: visual.movementId,
      localRepresentation: visual.kind == MediaKind.video.name ? path : null,
      localThumbnail: visual.kind == MediaKind.image.name ? path : null,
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
    MediaKind? mediaKind,
  }) async {
    final current = await _read();
    var visuals = current.visuals;
    final storedKind = mediaKind?.name;
    if (mediaPath != null && storedKind != null) {
      final fileName =
          '${movement.id}${_mediaExtension(mediaPath, storedKind)}';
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
        _StoredVisual(movementId: movement.id, file: fileName, kind: storedKind),
      );
    }
    final deleted = [
      for (final row in current.deleted)
        if (row.movement.id != movement.id) row,
    ];
    await _write(
      _CatalogFile(
        movements: _replaced(current.movements, movement),
        visuals: visuals,
        deleted: deleted,
      ),
    );
  }

  @override
  Future<Set<String>> reservedIds() async {
    final file = await _read();
    return {
      for (final movement in file.movements) movement.id,
      for (final row in file.deleted) row.movement.id,
    };
  }

  @override
  Future<List<DeletedCustomExercise>> loadTrash() async {
    final file = await _read();
    return [for (final row in file.deleted) row.view];
  }

  @override
  Future<void> moveToTrash(
    MovementType movement,
    MyExercise exercise,
    DateTime deletedAt,
  ) async {
    final current = await _read();
    MovementType? stored;
    for (final row in current.movements) {
      if (row.id == movement.id) stored = row;
    }
    final live = stored;
    if (live == null) return;
    _StoredVisual? visual;
    final visuals = <_StoredVisual>[];
    for (final row in current.visuals) {
      if (row.movementId == movement.id) {
        visual = row;
      } else {
        visuals.add(row);
      }
    }
    await _write(
      _CatalogFile(
        movements: [
          for (final row in current.movements)
            if (row.id != movement.id) row,
        ],
        visuals: visuals,
        deleted: [
          for (final row in current.deleted)
            if (row.movement.id != movement.id) row,
          _DeletedRecord(
            movement: live,
            exercise: exercise,
            deletedAt: deletedAt,
            visual: visual,
          ),
        ],
      ),
    );
  }

  @override
  Future<MyExercise?> restore(String id) async {
    final current = await _read();
    _DeletedRecord? target;
    for (final row in current.deleted) {
      if (row.movement.id == id) target = row;
    }
    final record = target;
    if (record == null) return null;
    final visual = record.visual;
    await _write(
      _CatalogFile(
        movements: _replaced(current.movements, record.movement),
        visuals: visual == null
            ? current.visuals
            : _replacedVisual(current.visuals, visual),
        deleted: [
          for (final row in current.deleted)
            if (row.movement.id != id) row,
        ],
      ),
    );
    return record.exercise;
  }

  @override
  Future<void> purgeTrash(DateTime now) async {
    final current = await _read();
    final kept = <_DeletedRecord>[];
    for (final row in current.deleted) {
      if (now.difference(row.deletedAt) <= deletedRetention) {
        kept.add(row);
      } else {
        await _deleteMedia(row.visual);
      }
    }
    if (kept.length == current.deleted.length) return;
    await _write(
      _CatalogFile(
        movements: current.movements,
        visuals: current.visuals,
        deleted: kept,
      ),
    );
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
    this.exercise,
    this.deletedAt,
  });

  final MovementType movement;
  final String? kind;
  final String? fileName;
  final String? path;
  final List<int>? bytes;
  final MyExercise? exercise;
  final DateTime? deletedAt;
}

/// In-memory store for tests.
class MemoryCustomCatalogStore implements CustomCatalogStore {
  final _rows = <_MemoryRow>[];
  final _trash = <_MemoryRow>[];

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
              localRepresentation: row.kind == MediaKind.video.name
                  ? row.path
                  : null,
              localThumbnail: row.kind == MediaKind.image.name
                  ? row.path
                  : null,
            ),
      ],
    );
  }

  @override
  Future<void> save(
    MovementType movement, {
    String? mediaPath,
    MediaKind? mediaKind,
  }) async {
    var kind = mediaKind?.name;
    var path = mediaPath;
    String? fileName;
    List<int>? bytes;
    if (mediaPath != null && kind != null) {
      fileName = '${movement.id}${_mediaExtension(mediaPath, kind)}';
    } else {
      final previous = _find(movement.id);
      kind = previous?.kind;
      path = previous?.path;
      fileName = previous?.fileName;
      bytes = previous?.bytes;
    }
    _rows.removeWhere((row) => row.movement.id == movement.id);
    _trash.removeWhere((row) => row.movement.id == movement.id);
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

  @override
  Future<Set<String>> reservedIds() async {
    return {
      for (final row in _rows) row.movement.id,
      for (final row in _trash) row.movement.id,
    };
  }

  @override
  Future<List<DeletedCustomExercise>> loadTrash() async {
    return [
      for (final row in _trash)
        if (row.exercise != null && row.deletedAt != null)
          DeletedCustomExercise(
            movement: row.movement,
            exercise: row.exercise!,
            deletedAt: row.deletedAt!,
          ),
    ];
  }

  @override
  Future<void> moveToTrash(
    MovementType movement,
    MyExercise exercise,
    DateTime deletedAt,
  ) async {
    _MemoryRow? live;
    for (final row in _rows) {
      if (row.movement.id == movement.id) live = row;
    }
    final stored = live;
    if (stored == null) return;
    _rows.removeWhere((row) => row.movement.id == movement.id);
    _trash.removeWhere((row) => row.movement.id == movement.id);
    _trash.add(
      _MemoryRow(
        movement: stored.movement,
        kind: stored.kind,
        fileName: stored.fileName,
        path: stored.path,
        bytes: stored.bytes,
        exercise: exercise,
        deletedAt: deletedAt,
      ),
    );
  }

  @override
  Future<MyExercise?> restore(String id) async {
    _MemoryRow? target;
    for (final row in _trash) {
      if (row.movement.id == id) target = row;
    }
    final stored = target;
    final exercise = stored?.exercise;
    if (stored == null || exercise == null) return null;
    _trash.removeWhere((row) => row.movement.id == id);
    _rows.removeWhere((row) => row.movement.id == id);
    _rows.add(
      _MemoryRow(
        movement: stored.movement,
        kind: stored.kind,
        fileName: stored.fileName,
        path: stored.path,
        bytes: stored.bytes,
      ),
    );
    return exercise;
  }

  @override
  Future<void> purgeTrash(DateTime now) async {
    _trash.removeWhere(
      (row) =>
          row.deletedAt != null &&
          now.difference(row.deletedAt!) > deletedRetention,
    );
  }
}
