import 'package:flutter/material.dart';

import '../theme/gallery_colors.dart';

/// Two-column list of labels and values (the viewer's "Informações").
class KeyValueTable extends StatelessWidget {
  const KeyValueTable({
    super.key,
    required this.rows,
    this.actions = const {},
    this.labelFlex = 2,
    this.valueFlex = 3,
  });

  final List<(String label, String value)> rows;

  /// A button shown right after the value, by row index.
  final Map<int, Widget> actions;
  final int labelFlex;
  final int valueFlex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = GalleryColors.of(context).muted;
    Widget row(String label, String value, Widget? action) {
      final text = Text(
        value,
        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
      );
      return Row(
        crossAxisAlignment: action == null ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: labelFlex,
            child: Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
          ),
          Expanded(
            flex: valueFlex,
            child: action == null
                ? text
                : Row(
                    children: [
                      Flexible(child: text),
                      action,
                    ],
                  ),
          ),
        ],
      );
    }

    return Column(
      children: [
        for (final (index, (label, value)) in rows.indexed)
          if (actions[index] case final action?)
            row(label, value, action)
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: MergeSemantics(child: row(label, value, null)),
            ),
      ],
    );
  }
}
