import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:svg_core/svg_core.dart';

import '../../../../l10n/l10n.dart';
import 'selection_painter.dart';

/// What the Colors tab paints a layer with.
enum _PaintKind { solid, linear, radial }

/// Solid, linear or radial: what the selection is painted with.
class PaintKindSelector extends StatelessWidget {
  const PaintKindSelector({super.key, required this.kind, required this.onChanged});

  /// Null for a plain color.
  final SvgGradientKind? kind;
  final ValueChanged<SvgGradientKind?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final current = switch (kind) {
      null => _PaintKind.solid,
      SvgGradientKind.linear => _PaintKind.linear,
      SvgGradientKind.radial => _PaintKind.radial,
    };
    return Semantics(
      container: true,
      label: l10n.paintType,
      child: SegmentedButton<_PaintKind>(
        key: const Key('paint-kind'),
        showSelectedIcon: false,
        segments: [
          ButtonSegment(value: _PaintKind.solid, label: Text(l10n.paintSolid)),
          ButtonSegment(value: _PaintKind.linear, label: Text(l10n.paintLinear)),
          ButtonSegment(value: _PaintKind.radial, label: Text(l10n.paintRadial)),
        ],
        selected: {current},
        onSelectionChanged: (picked) => onChanged(switch (picked.first) {
          _PaintKind.solid => null,
          _PaintKind.linear => SvgGradientKind.linear,
          _PaintKind.radial => SvgGradientKind.radial,
        }),
      ),
    );
  }
}

/// The gradient strip with its stops, the angle, the stop's opacity and the
/// buttons that reverse it or add and remove stops.
class GradientEditor extends StatelessWidget {
  const GradientEditor({
    super.key,
    required this.gradient,
    required this.stop,
    required this.canSpan,
    required this.onSelectStop,
    required this.onAddStop,
    required this.onRemoveStop,
    required this.onReverse,
    required this.onSpan,
    required this.onPreview,
    required this.onCommitPreview,
  });

  final SvgGradient gradient;

  /// The selected stop.
  final int stop;

  /// Whether one gradient can be laid across the selection.
  final bool canSpan;
  final ValueChanged<int> onSelectStop;

  /// Asks for a new stop at an offset (0..1).
  final ValueChanged<double> onAddStop;
  final VoidCallback onRemoveStop;
  final VoidCallback onReverse;
  final ValueChanged<bool> onSpan;

  /// Shows a change while a finger drags; [onCommitPreview] keeps it.
  final ValueChanged<SvgGradient Function(SvgGradient gradient)> onPreview;
  final VoidCallback onCommitPreview;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final stops = gradient.stops;
    final selected = stop.clamp(0, stops.length - 1);
    final current = stops[selected];
    final opacity = (current.opacity * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GradientBar(
          colors: [
            for (final s in stops)
              (colorFromHex(s.color) ?? Colors.black).withValues(alpha: s.opacity),
          ],
          offsets: [for (final s in stops) s.offset],
          selected: selected,
          semanticLabel: (i) => l10n.gradientStop(i + 1, stops[i].color),
          onSelect: onSelectStop,
          onMove: (i, offset) =>
              onPreview((g) => SelectionPainter.withStop(g, i, (s) => s.copyWith(offset: offset))),
          onMoveEnd: onCommitPreview,
          onAdd: onAddStop,
        ),
        // Right under the strip, since these act on its stops: the discreet
        // ones first, the one used most (a new stop) filled.
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Row(
            children: [
              Expanded(
                child: Tooltip(
                  message: l10n.gradientReverseTip,
                  child: OutlinedButton.icon(
                    key: const Key('gradient-reverse'),
                    icon: const Icon(Icons.swap_horiz_rounded),
                    label: _actionLabel(l10n.gradientReverse),
                    onPressed: onReverse,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Tooltip(
                  message: l10n.gradientRemoveStopTip,
                  child: OutlinedButton.icon(
                    key: const Key('gradient-remove'),
                    icon: const Icon(Icons.remove_rounded),
                    label: _actionLabel(l10n.gradientRemoveStop),
                    // A gradient keeps at least two stops.
                    onPressed: stops.length > 2 ? onRemoveStop : null,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Tooltip(
                  message: l10n.gradientAddStopTip,
                  child: FilledButton.icon(
                    key: const Key('gradient-add'),
                    icon: const Icon(Icons.add_rounded),
                    label: _actionLabel(l10n.gradientAddStop),
                    onPressed: () => onAddStop(
                      selected < stops.length - 1
                          ? (current.offset + stops[selected + 1].offset) / 2
                          : (stops[selected - 1].offset + current.offset) / 2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Row(
          children: [
            Expanded(
              child: gradient.isLinear
                  ? Text(l10n.gradientAngle(gradient.angle.round().toString()))
                  : const SizedBox.shrink(),
            ),
            // One gradient for the whole selection, or one on each shape.
            IconButton.filledTonal(
              key: const Key('gradient-span'),
              isSelected: gradient.isSpanning,
              tooltip: gradient.isSpanning ? l10n.gradientSpanAll : l10n.gradientSpanEach,
              icon: const Icon(Icons.grid_view_rounded),
              selectedIcon: const Icon(Icons.view_stream_rounded),
              visualDensity: VisualDensity.compact,
              onPressed: canSpan || gradient.isSpanning ? () => onSpan(!gradient.isSpanning) : null,
            ),
          ],
        ),
        if (gradient.isLinear)
          Slider(
            key: const Key('gradient-angle'),
            max: 360,
            value: gradient.angle.clamp(0, 360),
            onChanged: (degrees) => onPreview((g) => g.isLinear ? g.withAngle(degrees) : g),
            onChangeEnd: (_) => onCommitPreview(),
          ),
        Text(l10n.gradientOpacity('$opacity')),
        Slider(
          key: const Key('gradient-opacity'),
          max: 100,
          value: opacity.toDouble(),
          onChanged: (percent) => onPreview(
            (g) => SelectionPainter.withStop(g, stop, (s) => s.copyWith(opacity: percent / 100)),
          ),
          onChangeEnd: (_) => onCommitPreview(),
        ),
      ],
    );
  }

  Text _actionLabel(String text) => Text(text, maxLines: 1, overflow: TextOverflow.ellipsis);
}
