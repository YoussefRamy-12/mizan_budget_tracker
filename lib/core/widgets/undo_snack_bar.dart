import 'dart:async';

import 'package:flutter/material.dart';

const Duration minimumUndoSnackBarDuration = Duration(seconds: 5);

/// Shows an Undo action that remains available for [duration], then dismisses.
///
/// Action-bearing SnackBars are persistent by default in Flutter. Setting
/// [SnackBar.persist] to false enables ScaffoldMessenger's normal timeout.
/// The visibility fallback also covers route transitions where the messenger
/// may not schedule its timeout until the owning route becomes current.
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

  Timer? visibilityFallback;
  var undoInvoked = false;
  var closed = false;
  late final ScaffoldFeatureController<SnackBar, SnackBarClosedReason>
      controller;

  controller = ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: content,
      duration: duration,
      persist: false,
      backgroundColor: backgroundColor,
      behavior: behavior,
      onVisible: () {
        // ScaffoldMessenger normally handles this timeout. This fallback
        // starts only once this particular SnackBar is visible, so queued
        // SnackBars retain their own full duration.
        visibilityFallback = Timer(
          duration + const Duration(milliseconds: 300),
          () {
            if (!closed && !undoInvoked) controller.close();
          },
        );
      },
      action: SnackBarAction(
        label: undoLabel,
        onPressed: () {
          undoInvoked = true;
          visibilityFallback?.cancel();
          onUndo();
        },
      ),
    ),
  );

  unawaited(controller.closed.whenComplete(() {
    closed = true;
    visibilityFallback?.cancel();
  }));

  return controller;
}
