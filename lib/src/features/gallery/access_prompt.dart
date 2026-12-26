import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../state/library_controller.dart';
import '../../widgets/dialogs.dart';

/// Explains why the gallery wants file access and sends the user to the
/// system screen that allows it. Asked once, ever.
Future<void> promptForDeviceAccess(BuildContext context, LibraryController library) async {
  if (!await library.shouldPromptForDevice()) return;
  await library.markDevicePrompted();
  if (!context.mounted) return;
  final l10n = context.l10n;
  final allow = await showChoiceDialog(
    context,
    icon: Icons.sd_storage_outlined,
    title: l10n.devicePromptTitle,
    message: l10n.devicePromptMessage,
    confirm: l10n.deviceAllow,
    confirmKey: const Key('device-allow'),
    decline: l10n.deviceNotNow,
  );
  if (allow == true) await library.requestDeviceAccess();
}
