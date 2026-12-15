import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../domain/body_area.dart';
import 'theme.dart';

/// The outline for a body area. Files live in the repo's `body-icons/` folder.
String bodyIconAsset(BodyArea area) {
  final name = switch (area) {
    BodyArea.upperBack => 'upper-back',
    BodyArea.lowerBack => 'lower-back',
    BodyArea.wholeBody => 'whole-body',
    _ => area.name,
  };
  return 'assets/body-icons/$name.svg';
}

class BodyAreaIcon extends StatelessWidget {
  const BodyAreaIcon({
    super.key,
    required this.area,
    this.size = 40,
    this.reveal = 1,
  });

  final BodyArea area;
  final double size;

  /// 1 is ready, so the ring is gone. 0 has just finished, so the ring is
  /// whole. The ring disappears clockwise from 12 o'clock as this grows.
  final double reveal;

  @override
  Widget build(BuildContext context) {
    Widget picture({double? edge}) {
      return SvgPicture.asset(
        bodyIconAsset(area),
        width: edge,
        height: edge,
        semanticsLabel: area.label,
        colorFilter: ColorFilter.mode(context.mending.ink, BlendMode.srcIn),
      );
    }

    if (reveal >= 1) {
      return Tooltip(message: area.label, child: picture(edge: size));
    }
    final stroke = size * 0.14;
    final inner = size - stroke * 2;
    return Tooltip(
      message: area.label,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: EdgeInsets.all(stroke),
              child: picture(edge: inner),
            ),
            CustomPaint(
              painter: _RingPainter(
                reveal: reveal,
                color: context.mending.blue,
                stroke: stroke,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A thick ring erased clockwise from 12 o'clock.
class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.reveal,
    required this.color,
    required this.stroke,
  });

  final double reveal;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final left = (1 - reveal).clamp(0.0, 1.0);
    if (left <= 0) return;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    final start = -math.pi / 2 + reveal.clamp(0.0, 1.0) * math.pi * 2;
    canvas.drawArc(
      arc,
      start,
      left * math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.reveal != reveal ||
      oldDelegate.color != color ||
      oldDelegate.stroke != stroke;
}
