import 'package:flutter/material.dart';

/// One animation swatch opened in the color editor.
class ColorEditorConfig {
  const ColorEditorConfig({
    required this.title,
    required this.color,
    required this.fallback,
    required this.textColor,
    required this.grounds,
    required this.textFollowsEdit,
    required this.onApply,
  });

  final String title;
  final Color color;
  final Color fallback;
  final Color textColor;
  final List<Color> grounds;
  final bool textFollowsEdit;
  final ValueChanged<Color> onApply;
}

/// A hold color. The sample sits on that color.
ColorEditorConfig holdColorEditorConfig({
  required String title,
  required Color color,
  required Color fallback,
  required Color shown,
  required ValueChanged<Color> onApply,
}) {
  return ColorEditorConfig(
    title: title,
    color: color,
    fallback: fallback,
    textColor: shown,
    grounds: [color],
    textFollowsEdit: false,
    onApply: onApply,
  );
}

/// A hold text color. The sample sits on the four hold grounds.
ColorEditorConfig holdTextEditorConfig({
  required String title,
  required Color color,
  required Color fallback,
  required List<Color> grounds,
  required ValueChanged<Color> onApply,
}) {
  return ColorEditorConfig(
    title: title,
    color: color,
    fallback: fallback,
    textColor: color,
    grounds: grounds,
    textFollowsEdit: true,
    onApply: onApply,
  );
}
