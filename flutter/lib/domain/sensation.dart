enum Sensation {
  fine,
  sore,
  tight,
  tingling,
  dull,
  sharp,

  /// Older saves used these. They are not choices now.
  throbbing,
  hurt;

  String get label => switch (this) {
    Sensation.fine => 'Fine',
    Sensation.sore => 'Sore',
    Sensation.tight => 'Tight',
    Sensation.tingling => 'tingling',
    Sensation.dull => 'dull',
    Sensation.throbbing => 'throbbing',
    Sensation.sharp => 'sharp',
    Sensation.hurt => 'Hurt',
  };

  static const hurtKinds = [
    Sensation.tingling,
    Sensation.dull,
    Sensation.sharp,
  ];

  static Sensation parse(String value) {
    return switch (value) {
      'muscleSoreness' => Sensation.sore,
      'stingingPain' => Sensation.sharp,
      _ => values.byName(value),
    };
  }
}
