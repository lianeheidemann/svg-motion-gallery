import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../../../../color/color_presets.dart';
import '../../../../l10n/l10n.dart';

/// Ready-made colors, a rainbow swatch that opens a free color picker and the
/// eyedropper. Colors are given as `#RRGGBB`.
class PresetPalette extends StatelessWidget {
  const PresetPalette({
    super.key,
    required this.current,
    required this.customOpen,
    required this.eyedropper,
    required this.onToggleCustom,
    required this.onToggleEyedropper,
    required this.onPreview,
    required this.onCommit,
  });

  final Color current;

  /// Whether the free color picker is open.
  final bool customOpen;

  /// Whether the next tap on the drawing picks a color.
  final bool eyedropper;
  final VoidCallback onToggleCustom;
  final VoidCallback onToggleEyedropper;

  /// Called while a finger drags in the free picker.
  final ValueChanged<String> onPreview;
  final ValueChanged<String> onCommit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.presetPalette, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: AppSpacing.sm),
        ColorPaletteGrid(
          key: const Key('preset-palette'),
          colors: presetColors,
          size: 24,
          spacing: 6,
          selected: current,
          onSelected: (color) => onCommit(colorToHex(color)),
          trailing: [
            ColorDot(
              key: const Key('custom-color'),
              color: current,
              size: 24,
              selected: customOpen,
              semanticLabel: l10n.customColor,
              gradient: rainbowGradient,
              onTap: onToggleCustom,
            ),
            EyedropperButton(
              key: const Key('eyedropper'),
              active: eyedropper,
              label: l10n.eyedropper,
              onTap: onToggleEyedropper,
            ),
          ],
        ),
        if (customOpen) ...[
          const SizedBox(height: AppSpacing.md),
          ColorAreaPicker(
            key: const Key('color-area'),
            color: current,
            onChanged: (color) => onPreview(colorToHex(color)),
            onChangeEnd: (color) => onCommit(colorToHex(color)),
          ),
        ],
      ],
    );
  }
}

/// The pipette next to the palette: tap it, then tap the drawing.
class EyedropperButton extends StatelessWidget {
  const EyedropperButton({
    super.key,
    required this.active,
    required this.label,
    required this.onTap,
  });

  final bool active;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: onTap,
          radius: 18,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? scheme.primary : null,
              border: Border.all(color: active ? scheme.primary : scheme.outline, width: 1.5),
            ),
            child: Icon(
              Icons.colorize_rounded,
              size: 14,
              color: active ? scheme.onPrimary : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
