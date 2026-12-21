/// Pounds in one kilogram. Display converts. Saves stay in kilograms.
const poundsPerKilogram = 2.2046226218;

/// How typed and shown weights are labeled. Missing saved data stays pounds.
enum WeightUnit {
  lb,
  kg;

  String get suffix => switch (this) {
    WeightUnit.lb => 'lb',
    WeightUnit.kg => 'kg',
  };

  WeightUnit get next => this == WeightUnit.lb ? WeightUnit.kg : WeightUnit.lb;

  static WeightUnit parse(Object? value) {
    if (value == 'kg') return WeightUnit.kg;
    return WeightUnit.lb;
  }
}

/// Kilograms for a typed amount in [unit].
double kilogramsFrom(double amount, WeightUnit unit) {
  return unit == WeightUnit.kg ? amount : amount / poundsPerKilogram;
}

/// The amount shown for [kg] in [unit].
double amountFromKilograms(double kg, WeightUnit unit) {
  return unit == WeightUnit.kg ? kg : kg * poundsPerKilogram;
}

/// One decimal, without a trailing `.0`.
String formatWeightAmount(double amount) {
  final rounded = (amount * 10).round() / 10;
  if (rounded == rounded.roundToDouble()) return '${rounded.round()}';
  return rounded.toStringAsFixed(1);
}

/// Amount and unit, such as `20 lb`.
String formatWeight(double kg, WeightUnit unit) {
  final amount = amountFromKilograms(kg.abs(), unit);
  return '${formatWeightAmount(amount)} ${unit.suffix}';
}

/// A typed weight. Empty or junk is unset.
double? parseWeightAmount(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  return double.tryParse(trimmed);
}

/// A saved load in kilograms. Empty stays empty. A negative old value
/// loads as the same amount without the minus.
double? keptWeight(double? value) {
  if (value == null) return null;
  return value.abs();
}

/// A saved kilogram value. Integers and decimals both load.
double? weightFromJson(Object? value) {
  if (value is num) return keptWeight(value.toDouble());
  return null;
}
