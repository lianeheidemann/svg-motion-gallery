import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:svg_core/svg_core.dart';

import '../../../../l10n/l10n.dart';
import 'code_buttons.dart';

/// The message under the code, with a button that scrolls to the problem.
/// Several hints: "+N", and each tap of the button goes to the next.
class CodeProblemBar extends StatelessWidget {
  const CodeProblemBar({
    super.key,
    required this.issue,
    required this.isError,
    required this.more,
    required this.onGo,
    required this.onConvert,
  });

  final SvgIssue issue;

  /// A broken SVG, which is never applied; else only a value that looks
  /// wrong. Both are red: each is a mistake.
  final bool isError;

  /// How many other problems there are.
  final int more;
  final VoidCallback onGo;

  /// Rewrites an `#AARRGGBB` color as the `#RRGGBBAA` that SVG uses.
  final VoidCallback onConvert;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final color = GalleryColors.of(context).danger;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Container(
        key: Key(isError ? 'code-error' : 'code-hint'),
        padding: const EdgeInsets.fromLTRB(10, 2, 2, 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .12),
          border: Border.all(color: color.withValues(alpha: .6)),
          borderRadius: BorderRadius.circular(AppSpacing.radiusSmall),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline_rounded, size: 20, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.issueMessage(issue),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            if (more > 0)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  l10n.codeMoreProblems(more),
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
              ),
            if (issue.code == SvgIssueCode.argbColor)
              TextButton(
                key: const Key('code-convert-argb'),
                style: compactButton,
                onPressed: onConvert,
                child: Text(l10n.codeConvertArgb),
              ),
            IconButton(
              key: const Key('code-problem-go'),
              tooltip: l10n.codeProblemGo,
              visualDensity: VisualDensity.compact,
              onPressed: onGo,
              icon: const Icon(Icons.my_location_rounded, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
