import 'package:flutter/material.dart';

const mendingInk = Color(0xFF1E2A4A);
const mendingBlue = Color(0xFF2F6FED);
const mendingPaper = Color(0xFFF4F6FB);

/// App colors. Light values stay available as [mendingInk], [mendingBlue],
/// and [mendingPaper] for defaults that have no [BuildContext].
class MendingColors extends ThemeExtension<MendingColors> {
  const MendingColors({
    required this.ink,
    required this.paper,
    required this.blue,
    required this.nav,
    required this.surface,
    required this.figureFill,
    required this.isDark,
  });

  static const light = MendingColors(
    ink: mendingInk,
    paper: mendingPaper,
    blue: mendingBlue,
    nav: Colors.white,
    surface: Colors.white,
    figureFill: Colors.white,
    isDark: false,
  );

  static const dark = MendingColors(
    ink: Color(0xFFE6EAF3),
    paper: Color(0xFF141820),
    blue: Color(0xFF7AA2FF),
    nav: Color(0xFF1C2230),
    surface: Color(0xFF1C2230),
    figureFill: Colors.white,
    isDark: true,
  );

  final Color ink;
  final Color paper;
  final Color blue;
  final Color nav;
  final Color surface;

  /// Body shapes stay light in both themes.
  final Color figureFill;
  final bool isDark;

  static MendingColors of(BuildContext context) {
    return Theme.of(context).extension<MendingColors>() ?? light;
  }

  @override
  MendingColors copyWith({
    Color? ink,
    Color? paper,
    Color? blue,
    Color? nav,
    Color? surface,
    Color? figureFill,
    bool? isDark,
  }) {
    return MendingColors(
      ink: ink ?? this.ink,
      paper: paper ?? this.paper,
      blue: blue ?? this.blue,
      nav: nav ?? this.nav,
      surface: surface ?? this.surface,
      figureFill: figureFill ?? this.figureFill,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  MendingColors lerp(MendingColors? other, double t) {
    if (other == null) return this;
    return MendingColors(
      ink: Color.lerp(ink, other.ink, t)!,
      paper: Color.lerp(paper, other.paper, t)!,
      blue: Color.lerp(blue, other.blue, t)!,
      nav: Color.lerp(nav, other.nav, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      figureFill: Color.lerp(figureFill, other.figureFill, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension MendingThemeContext on BuildContext {
  MendingColors get mending => MendingColors.of(this);
}

ThemeData mendingTheme(MendingColors colors) {
  final scheme = ColorScheme.fromSeed(
    seedColor: colors.blue,
    brightness: colors.isDark ? Brightness.dark : Brightness.light,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: colors.isDark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    extensions: [colors],
    scaffoldBackgroundColor: colors.paper,
    appBarTheme: AppBarTheme(
      backgroundColor: colors.paper,
      foregroundColor: colors.ink,
      elevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.nav,
      indicatorColor: colors.blue.withValues(alpha: 0.16),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          color: selected ? colors.blue : colors.ink,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          fontSize: 12,
        );
      }),
    ),
  );
}

/// Empty band under the tab icons. An iPhone with no home button uses 34.
/// Android uses this when its own inset is shorter, so both keep the same gap.
/// A taller system bar still uses its own inset.
const matchedBottomGap = 34.0;

/// A vertical band as a share of the screen height.
///
/// Under 600 wide, the band is [phoneShare] of the height. At 600 and wider
/// it is [wideShare], clamped so a short or tall window stays a control size.
double heightShare(
  BuildContext context, {
  required double phoneShare,
  required double wideShare,
  double min = 44,
  double max = 80,
}) {
  final size = MediaQuery.sizeOf(context);
  if (size.width < 600) return size.height * phoneShare;
  return (size.height * wideShare).clamp(min, max);
}

/// A stadium that floats over a list. The fill is mostly the page color, so
/// the rows show through a little, and the list stays visible on both sides.
class FloatingPill extends StatelessWidget {
  const FloatingPill({super.key, required this.child, this.outline = true});

  final Widget child;
  final bool outline;

  @override
  Widget build(BuildContext context) {
    final colors = context.mending;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.86,
      ),
      child: Material(
        color: colors.paper.withValues(alpha: 0.94),
        clipBehavior: Clip.antiAlias,
        shape: StadiumBorder(
          side: outline
              ? BorderSide(color: colors.ink.withValues(alpha: 0.45))
              : BorderSide.none,
        ),
        child: child,
      ),
    );
  }
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Calendar day only, such as `Nov 24`.
String monthDay(DateTime time) {
  final local = time.toLocal();
  return '${_months[local.month - 1]} ${local.day}';
}

/// Calendar day with the year, such as `Jan 1, 2026`.
String monthDayYear(DateTime time) {
  final local = time.toLocal();
  return '${_months[local.month - 1]} ${local.day}, ${local.year}';
}

String clockLabel(int hour, int minute, {bool use24Hour = true}) {
  final paddedMinute = minute.toString().padLeft(2, '0');
  if (use24Hour) {
    return '${hour.toString().padLeft(2, '0')}:$paddedMinute';
  }
  final onDial = hour % 12 == 0 ? 12 : hour % 12;
  final suffix = hour < 12 ? 'AM' : 'PM';
  return '$onDial:$paddedMinute $suffix';
}

String shortDate(DateTime time, {bool use24Hour = true}) {
  final local = time.toLocal();
  final clock = clockLabel(local.hour, local.minute, use24Hour: use24Hour);
  return '${_months[local.month - 1]} ${local.day} · $clock';
}
