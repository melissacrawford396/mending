import 'package:flutter/material.dart';

import '../state/mending_scope.dart';
import 'new_profile_page.dart';
import 'session_host.dart';
import 'theme.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final colors = context.mending;
    final ink = colors.ink;
    final name = model.activeProfile.name;
    final days = model.daysLogged();
    final dayLabel = days == 1 ? '1 day' : '$days days';
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          Text(
            name,
            style: TextStyle(
              color: ink,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Days logged',
            style: TextStyle(
              color: ink.withValues(alpha: paletteMutedAlpha),
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            dayLabel,
            key: const Key('days-logged'),
            style: TextStyle(
              color: ink,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Profiles are only saved on this phone for now.',
            key: const Key('profile-local-note'),
            style: TextStyle(
              color: ink.withValues(alpha: paletteMutedAlpha),
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          for (final profile in model.profiles)
            ListTile(
              key: Key('profile-${profile.id}'),
              contentPadding: EdgeInsets.zero,
              title: Text(profile.name, style: TextStyle(color: ink)),
              trailing: profile.id == model.activeProfileId
                  ? Icon(Icons.check, color: ink)
                  : null,
              onTap: () async {
                if (profile.id == model.activeProfileId) return;
                final host = SessionHost.maybeOf(context);
                if (host != null) {
                  final allowed = await host.confirmEnd();
                  if (!allowed) return;
                }
                await model.switchProfile(profile.id);
              },
            ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('new-profile'),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const NewProfilePage()),
              );
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: ink,
              minimumSize: const Size.fromHeight(48),
              side: BorderSide(color: ink.withValues(alpha: paletteAlpha45)),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('New profile'),
          ),
        ],
      ),
    );
  }
}
