import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'theme.dart';

/// A rest between exercises. Pops true to continue the routine, false to stop.
class RestCountdownPage extends StatefulWidget {
  const RestCountdownPage({super.key, required this.seconds});

  final int seconds;

  @override
  State<RestCountdownPage> createState() => _RestCountdownPageState();
}

class _RestCountdownPageState extends State<RestCountdownPage>
    with SingleTickerProviderStateMixin {
  late final DateTime _ends = DateTime.now().add(
    Duration(seconds: widget.seconds),
  );
  Ticker? _ticker;
  var _left = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) {
      if (!mounted || _left) return;
      if (!DateTime.now().isBefore(_ends)) {
        _leave(true);
        return;
      }
      setState(() {});
    })..start();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  int get _remaining {
    final left = _ends.difference(DateTime.now()).inSeconds;
    return left < 0 ? 0 : left;
  }

  void _leave(bool goOn) {
    if (_left || !mounted) return;
    _left = true;
    _ticker?.stop();
    Navigator.of(context).pop(goOn);
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave(false);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Rest')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: Column(
              children: [
                const Spacer(),
                Icon(
                  Icons.bedtime_rounded,
                  size: 72,
                  color: context.mending.blue,
                ),
                const SizedBox(height: 16),
                Text(
                  '${_remaining}s',
                  style: TextStyle(
                    color: ink,
                    fontSize: 52,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const Spacer(),
                FilledButton(
                  key: const Key('rest-skip'),
                  onPressed: () => _leave(true),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: const Text('Skip rest'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
