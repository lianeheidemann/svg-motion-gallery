import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../data/svg_document.dart';
import '../l10n/l10n.dart';

/// Heart toggle shared by the gallery card and the viewer.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, required this.document, this.compact = false});

  final SvgDocument document;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final library = AppScope.of(context).library;
    final l10n = context.l10n;
    final favorite = document.isFavorite;
    final color = Theme.of(context).colorScheme.primary;
    return IconButton(
      tooltip: favorite ? l10n.removeFavorite : l10n.addFavorite,
      isSelected: favorite,
      style: compact
          ? IconButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.surface.withValues(alpha: .7),
              minimumSize: const Size(36, 36),
              fixedSize: const Size(36, 36),
              padding: EdgeInsets.zero,
            )
          : null,
      onPressed: () => library.toggleFavorite(document),
      icon: Icon(
        favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        color: favorite ? color : null,
        size: compact ? 20 : null,
      ),
    );
  }
}
