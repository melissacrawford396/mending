import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/palette.dart';

/// Done-button blink speeds, slow to fast. The last mark is the fastest.
const buttonSpeedStops = <double>[0.125, 0.25, 0.5, 1, 2];

/// Background blink speeds. 0 stays on the first color.
const backgroundSpeedStops = <double>[0, 0.125, 0.25, 0.5, 1, 2];

/// True when [value] sits on one of [stops].
bool speedIsPreset(double value, List<double> stops) {
  for (final stop in stops) {
    if ((stop - value).abs() < 0.001) return true;
  }
  return false;
}

/// How a finished hold blinks, and any colors the person has chosen.
class HoldSettings {
  const HoldSettings({
    this.buttonPerSecond = 0.25,
    this.backgroundPerSecond = 0,
    this.buttonColor,
    this.buttonFlashColor,
    this.backgroundColor,
    this.backgroundFlashColor,
    this.textColor,
    this.textFlashColor,
  });

  static const _keep = Object();

  /// Times the Done button swaps color each second. 0 stays on the first color.
  final double buttonPerSecond;

  /// Times the screen swaps color each second. 0 stays on the first color.
  final double backgroundPerSecond;

  /// Empty keeps the theme color. Stored as `#RRGGBB`.
  final String? buttonColor;
  final String? buttonFlashColor;
  final String? backgroundColor;
  final String? backgroundFlashColor;
  final String? textColor;

  /// The words on color 2. Empty keeps the theme color.
  final String? textFlashColor;

  HoldSettings copyWith({
    double? buttonPerSecond,
    double? backgroundPerSecond,
    Object? buttonColor = _keep,
    Object? buttonFlashColor = _keep,
    Object? backgroundColor = _keep,
    Object? backgroundFlashColor = _keep,
    Object? textColor = _keep,
    Object? textFlashColor = _keep,
  }) {
    String? pick(Object? next, String? current) =>
        identical(next, _keep) ? current : next as String?;
    return HoldSettings(
      buttonPerSecond: buttonPerSecond ?? this.buttonPerSecond,
      backgroundPerSecond: backgroundPerSecond ?? this.backgroundPerSecond,
      buttonColor: pick(buttonColor, this.buttonColor),
      buttonFlashColor: pick(buttonFlashColor, this.buttonFlashColor),
      backgroundColor: pick(backgroundColor, this.backgroundColor),
      backgroundFlashColor: pick(
        backgroundFlashColor,
        this.backgroundFlashColor,
      ),
      textColor: pick(textColor, this.textColor),
      textFlashColor: pick(textFlashColor, this.textFlashColor),
    );
  }

  Map<String, dynamic> toJson() => {
    'buttonPerSecond': buttonPerSecond,
    'backgroundPerSecond': backgroundPerSecond,
    'buttonColor': buttonColor,
    'buttonFlashColor': buttonFlashColor,
    'backgroundColor': backgroundColor,
    'backgroundFlashColor': backgroundFlashColor,
    'textColor': textColor,
    'textFlashColor': textFlashColor,
  };

  factory HoldSettings.fromJson(Object? raw) {
    if (raw is! Map) return const HoldSettings();
    final json = raw.cast<String, dynamic>();
    return HoldSettings(
      buttonPerSecond: (json['buttonPerSecond'] as num?)?.toDouble() ?? 0.25,
      backgroundPerSecond:
          (json['backgroundPerSecond'] as num?)?.toDouble() ?? 0,
      buttonColor: json['buttonColor'] as String?,
      buttonFlashColor: json['buttonFlashColor'] as String?,
      backgroundColor: json['backgroundColor'] as String?,
      backgroundFlashColor: json['backgroundFlashColor'] as String?,
      textColor: json['textColor'] as String?,
      textFlashColor: json['textFlashColor'] as String?,
    );
  }
}

/// The colors a finished hold actually paints.
class HoldLook {
  const HoldLook({
    required this.button,
    required this.buttonFlash,
    required this.background,
    required this.backgroundFlash,
    required this.text,
    required this.textFlash,
  });

  static const lightButton = paletteHoldLightButton;
  static const lightButtonFlash = paletteHoldLightButtonFlash;
  static const lightBackground = paletteHoldLightBackground;
  static const lightBackgroundFlash = paletteHoldLightBackgroundFlash;
  static const lightText = paletteHoldLightText;
  static const lightTextFlash = paletteHoldLightTextFlash;

  static const darkButton = paletteHoldDarkButton;
  static const darkButtonFlash = paletteHoldDarkButtonFlash;
  static const darkBackground = paletteHoldDarkBackground;
  static const darkBackgroundFlash = paletteHoldDarkBackgroundFlash;
  static const darkText = paletteHoldDarkText;
  static const darkTextFlash = paletteHoldDarkTextFlash;

  final Color button;
  final Color buttonFlash;
  final Color background;
  final Color backgroundFlash;
  final Color text;
  final Color textFlash;

  static HoldLook resolve(HoldSettings settings, {required bool dark}) {
    Color pick(String? hex, Color fallback) => tryParseHex(hex) ?? fallback;
    return HoldLook(
      button: pick(settings.buttonColor, dark ? darkButton : lightButton),
      buttonFlash: pick(
        settings.buttonFlashColor,
        dark ? darkButtonFlash : lightButtonFlash,
      ),
      background: pick(
        settings.backgroundColor,
        dark ? darkBackground : lightBackground,
      ),
      backgroundFlash: pick(
        settings.backgroundFlashColor,
        dark ? darkBackgroundFlash : lightBackgroundFlash,
      ),
      text: pick(settings.textColor, dark ? darkText : lightText),
      textFlash: pick(
        settings.textFlashColor,
        dark ? darkTextFlash : lightTextFlash,
      ),
    );
  }

  /// Speeds and the colors in use, for the settings export.
  Map<String, Object> export(HoldSettings settings) => {
    'buttonPerSecond': settings.buttonPerSecond,
    'backgroundPerSecond': settings.backgroundPerSecond,
    'buttonColor': colorHex(button),
    'buttonFlashColor': colorHex(buttonFlash),
    'backgroundColor': colorHex(background),
    'backgroundFlashColor': colorHex(backgroundFlash),
    'textColor': colorHex(text),
    'textFlashColor': colorHex(textFlash),
  };
}

Color? tryParseHex(String? raw) {
  if (raw == null) return null;
  var text = raw.trim();
  if (text.startsWith('#')) text = text.substring(1);
  if (text.length == 3) {
    text = text.split('').map((part) => '$part$part').join();
  }
  if (text.length != 6) return null;
  final value = int.tryParse(text, radix: 16);
  if (value == null) return null;
  return Color(0xFF000000 | value);
}

String colorHex(Color color) {
  final rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

/// 0 keeps the first color. Otherwise a 0–1 wave at [perSecond] cycles.
double holdWave(Duration elapsed, double perSecond) {
  if (perSecond <= 0) return 0;
  final seconds = elapsed.inMilliseconds / 1000;
  return (math.sin(seconds * perSecond * math.pi * 2) + 1) / 2;
}
