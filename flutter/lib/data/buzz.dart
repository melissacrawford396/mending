import 'package:vibration/vibration.dart';

/// Phone buzz when a hold ends. Tests replace this.
Future<void> Function() buzzPhone = _deviceBuzz;

Future<void> _deviceBuzz() async {
  try {
    if (!await Vibration.hasVibrator()) return;
    await Vibration.vibrate(pattern: const [0, 160, 80, 160]);
  } catch (_) {}
}
