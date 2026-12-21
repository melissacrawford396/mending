import 'package:flutter/material.dart';

import '../domain/profile.dart';
import '../state/mending_scope.dart';
import 'theme.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final colors = context.mending;
    final ink = colors.ink;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final minHeight = constraints.maxHeight - 48;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: minHeight < 0 ? 0 : minHeight,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Mending',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: ink,
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 32),
                    for (final profile in model.profiles) ...[
                      OutlinedButton(
                        key: Key(
                          profile.id == melissaProfileId
                              ? 'login-melissa'
                              : 'login-${profile.id}',
                        ),
                        onPressed: () => model.signInAs(profile.id),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: ink,
                          minimumSize: const Size.fromHeight(52),
                          side: BorderSide(
                            color: ink.withValues(alpha: paletteAlpha45),
                          ),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: Text(profile.name),
                      ),
                      if (profile != model.profiles.last)
                        const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
