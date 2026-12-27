import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:svg_core/svg_core.dart';

import '../../../../l10n/l10n.dart';
import '../layers/theme_badge.dart';
import 'gradient_paint.dart';

/// The two versions of a light/dark file over the palette: the one being
/// painted (highlighted, the only one that changes) and the other, which a tap
/// switches to. Each shows the paint [path] has there.
class ThemeStrip extends StatelessWidget {
  const ThemeStrip({
    super.key,
    required this.svg,
    required this.path,
    required this.property,
    required this.active,
    required this.onSwitch,
  });

  final String svg;
  final ElementPath path;

  /// What is painted on [path]: `fill` or `stroke`.
  final String property;
  final SvgColorScheme active;
  final VoidCallback onSwitch;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // The highlighted one is painted; the locked one stays as it is until
    // it is tapped, which switches to it.
    return Row(
      children: [
        for (final scheme in SvgColorScheme.values) ...[
          if (scheme != SvgColorScheme.values.first) const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _ThemeChip(
              key: Key('colors-theme-${scheme.name}'),
              scheme: scheme,
              active: scheme == active,
              color: colorFromHex(SvgThemeEdit.paintFor(svg, path, scheme, property) ?? ''),
              gradient: switch (SvgGradientEdit.ofScheme(svg, path, property, scheme)) {
                final gradient? => flutterGradient(gradient),
                _ => null,
              },
              label: l10n.themeTitle(scheme),
              semanticLabel: scheme == active
                  ? '${l10n.themeTitle(scheme)} · ${l10n.themeEditing}'
                  : l10n.themeSwitchTo(l10n.themeName(scheme)),
              onTap: scheme == active ? null : onSwitch,
            ),
          ),
        ],
      ],
    );
  }
}

class _ThemeChip extends StatelessWidget {
  const _ThemeChip({
    super.key,
    required this.scheme,
    required this.active,
    required this.color,
    required this.label,
    required this.semanticLabel,
    this.gradient,
    this.onTap,
  });

  final SvgColorScheme scheme;
  final bool active;
  final Color? color;

  /// What the version paints with when that is a gradient (then [color] is null).
  final Gradient? gradient;
  final String label;

  /// Says which one is being edited, or that a tap switches to it.
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final mark = themeColor(context, scheme, active: active);
    return Semantics(
      button: onTap != null,
      selected: active,
      label: semanticLabel,
      excludeSemantics: true,
      child: Tooltip(
        message: semanticLabel,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: active ? colors.primary.withValues(alpha: .1) : null,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active ? colors.primary.withValues(alpha: .7) : colors.outlineVariant,
              ),
            ),
            child: Row(
              children: [
                Icon(themeIcon(scheme), size: 18, color: mark),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: active ? FontWeight.w700 : null),
                  ),
                ),
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    gradient: gradient,
                    border: Border.all(color: colors.outline),
                  ),
                  child: color == null && gradient == null
                      ? const Icon(Icons.block_rounded, size: 12)
                      : null,
                ),
                if (!active) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.lock_outline_rounded, size: 14, color: mark),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
