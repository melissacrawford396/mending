import 'package:flutter/material.dart';

import '../domain/data_export.dart';
import '../domain/text_size.dart';
import '../state/mending_scope.dart';
import 'alert_mark.dart';
import 'animation_page.dart';
import 'disclaimer_page.dart';
import 'notifications_page.dart';
import 'profile_page.dart';
import 'share_export.dart';
import 'outline_controls.dart';
import 'session_host.dart';
import 'theme.dart';
import 'trash_page.dart';

class AppMenuButton extends StatefulWidget {
  const AppMenuButton({super.key});

  @override
  State<AppMenuButton> createState() => _AppMenuButtonState();
}

class _AppMenuButtonState extends State<AppMenuButton> {
  OverlayEntry? _entry;

  void _close() {
    _entry?.remove();
    _entry = null;
  }

  void _open() {
    final box = context.findRenderObject()! as RenderBox;
    final confirmEnd = SessionHost.maybeOf(context)?.confirmEnd;
    _entry = OverlayEntry(
      builder: (_) => _AppMenu(
        anchor: box.localToGlobal(Offset.zero),
        anchorSize: box.size,
        onClose: _close,
        confirmEnd: confirmEnd,
      ),
    );
    Overlay.of(context).insert(_entry!);
  }

  @override
  void dispose() {
    _close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const Key('app-menu'),
      tooltip: 'Menu',
      onPressed: () => _entry == null ? _open() : _close(),
      icon: const Icon(Icons.menu),
    );
  }
}

class _AppMenu extends StatefulWidget {
  const _AppMenu({
    required this.anchor,
    required this.anchorSize,
    required this.onClose,
    this.confirmEnd,
  });

  final Offset anchor;
  final Size anchorSize;
  final VoidCallback onClose;
  final Future<bool> Function()? confirmEnd;

  @override
  State<_AppMenu> createState() => _AppMenuState();
}

class _AppMenuState extends State<_AppMenu> {
  var _advanced = false;

  @override
  Widget build(BuildContext context) {
    final model = MendingScope.of(context);
    final colors = context.mending;
    final ink = colors.ink;
    final media = MediaQuery.of(context);
    final top = widget.anchor.dy + widget.anchorSize.height;
    final room = media.size.height - top - media.padding.bottom - 8;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: widget.onClose,
            behavior: HitTestBehavior.opaque,
            child: const SizedBox.expand(),
          ),
        ),
        Positioned(
          top: top,
          right: 8,
          width: 280,
          child: Material(
            color: colors.surface,
            elevation: 6,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: room < 0 ? 0 : room),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      key: const Key('menu-profile'),
                      title: Text(
                        model.activeProfile.name,
                        style: TextStyle(color: ink),
                      ),
                      trailing: Icon(Icons.chevron_right, color: ink),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        widget.onClose();
                        navigator.push(
                          MaterialPageRoute<void>(
                            builder: (_) => const ProfilePage(),
                          ),
                        );
                      },
                    ),
                    ListTile(
                      key: const Key('menu-log-out'),
                      title: Text('Log out', style: TextStyle(color: ink)),
                      onTap: () async {
                        widget.onClose();
                        final allowed = await widget.confirmEnd?.call() ?? true;
                        if (!allowed) return;
                        await model.signOut();
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Text size', style: TextStyle(color: ink)),
                                Text(
                                  textSizeLabels[model.textSize],
                                  key: const Key('text-size-label'),
                                  style: TextStyle(
                                    color: ink.withValues(
                                      alpha: paletteMutedAlpha,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CircleIconButton(
                            buttonKey: const Key('text-size-smaller'),
                            tooltip: 'Smaller text',
                            icon: Icons.remove,
                            plain: true,
                            foreground: ink,
                            onPressed: model.textSize <= 0
                                ? null
                                : () => model.setTextSize(model.textSize - 1),
                          ),
                          CircleIconButton(
                            buttonKey: const Key('text-size-larger'),
                            tooltip: 'Larger text',
                            icon: Icons.add,
                            plain: true,
                            foreground: ink,
                            onPressed:
                                model.textSize >= textSizeScales.length - 1
                                ? null
                                : () => model.setTextSize(model.textSize + 1),
                          ),
                        ],
                      ),
                    ),
                    ListTile(
                      key: const Key('menu-notifications'),
                      title: Text(
                        'Notifications',
                        style: TextStyle(color: ink),
                      ),
                      trailing: Icon(Icons.chevron_right, color: ink),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        widget.onClose();
                        navigator.push(
                          MaterialPageRoute<void>(
                            builder: (_) => const NotificationsPage(),
                          ),
                        );
                      },
                    ),
                    ListTile(
                      key: const Key('vibrate'),
                      leading: AlertMark(mode: model.alert),
                      title: Text('Hold alert', style: TextStyle(color: ink)),
                      subtitle: Text(
                        model.alert.label,
                        style: TextStyle(
                          color: ink.withValues(alpha: paletteMutedAlpha),
                        ),
                      ),
                      onTap: model.cycleAlert,
                    ),
                    ListTile(
                      key: const Key('menu-animations'),
                      title: Text('Colors', style: TextStyle(color: ink)),
                      trailing: Icon(Icons.chevron_right, color: ink),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        widget.onClose();
                        navigator.push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AnimationPage(),
                          ),
                        );
                      },
                    ),
                    ListTile(
                      key: const Key('weight-unit'),
                      title: Text('Weight unit', style: TextStyle(color: ink)),
                      subtitle: Text(
                        model.weightUnit.suffix,
                        style: TextStyle(
                          color: ink.withValues(alpha: paletteMutedAlpha),
                        ),
                      ),
                      onTap: model.cycleWeightUnit,
                    ),
                    SwitchListTile(
                      key: const Key('dark-mode'),
                      title: Text('Dark mode', style: TextStyle(color: ink)),
                      value: model.darkMode,
                      onChanged: model.setDarkMode,
                    ),
                    SwitchListTile(
                      key: const Key('use-24-hour'),
                      title: Text('24-hour time', style: TextStyle(color: ink)),
                      value: model.use24Hour,
                      onChanged: model.setUse24Hour,
                    ),
                    SwitchListTile(
                      key: const Key('idle-timeout'),
                      title: Text('Idle timeout', style: TextStyle(color: ink)),
                      value: model.idleTimeout,
                      onChanged: model.setIdleTimeout,
                    ),
                    ListTile(
                      key: const Key('menu-advanced'),
                      title: Text('Advanced', style: TextStyle(color: ink)),
                      trailing: Icon(
                        _advanced ? Icons.expand_less : Icons.expand_more,
                        color: ink,
                      ),
                      onTap: () => setState(() => _advanced = !_advanced),
                    ),
                    if (_advanced) ...[
                      ListTile(
                        key: const Key('menu-export'),
                        contentPadding: const EdgeInsets.only(
                          left: 32,
                          right: 16,
                        ),
                        title: Text('Export', style: TextStyle(color: ink)),
                        onTap: () {
                          final json = dataExportJson(
                            exercises: [
                              for (final row in model.exercises)
                                if (row.user == model.activeProfileId) row,
                            ],
                            completions: [
                              for (final row in model.completions)
                                if (row.user == model.activeProfileId) row,
                            ],
                            animation: model.look.export(model.hold),
                          );
                          widget.onClose();
                          shareExport(json);
                        },
                      ),
                      ListTile(
                        key: const Key('menu-export-exercises'),
                        contentPadding: const EdgeInsets.only(
                          left: 32,
                          right: 16,
                        ),
                        title: Text(
                          'Export added exercises',
                          style: TextStyle(color: ink),
                        ),
                        onTap: () async {
                          final bytes = await model.addedExercisesZip();
                          if (!mounted) return;
                          widget.onClose();
                          await shareExerciseBundle(bytes);
                        },
                      ),
                      Tooltip(
                        message: 'Open Trash',
                        child: ListTile(
                          key: const Key('menu-trash'),
                          contentPadding: const EdgeInsets.only(
                            left: 32,
                            right: 16,
                          ),
                          title: Text('Trash', style: TextStyle(color: ink)),
                          onTap: () {
                            final navigator = Navigator.of(context);
                            widget.onClose();
                            navigator.push(
                              MaterialPageRoute<void>(
                                builder: (_) => const TrashPage(),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                    ListTile(
                      key: const Key('menu-legal'),
                      title: Text('Legal', style: TextStyle(color: ink)),
                      trailing: Icon(Icons.chevron_right, color: ink),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        widget.onClose();
                        navigator.push(
                          MaterialPageRoute<void>(
                            builder: (_) => const DisclaimerPage(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
