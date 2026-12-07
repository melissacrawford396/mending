import 'package:flutter/material.dart';

import '../data/exercise_timer.dart';
import '../domain/alert_mode.dart';
import '../state/mending_scope.dart';
import 'theme.dart';

/// Picks which of the phone's notification sounds plays when a hold ends.
class AlertSoundPage extends StatefulWidget {
  const AlertSoundPage({super.key});

  @override
  State<AlertSoundPage> createState() => _AlertSoundPageState();
}

class _AlertSoundPageState extends State<AlertSoundPage> {
  List<AlertSound>? _sounds;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    stopAlertSound();
    super.dispose();
  }

  Future<void> _load() async {
    final sounds = await listAlertSounds();
    if (!mounted) return;
    setState(() => _sounds = sounds);
  }

  @override
  Widget build(BuildContext context) {
    final sounds = _sounds;
    final ink = context.mending.ink;
    return Scaffold(
      appBar: AppBar(title: const Text('Alert sound')),
      body: sounds == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
              children: [
                for (final sound in sounds)
                  ListTile(
                    key: Key(
                      sound.uri.isEmpty
                          ? 'alert-sound-default'
                          : 'alert-sound-${sound.uri.hashCode}',
                    ),
                    title: Text(sound.title, style: TextStyle(color: ink)),
                    trailing: _check(sound),
                    onTap: () async {
                      await MendingScope.of(
                        context,
                      ).setAlertSound(uri: sound.uri, title: sound.title);
                      await playAlertSound(sound.uri);
                    },
                  ),
              ],
            ),
    );
  }

  Widget _check(AlertSound sound) {
    final chosen = MendingScope.of(context).alertSound == sound.uri;
    if (!chosen) return const SizedBox(width: 24);
    return Icon(Icons.check_rounded, color: context.mending.blue);
  }
}
