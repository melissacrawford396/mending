import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Phone widths use a larger share of the screen than a desktop window.
double exerciseTitleSize(double width) {
  if (width < 600) return width * 0.058;
  return (width * 0.024).clamp(22.0, 32.0);
}

StrutStyle exerciseTitleStrut(TextStyle style) {
  return StrutStyle(
    fontSize: style.fontSize,
    height: style.height,
    leading: 0,
    fontWeight: style.fontWeight,
    forceStrutHeight: true,
  );
}

/// Pinned title beside the back arrow. A long name wraps while the page is at
/// the top. Scrolling keeps the first line and lets the rest move away.
class CollapsingTitleDelegate extends SliverPersistentHeaderDelegate {
  CollapsingTitleDelegate({
    required this.text,
    required this.style,
    required this.textScaler,
    required this.screenWidth,
    required this.topInset,
    required this.background,
    required this.title,
    required this.trailingWidth,
    required this.trailingBuilder,
    this.onScrim,
  }) : _measure = _TitleMeasure.compute(
         text: text,
         style: style,
         textScaler: textScaler,
         maxWidth: _titleMaxWidth(screenWidth, trailingWidth),
       );

  final String text;
  final TextStyle style;
  final TextScaler textScaler;
  final double screenWidth;
  final double topInset;
  final Color background;
  final Widget title;
  final double trailingWidth;
  final Widget Function(double lineHeight) trailingBuilder;

  /// Grey tap target drawn over the title. Used while several rows are edited.
  final VoidCallback? onScrim;
  final _TitleMeasure _measure;

  static const _edge = 4.0;
  static const _backSlot = 40.0;
  static const _gap = 4.0;
  static const _above = 6.0;
  static const _tail = 4.0;

  static double _titleMaxWidth(double screenWidth, double trailingWidth) {
    final width =
        screenWidth - _edge - _backSlot - _gap - _gap - trailingWidth - _edge;
    return width < 1 ? 1 : width;
  }

  bool get _oneLine => _measure.full <= _measure.first + 0.5;

  @override
  double get minExtent =>
      topInset + _above + _measure.first + (_oneLine ? _tail : 0);

  @override
  double get maxExtent => topInset + _above + _measure.full + _tail;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final current = (maxExtent - shrinkOffset).clamp(minExtent, maxExtent);
    final line = _measure.first;
    final bar = ColoredBox(
      color: background,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minHeight: maxExtent,
          maxHeight: maxExtent,
          child: Padding(
            padding: EdgeInsets.only(
              top: topInset + _above,
              left: _edge,
              right: _edge,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _backSlot,
                  height: line,
                  child: IconButton(
                    tooltip: 'Back',
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    constraints: BoxConstraints.tightFor(
                      width: _backSlot,
                      height: line,
                    ),
                    onPressed: () => Navigator.maybePop(context),
                    icon: Icon(
                      Icons.arrow_back,
                      color: style.color,
                      size: math.min(24, line),
                    ),
                  ),
                ),
                const SizedBox(width: _gap),
                Expanded(child: title),
                const SizedBox(width: _gap),
                SizedBox(
                  width: trailingWidth,
                  height: line,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: trailingBuilder(line),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return SizedBox(
      key: const Key('collapsing-title'),
      height: current,
      child: Stack(
        children: [
          bar,
          if (onScrim != null)
            Positioned.fill(
              child: GestureDetector(
                key: const Key('edit-multiple-scrim'),
                onTap: onScrim,
                behavior: HitTestBehavior.opaque,
                child: const ColoredBox(color: Color(0x42000000)),
              ),
            ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(CollapsingTitleDelegate oldDelegate) {
    return text != oldDelegate.text ||
        style != oldDelegate.style ||
        textScaler.scale(1) != oldDelegate.textScaler.scale(1) ||
        screenWidth != oldDelegate.screenWidth ||
        topInset != oldDelegate.topInset ||
        background != oldDelegate.background ||
        trailingWidth != oldDelegate.trailingWidth ||
        title != oldDelegate.title ||
        onScrim != oldDelegate.onScrim;
  }
}

class _TitleMeasure {
  const _TitleMeasure({required this.first, required this.full});

  final double first;
  final double full;

  static _TitleMeasure compute({
    required String text,
    required TextStyle style,
    required TextScaler textScaler,
    required double maxWidth,
  }) {
    final sample = text.isEmpty ? 'Name' : text;
    final painter = TextPainter(
      text: TextSpan(text: sample, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      strutStyle: exerciseTitleStrut(style),
    )..layout(maxWidth: maxWidth);
    final metrics = painter.computeLineMetrics();
    final fallback = textScaler.scale(
      (style.fontSize ?? 20) * (style.height ?? 1),
    );
    final first = metrics.isEmpty ? fallback : metrics.first.height;
    final full = metrics.isEmpty
        ? fallback
        : metrics.fold<double>(0, (sum, line) => sum + line.height);
    painter.dispose();
    return _TitleMeasure(first: first, full: math.max(full, first));
  }
}
