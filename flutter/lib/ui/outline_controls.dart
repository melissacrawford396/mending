import 'package:flutter/material.dart';

import 'theme.dart';

/// Stadium outline for a labeled button.
ButtonStyle stadiumOutline(Color ink) {
  return OutlinedButton.styleFrom(
    foregroundColor: ink,
    side: BorderSide(color: ink.withValues(alpha: paletteAlpha45)),
    shape: const StadiumBorder(),
  );
}

/// Circle outline for an icon. [plain] keeps the menu's text-size buttons.
/// A set [size] locks the button to that square. [compact] is 32.
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.buttonKey,
    required this.tooltip,
    this.icon,
    this.glyph,
    required this.onPressed,
    this.compact = false,
    this.size,
    this.tapShowsTooltip = false,
    this.plain = false,
    this.outlined = true,
    this.foreground,
  }) : assert(icon != null || glyph != null);

  final Key buttonKey;
  final String tooltip;
  final IconData? icon;

  /// Drawn in place of [icon] when the mark is not a Material glyph.
  final Widget? glyph;
  final VoidCallback? onPressed;
  final bool compact;
  final double? size;
  final bool tapShowsTooltip;
  final bool plain;
  final bool outlined;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final ink = foreground ?? context.mending.ink;
    if (plain) {
      return IconButton(
        key: buttonKey,
        tooltip: tooltip,
        onPressed: onPressed,
        icon: glyph ?? Icon(icon!),
        style: IconButton.styleFrom(
          foregroundColor: foreground,
          side: BorderSide(color: ink.withValues(alpha: paletteAlpha45)),
          shape: const CircleBorder(),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      );
    }
    final edge = size ?? (compact ? 32.0 : 40.0);
    final iconSize = size == null ? (compact ? 18.0 : 24.0) : edge * 0.5;
    final button = IconButton(
      key: buttonKey,
      tooltip: tapShowsTooltip ? null : tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        foregroundColor: foreground,
        side: outlined
            ? BorderSide(color: ink.withValues(alpha: paletteAlpha45))
            : BorderSide.none,
        shape: const CircleBorder(),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: size == null
            ? EdgeInsets.all(compact ? 4 : 8)
            : EdgeInsets.zero,
        fixedSize: size == null ? null : Size.square(edge),
        minimumSize: Size.square(edge),
        maximumSize: size == null ? null : Size.square(edge),
        iconSize: iconSize,
      ),
      icon: glyph ?? Icon(icon!, size: iconSize),
    );
    if (!tapShowsTooltip) return button;
    return Tooltip(
      message: tooltip,
      triggerMode: TooltipTriggerMode.tap,
      child: button,
    );
  }
}
