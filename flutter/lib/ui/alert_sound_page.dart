import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/alert_mode.dart';
import '../state/app_model.dart';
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
  AppModel? _devices;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _devices = MendingScope.of(context);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  @override
  void dispose() {
    final model = _devices;
    if (model != null) unawaited(model.stopSound());
    super.dispose();
  }

  Future<void> _load() async {
    final sounds = await MendingScope.of(context).alertSounds();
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
                      await MendingScope.of(context).playSound(sound.uri);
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
