import 'package:flutter/material.dart';

import '../../../../color/color_shuffle.dart';
import '../../../../l10n/l10n.dart';

/// The dice in the card header: opens the ways to draw a new palette.
class ShuffleButton extends StatelessWidget {
  const ShuffleButton({super.key, required this.onSelected});

  final ValueChanged<ShuffleMode> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopupMenuButton<ShuffleMode>(
      tooltip: l10n.shuffleColors,
      icon: const Icon(Icons.casino_rounded),
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final mode in ShuffleMode.values)
          PopupMenuItem(
            key: Key('shuffle-${mode.name}'),
            value: mode,
            child: Text(switch (mode) {
              ShuffleMode.surprise => l10n.shuffleSurprise,
              ShuffleMode.goldenAngle => l10n.shuffleGoldenAngle,
              ShuffleMode.cosine => l10n.shuffleCosine,
              ShuffleMode.classic => l10n.shuffleClassic,
            }),
          ),
      ],
    );
  }
}
