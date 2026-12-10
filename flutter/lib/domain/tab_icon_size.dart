/// Saved size of the Home, Exercises, and History icons.
/// Index 2 is Large, the size the bar starts at.
const tabIconScales = <double>[0.75, 1, 1.25, 1.5];

const tabIconLabels = <String>['Small', 'Default', 'Large', 'Extra large'];

const defaultTabIconSize = 2;

const tabIconBase = 24.0;

int clampTabIconSize(int index) {
  if (index < 0) return 0;
  if (index >= tabIconScales.length) return tabIconScales.length - 1;
  return index;
}

int tabIconSizeFromJson(Object? raw) {
  if (raw is! int) return defaultTabIconSize;
  return clampTabIconSize(raw);
}
