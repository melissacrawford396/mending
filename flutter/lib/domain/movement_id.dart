final _nonSlug = RegExp(r'[^a-z0-9]+');
final _slugEdges = RegExp(r'^-+|-+$');

/// `Hip hinge` becomes `hip-hinge`. Empty when [name] has no letter or digit.
String movementSlug(String name) {
  return name
      .trim()
      .toLowerCase()
      .replaceAll(_nonSlug, '-')
      .replaceAll(_slugEdges, '');
}

/// The slug, or `slug-2`, `slug-3`, when [taken] already has it.
String nextMovementId(String name, Iterable<String> taken) {
  final base = movementSlug(name);
  if (base.isEmpty) {
    throw ArgumentError('Name needs a letter or number');
  }
  final used = taken.toSet();
  if (!used.contains(base)) return base;
  var n = 2;
  while (used.contains('$base-$n')) {
    n++;
  }
  return '$base-$n';
}
