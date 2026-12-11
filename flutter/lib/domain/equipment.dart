/// Gear a movement can ask for. An exercise may need more than one.
enum Equipment {
  dumbbells,
  yogaBlocks,
  elasticBands,
  circleBands,
  foamRoller;

  String get label => switch (this) {
    Equipment.dumbbells => 'Dumbbells',
    Equipment.yogaBlocks => 'Yoga blocks',
    Equipment.elasticBands => 'Elastic bands',
    Equipment.circleBands => 'Circle bands',
    Equipment.foamRoller => 'Foam roller',
  };

  static Equipment parse(String value) => values.byName(value);
}
