import 'package:flutter/material.dart';

import 'outline_controls.dart';
import 'theme.dart';

/// Asks before a delete. Outlined buttons are the routine and history day.
/// Text buttons are the movement page and the history editor.
Future<bool> confirmDelete(
  BuildContext context, {
  required String message,
  String? title,
  bool outlined = true,
  bool centerActions = false,
  bool highlightConfirm = false,
  Key? cancelKey,
  Key? confirmKey,
}) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) {
      final ink = context.mending.ink;
      final cancel = outlined
          ? OutlinedButton(
              key: cancelKey,
              onPressed: () => Navigator.of(context).pop(false),
              style: stadiumOutline(ink),
              child: const Text('Cancel'),
            )
          : TextButton(
              key: cancelKey,
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            );
      final confirm = highlightConfirm
          ? FilledButton(
              key: confirmKey,
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: context.mending.blue,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
              ),
              child: const Text('Delete'),
            )
          : outlined
          ? OutlinedButton(
              key: confirmKey,
              onPressed: () => Navigator.of(context).pop(true),
              style: stadiumOutline(ink),
              child: const Text('Delete'),
            )
          : TextButton(
              key: confirmKey,
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            );
      return AlertDialog(
        title: title == null ? null : Text(title),
        content: Text(message),
        actionsAlignment: centerActions ? MainAxisAlignment.center : null,
        actions: [cancel, confirm],
      );
    },
  );
  return yes == true;
}
