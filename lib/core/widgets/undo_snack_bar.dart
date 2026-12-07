import 'package:flutter/material.dart';

const Duration minimumUndoSnackBarDuration = Duration(seconds: 5);

/// Shows an Undo action that remains available for [duration], then dismisses.
///
/// Action-bearing SnackBars are persistent by default in Flutter. Setting
/// [SnackBar.persist] to false is required for the duration timer to take
/// effect. Undo affordances must remain visible for at least five seconds so
/// they remain accessible to users who need more time to act.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showUndoSnackBar(
  BuildContext context, {
  required Widget content,
  required String undoLabel,
  required VoidCallback onUndo,
  Duration duration = minimumUndoSnackBarDuration,
  Color? backgroundColor,
  SnackBarBehavior behavior = SnackBarBehavior.floating,
}) {
  if (duration < minimumUndoSnackBarDuration) {
    throw ArgumentError.value(
      duration,
      'duration',
      'Undo SnackBars must remain visible for at least five seconds.',
    );
  }

  return ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: content,
      duration: duration,
      persist: false,
      backgroundColor: backgroundColor,
      behavior: behavior,
      action: SnackBarAction(
        label: undoLabel,
        onPressed: onUndo,
      ),
    ),
  );
}
