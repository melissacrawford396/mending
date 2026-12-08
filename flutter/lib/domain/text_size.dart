/// Saved text size. Index 1 is the size the screens were drawn at.
const textSizeScales = <double>[0.85, 1, 1.2, 1.4];

const textSizeLabels = <String>['Small', 'Default', 'Large', 'Extra large'];

const defaultTextSize = 1;

int clampTextSize(int index) {
  if (index < 0) return 0;
  if (index >= textSizeScales.length) return textSizeScales.length - 1;
  return index;
}

int textSizeFromJson(Object? raw) {
  if (raw is! int) return defaultTextSize;
  return clampTextSize(raw);
}
