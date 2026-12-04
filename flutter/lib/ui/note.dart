import 'package:flutter/material.dart';

/// Replaces any note already on screen.
void showNote(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.removeCurrentSnackBar();
  messenger.showSnackBar(SnackBar(content: Text(message)));
}

void showPassNote(BuildContext context, bool passed) {
  showNote(
    context,
    passed
        ? 'Passed. It is grey and off your starred list.'
        : 'Cleared the pass.',
  );
}

void showStarNote(BuildContext context, bool starred) {
  showNote(
    context,
    starred
        ? 'Starred. It is light green and on your starred list.'
        : 'Unstarred.',
  );
}
