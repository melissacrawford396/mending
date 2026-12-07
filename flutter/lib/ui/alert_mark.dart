import 'package:flutter/material.dart';

import '../domain/alert_mode.dart';
import 'theme.dart';

/// Speaker for the hold alert. Mute draws a line through it. Vibrate keeps
/// the speaker and hides the sound lines.
class AlertMark extends StatelessWidget {
  const AlertMark({super.key, required this.mode, this.size = 26});

  final AlertMode mode;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    final icon = Icon(Icons.volume_up_rounded, color: ink, size: size);
    return SizedBox(
      width: size + 2,
      height: size + 2,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (mode == AlertMode.vibrate)
            ClipRect(clipper: const _KeepLeft(0.66), child: icon)
          else
            icon,
          if (mode == AlertMode.off)
            Transform.rotate(
              angle: -0.9,
              child: Container(
                key: const Key('vibrate-off'),
                width: 2.5,
                height: size + 2,
                decoration: BoxDecoration(
                  color: ink,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _KeepLeft extends CustomClipper<Rect> {
  const _KeepLeft(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) {
    return Rect.fromLTWH(0, 0, size.width * fraction, size.height);
  }

  @override
  bool shouldReclip(_KeepLeft oldClipper) => oldClipper.fraction != fraction;
}
