import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../../../../l10n/l10n.dart';

/// Tight buttons, so Format, Wrap and Apply share one row when they fit.
const compactButton = ButtonStyle(
  visualDensity: VisualDensity.compact,
  padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10)),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
);

/// Apply: waiting (a dot), applied (a check) or, with an error, a button that
/// takes you to it.
class ApplyCodeButton extends StatelessWidget {
  const ApplyCodeButton({
    super.key,
    required this.pending,
    required this.applied,
    required this.hasError,
    required this.onApply,
    required this.onShowError,
  });

  /// Something was typed and not applied yet.
  final bool pending;

  /// The text has just been applied.
  final bool applied;
  final bool hasError;
  final VoidCallback onApply;
  final VoidCallback onShowError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = GalleryColors.of(context);
    final button = hasError
        ? FilledButton.icon(
            key: const Key('apply-code'),
            style: compactButton.merge(FilledButton.styleFrom(backgroundColor: colors.danger)),
            onPressed: onShowError,
            icon: const Icon(Icons.error_outline_rounded, size: 18),
            label: Text(l10n.codeShowError),
          )
        : FilledButton.icon(
            key: const Key('apply-code'),
            style: compactButton.merge(
              applied && !pending
                  ? FilledButton.styleFrom(
                      disabledBackgroundColor: colors.success.withValues(alpha: .22),
                      disabledForegroundColor: colors.success,
                    )
                  : null,
            ),
            onPressed: pending ? onApply : null,
            icon: const Icon(Icons.check_rounded, size: 18),
            label: Text(applied && !pending ? l10n.codeApplied : l10n.applyCode),
          );
    if (!pending || hasError) return button;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        button,
        Positioned(
          top: -3,
          right: -3,
          child: Container(
            key: const Key('code-pending-dot'),
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: GalleryColors.of(context).sun,
              shape: BoxShape.circle,
              border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
