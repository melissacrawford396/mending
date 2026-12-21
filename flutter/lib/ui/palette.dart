import 'package:flutter/material.dart';

/// Every authored hex in the Flutter app. Pages import these names.
/// SVG, Android, iOS, and web cannot import Dart; their copies are listed
/// on the Colors page.

// Theme light
const paletteInk = Color(0xFF1E2A4A);
const paletteBlue = Color(0xFF2F6FED);
const palettePaper = Color(0xFFF4F6FB);
const paletteWhite = Color(0xFFFFFFFF);

// Theme dark
const paletteDarkInk = Color(0xFFE6EAF3);
const paletteDarkPaper = Color(0xFF141820);
const paletteDarkBlue = Color(0xFF7AA2FF);
const paletteDarkNav = Color(0xFF1C2230);

// Hold defaults, light
const paletteHoldLightButton = Color(0xFF148F4A);
const paletteHoldLightButtonFlash = Color(0xFFF4FFF8);
const paletteHoldLightBackground = Color(0xFFA8E6C3);
const paletteHoldLightBackgroundFlash = Color(0xFFF4F6FB);
const paletteHoldLightText = Color(0xFFFFFFFF);
const paletteHoldLightTextFlash = Color(0xFF0E3B24);

// Hold defaults, dark
const paletteHoldDarkButton = Color(0xFF3DDC97);
const paletteHoldDarkButtonFlash = Color(0xFFF4FFF8);
const paletteHoldDarkBackground = Color(0xFF145C38);
const paletteHoldDarkBackgroundFlash = Color(0xFF141820);
const paletteHoldDarkText = Color(0xFF0E3B24);
const paletteHoldDarkTextFlash = Color(0xFF141820);

// Screen paints
const palettePickRing = Color(0xFF163A7A);
const paletteAhead = Color(0xFFB0B6C2);
const paletteClipGround = Color(0xFFE7ECF5);
const paletteBuffered = Color(0xFFC9D3E6);
const paletteDiscard = Color(0xFFC43B3B);
const paletteDoneCheck = Color(0xFF1B7A45);
const paletteDoneCheckDark = Color(0xFF8EE0B0);
const palettePassedRow = Color(0xFFE6E8EE);
const palettePassedRowDark = Color(0xFF3A3E46);
const paletteHurt = Color(0xFFF28B82);
const paletteCelebrationTrack = Color(0xFFB7BEC9);
const paletteConfetti = Color(0xFFFFB020);

// Named paints
const paletteBlack = Color(0xFF000000);
const paletteGrey = Color(0xFF9E9E9E);
const paletteTransparent = Color(0x00000000);
const paletteBlack38 = Color(0x61000000);
const paletteBarrier = Color(0x42000000);
const paletteDialogBarrier = Color(0x8A000000);

/// Skip-clip wash. Session fades this in up to 50%.
const paletteSkipWash = Color(0xFF000000);
const paletteSkipWashMaxAlpha = 0.5;

// Fade steps. Nearby opacities snap to one of these.
/// Wash: faint fills, hover, splash, selected day, timer track, Home peek.
const paletteWash = 0.12;

/// Quiet: quiet borders, disabled controls, unselected hurt chips.
const paletteQuiet = 0.28;

/// Faint line: dimmed figures, dotted rules, greyed progress.
const paletteFaintLine = 0.35;

/// Outline: buttons, fields, selected outlines. Tests lock this name.
const paletteAlpha45 = 0.45;

/// Muted text: secondary labels.
const paletteMutedAlpha = 0.72;

/// Paper: floating pill.
const paletteAlpha94 = 0.94;

/// Rest-slot fill: blue toward grey, then paper toward that mix.
const paletteMutedBlueMix = 0.55;
const paletteSetsFillMix = 0.38;

/// Home waiting figure.
const paletteWaitingOpacity = 0.45;

Color paletteAt(Color color, double alpha) => color.withValues(alpha: alpha);

Color paletteOutline(Color ink) => paletteAt(ink, paletteAlpha45);
Color paletteMuted(Color ink) => paletteAt(ink, paletteMutedAlpha);
Color paletteFaint(Color ink) => paletteAt(ink, paletteFaintLine);

/// Hex label that stays readable on [fill].
Color paletteHexInk(Color fill) {
  return fill.computeLuminance() > 0.45 ? paletteInk : paletteWhite;
}

/// `#RRGGBB`, or `#AARRGGBB` when the paint is not opaque.
String paletteSwatchHex(Color color) {
  final argb = color.toARGB32();
  final hex = argb.toRadixString(16).padLeft(8, '0').toUpperCase();
  if ((argb >> 24) == 0xFF) return '#${hex.substring(2)}';
  return '#$hex';
}

/// One read-only swatch on the Colors page.
class PaletteSwatch {
  const PaletteSwatch({
    required this.name,
    required this.light,
    this.dark,
    required this.usage,
  });

  final String name;
  final Color light;
  final Color? dark;
  final String usage;

  Color color({required bool darkMode}) =>
      darkMode && dark != null ? dark! : light;
}

/// Colors other than the live hold blink paints.
const otherPaletteSwatches = <PaletteSwatch>[
  PaletteSwatch(
    name: 'Ink',
    light: paletteInk,
    dark: paletteDarkInk,
    usage:
        'Text and outlines. History editor always uses light ink #1E2A4A. Body-icon SVGs are drawn with this stroke, then recolored with theme ink.',
  ),
  PaletteSwatch(
    name: 'Blue',
    light: paletteBlue,
    dark: paletteDarkBlue,
    usage:
        'Selected tabs, rings, Play accents, starred marks. History calendar current day always uses light blue #2F6FED. Web theme color.',
  ),
  PaletteSwatch(
    name: 'Paper',
    light: palettePaper,
    dark: paletteDarkPaper,
    usage:
        'Page background. History editor sheet always uses light paper #F4F6FB. Web background. Icon review page.',
  ),
  PaletteSwatch(
    name: 'White',
    light: paletteWhite,
    usage:
        'Light nav, surface, figure fill, labels on blue. Android splash and timer icon. iOS launch screens.',
  ),
  PaletteSwatch(
    name: 'Nav',
    light: paletteWhite,
    dark: paletteDarkNav,
    usage: 'Tab bar.',
  ),
  PaletteSwatch(
    name: 'Pick ring',
    light: palettePickRing,
    usage: 'Routine edit ring and side badge.',
  ),
  PaletteSwatch(
    name: 'Ahead',
    light: paletteAhead,
    usage: 'Session marks still ahead.',
  ),
  PaletteSwatch(
    name: 'Clip ground',
    light: paletteClipGround,
    usage:
        'Clip placeholder and video track. Session rest mark uses this even in dark mode.',
  ),
  PaletteSwatch(
    name: 'Buffered',
    light: paletteBuffered,
    usage: 'Buffered video bar.',
  ),
  PaletteSwatch(
    name: 'Discard',
    light: paletteDiscard,
    usage: 'Session Discard.',
  ),
  PaletteSwatch(
    name: 'Done check',
    light: paletteDoneCheck,
    dark: paletteDoneCheckDark,
    usage: 'Routine row and session edge checks.',
  ),
  PaletteSwatch(
    name: 'Passed row',
    light: palettePassedRow,
    dark: palettePassedRowDark,
    usage: 'Passed or hidden exercise rows.',
  ),
  PaletteSwatch(
    name: 'Hurt chip',
    light: paletteHurt,
    usage: 'Tingling, dull, and sharp chips, at quiet 28% and outline 45%.',
  ),
  PaletteSwatch(
    name: 'Spinner track',
    light: paletteCelebrationTrack,
    usage: 'Celebration return spinner.',
  ),
  PaletteSwatch(
    name: 'Confetti',
    light: paletteConfetti,
    usage: 'Celebration burst, with blue.',
  ),
  PaletteSwatch(
    name: 'Black',
    light: paletteBlack,
    usage: 'Light-mode done icons, swatch outline, skip wash at 50%.',
  ),
  PaletteSwatch(
    name: 'Grey',
    light: paletteGrey,
    usage: 'Greyed Home figure. Rest slot mixes blue with grey.',
  ),
  PaletteSwatch(
    name: 'Barrier',
    light: paletteBarrier,
    usage: 'Placement dim, black at 26%.',
  ),
  PaletteSwatch(
    name: 'Dialog barrier',
    light: paletteDialogBarrier,
    usage: 'Material default dialog and sheet barrier, black 54%.',
  ),
  PaletteSwatch(
    name: 'Clear',
    light: paletteTransparent,
    usage: 'Unselected chips and calendar cells.',
  ),
  PaletteSwatch(
    name: 'Black 38%',
    light: paletteBlack38,
    usage: 'Video overlay shadow.',
  ),
];

/// Notes under Other colors for alphas, mixes, and framework paints.
const otherPaletteNotes = <String>[
  'Fade steps: wash 12%, quiet 28%, faint line 35%, outline 45%, muted text 72%. Outlined buttons and field borders use ink at 45%. Muted menu text uses ink at 72%.',
  'Blue uses wash 12%, quiet 28%, faint line 35%, and outline 45%.',
  'Paper at 94% is the floating pill. Hurt chips use quiet 28% and outline 45%. Disabled sets fill uses outline 45%. Animation speed greys the ink at faint line 35%, then that grey at outline 45%.',
  'Rest-slot fill mixes blue with grey, then paper with that mix. Home highlight washes surface toward blue at quiet 28%.',
  'History editor always uses light ink #1E2A4A and light paper #F4F6FB. History calendar current day always uses light blue #2F6FED.',
  'Material 3 ColorScheme.fromSeed of the theme blue paints default filled buttons, dialogs, snack bars, and chips. Routine marks and history stills use onSurface at quiet 28%. Elevation shadows sit on the menu, slot sheet, Home cards, and the routine count badge.',
  'Hold defaults also live here. Animations edits the live hold colors.',
];
