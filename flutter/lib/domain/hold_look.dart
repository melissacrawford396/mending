import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Done-button blink speeds, slow to fast. The last mark is the fastest.
const buttonSpeedStops = <double>[0.125, 0.25, 0.5, 1, 2];

/// The nearest mark on [buttonSpeedStops].
double nearestButtonSpeed(double value) {
  var best = buttonSpeedStops.first;
  for (final stop in buttonSpeedStops.skip(1)) {
    if ((stop - value).abs() < (best - value).abs()) best = stop;
  }
  return best;
}

/// The words under the button-speed number line.
String buttonSpeedLabel(double perSecond) {
  return switch (nearestButtonSpeed(perSecond)) {
    0.125 => 'Every 8 seconds',
    0.25 => 'Every 4 seconds',
    0.5 => 'Every 2 seconds',
    1 => 'Every second',
    _ => '2 times a second',
  };
}

/// How a finished hold blinks, and any colors the person has chosen.
class HoldSettings {
  const HoldSettings({
    this.buttonPerSecond = 0.5,
    this.backgroundPerSecond = 0,
    this.buttonColor,
    this.buttonFlashColor,
    this.backgroundColor,
    this.backgroundFlashColor,
    this.textColor,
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

  HoldSettings copyWith({
    double? buttonPerSecond,
    double? backgroundPerSecond,
    Object? buttonColor = _keep,
    Object? buttonFlashColor = _keep,
    Object? backgroundColor = _keep,
    Object? backgroundFlashColor = _keep,
    Object? textColor = _keep,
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
  };

  factory HoldSettings.fromJson(Object? raw) {
    if (raw is! Map) return const HoldSettings();
    final json = raw.cast<String, dynamic>();
    return HoldSettings(
      buttonPerSecond: (json['buttonPerSecond'] as num?)?.toDouble() ?? 0.5,
      backgroundPerSecond:
          (json['backgroundPerSecond'] as num?)?.toDouble() ?? 0,
      buttonColor: json['buttonColor'] as String?,
      buttonFlashColor: json['buttonFlashColor'] as String?,
      backgroundColor: json['backgroundColor'] as String?,
      backgroundFlashColor: json['backgroundFlashColor'] as String?,
      textColor: json['textColor'] as String?,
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
  });

  static const lightButton = Color(0xFF148F4A);
  static const lightButtonFlash = Color(0xFFF4FFF8);
  static const lightBackground = Color(0xFFA8E6C3);
  static const lightBackgroundFlash = Color(0xFFF4F6FB);
  static const lightText = Color(0xFFFFFFFF);

  static const darkButton = Color(0xFF3DDC97);
  static const darkButtonFlash = Color(0xFFF4FFF8);
  static const darkBackground = Color(0xFF145C38);
  static const darkBackgroundFlash = Color(0xFF141820);
  static const darkText = Color(0xFF0E3B24);

  final Color button;
  final Color buttonFlash;
  final Color background;
  final Color backgroundFlash;
  final Color text;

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
