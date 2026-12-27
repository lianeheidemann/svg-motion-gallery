import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../data/svg_document.dart';
import '../l10n/l10n.dart';
import 'dialogs.dart';
import 'notices.dart';

/// File actions offered from the gallery card and the viewer.
enum SvgAction { rename, duplicate, share, delete }

/// "⋮" menu with file actions. The same widget (and the same handlers)
/// serves every screen; each screen only picks which [actions] to show so a
/// screen never offers the same action twice.
class SvgActionsMenu extends StatelessWidget {
  const SvgActionsMenu({
    super.key,
    required this.document,
    this.actions,
    this.onDeleted,
    this.onDuplicated,
  });

  final SvgDocument document;

  /// Defaults to every action.
  final List<SvgAction>? actions;
  final VoidCallback? onDeleted;
  final ValueChanged<SvgDocument>? onDuplicated;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopupMenuButton<SvgAction>(
      tooltip: l10n.moreActions,
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (action) =>
          runSvgAction(context, action, document, onDeleted: onDeleted, onDuplicated: onDuplicated),
      itemBuilder: (context) => [
        for (final action in actions ?? SvgAction.values)
          PopupMenuItem(
            value: action,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(switch (action) {
                SvgAction.rename => Icons.drive_file_rename_outline_rounded,
                SvgAction.duplicate => Icons.copy_all_rounded,
                SvgAction.share => Icons.share_rounded,
                SvgAction.delete => Icons.delete_outline_rounded,
              }),
              title: Text(switch (action) {
                SvgAction.rename => l10n.actionRename,
                SvgAction.duplicate => l10n.actionDuplicate,
                SvgAction.share => l10n.actionShare,
                SvgAction.delete => l10n.actionDelete,
              }),
            ),
          ),
      ],
    );
  }
}

/// Runs [action] on [document]; used by [SvgActionsMenu] and by buttons
/// that expose one action directly (e.g. the viewer's share icon).
Future<void> runSvgAction(
  BuildContext context,
  SvgAction action,
  SvgDocument document, {
  VoidCallback? onDeleted,
  ValueChanged<SvgDocument>? onDuplicated,
}) async {
  final services = AppScope.of(context);
  final library = services.library;
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  switch (action) {
    case SvgAction.rename:
      final name = await showTextInputDialog(
        context,
        title: l10n.renameTitle,
        label: l10n.fileName,
        initial: document.name,
        confirm: l10n.actionRename,
      );
      if (name != null && name.trim().isNotEmpty) {
        final renamed = await library.rename(document, name);
        if (renamed == null) messenger.showNotice(l10n.renameFailed);
      }
    case SvgAction.duplicate:
      final copy = await library.duplicate(document);
      if (copy == null) {
        messenger.showNotice(l10n.duplicateFailed(document.name));
        return;
      }
      messenger.showNotice(l10n.duplicated(copy.name));
      onDuplicated?.call(copy);
    case SvgAction.share:
      final box = context.findRenderObject() as RenderBox?;
      final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
      try {
        // A phone file's markup is read on demand.
        await library.ensureContent(document);
        if (!library.hasContent(document)) {
          messenger.showNotice(l10n.shareFailed);
          return;
        }
        await services.sharer.share(document.name, library.contentOf(document), origin: origin);
      } catch (_) {
        messenger.showNotice(l10n.shareFailed);
      }
    case SvgAction.delete:
      final onDevice = document.isOnDevice;
      final confirmed = await showConfirmDialog(
        context,
        title: onDevice ? l10n.deleteDeviceTitle : l10n.deleteTitle,
        message: onDevice
            ? l10n.deleteDeviceMessage(document.name)
            : l10n.deleteMessage(document.name),
        confirm: l10n.actionDelete,
        destructive: true,
      );
      if (confirmed) {
        final deleted = await library.delete(document);
        messenger.showNotice(
          deleted ? l10n.deleted(document.name) : l10n.deleteFailed(document.name),
        );
        if (deleted) onDeleted?.call();
      }
  }
}
