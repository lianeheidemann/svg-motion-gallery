import 'package:flutter/material.dart';

/// The short messages at the bottom of the screen.
///
/// Take the messenger before an `await` (`ScaffoldMessenger.of(context)`), so
/// the message still shows when the screen that started the work is gone.
extension Notices on ScaffoldMessengerState {
  /// Shows [message] after the ones already waiting, or right away in place of
  /// the current one with [replace] (for something that can repeat quickly).
  void showNotice(String message, {bool replace = false}) {
    if (replace) hideCurrentSnackBar();
    showSnackBar(SnackBar(content: Text(message)));
  }
}
