import 'package:flutter/material.dart';

import '../../../../l10n/l10n.dart';

/// Every place [query] appears in [text], in any letter case.
List<TextRange> findInCode(String text, String query) => query.isEmpty
    ? const []
    : [
        for (final match in RegExp(RegExp.escape(query), caseSensitive: false).allMatches(text))
          TextRange(start: match.start, end: match.end),
      ];

/// Search field with the match count and previous / next / close buttons.
class CodeSearchBar extends StatelessWidget {
  const CodeSearchBar({
    super.key,
    required this.query,
    required this.count,
    required this.index,
    required this.onChanged,
    required this.onStep,
    required this.onClose,
  });

  final TextEditingController query;

  /// How many matches there are and which one is shown.
  final int count;
  final int index;
  final VoidCallback onChanged;

  /// Goes to the next (1) or the previous (-1) match.
  final ValueChanged<int> onStep;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('code-search-field'),
              controller: query,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: (_) => onChanged(),
              onSubmitted: (_) => onStep(1),
              decoration: InputDecoration(
                isDense: true,
                hintText: l10n.searchCode,
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
              ),
            ),
          ),
          if (query.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                key: const Key('code-search-count'),
                count == 0 ? '0' : '${index + 1}/$count',
              ),
            ),
          IconButton(
            key: const Key('code-search-previous'),
            tooltip: l10n.searchPrevious,
            visualDensity: VisualDensity.compact,
            onPressed: count == 0 ? null : () => onStep(-1),
            icon: const Icon(Icons.keyboard_arrow_up_rounded),
          ),
          IconButton(
            key: const Key('code-search-next'),
            tooltip: l10n.searchNext,
            visualDensity: VisualDensity.compact,
            onPressed: count == 0 ? null : () => onStep(1),
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
          ),
          IconButton(
            key: const Key('code-search-close'),
            tooltip: l10n.searchClose,
            visualDensity: VisualDensity.compact,
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}
