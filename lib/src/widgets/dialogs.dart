import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

/// Offers two ways on: true for [confirm], false for [decline], null when the
/// dialog was dismissed without choosing.
Future<bool?> showChoiceDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
  required String decline,
  IconData? icon,
  Key? confirmKey,
  bool destructive = false,
}) => showDialog<bool>(
  context: context,
  builder: (context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: icon == null ? null : Icon(icon, color: colors.primary),
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(decline)),
        FilledButton(
          key: confirmKey,
          style: destructive ? FilledButton.styleFrom(backgroundColor: colors.error) : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirm),
        ),
      ],
    );
  },
);

/// Asks a yes/no question. Returns true when confirmed.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
  bool destructive = false,
}) async =>
    await showChoiceDialog(
      context,
      title: title,
      message: message,
      confirm: confirm,
      decline: context.l10n.cancel,
      destructive: destructive,
    ) ??
    false;

/// Single text field dialog. Returns null when cancelled.
Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  required String label,
  required String initial,
  required String confirm,
}) => showDialog<String>(
  context: context,
  builder: (_) => _TextInputDialog(title: title, label: label, initial: initial, confirm: confirm),
);

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.label,
    required this.initial,
    required this.confirm,
  });

  final String title;
  final String label;
  final String initial;
  final String confirm;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      decoration: InputDecoration(labelText: widget.label),
      onSubmitted: (value) => Navigator.pop(context, value),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.cancel)),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: Text(widget.confirm),
      ),
    ],
  );
}
