import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:svg_core/svg_core.dart';

import '../../../l10n/l10n.dart';
import '../editor_controller.dart';
import 'colors/adjust_session.dart';
import 'colors/color_adjuster.dart';
import 'colors/gradient_editor.dart';
import 'colors/preset_palette.dart';
import 'colors/selection_painter.dart';
import 'colors/shuffle_button.dart';
import 'colors/theme_strip.dart';

/// Paints the selected layers (all of them at once when several are ticked).
/// Colors are picked from a palette of ready-made colors and fine-tuned with
/// hue/saturation/lightness sliders.
class ColorsPanel extends StatefulWidget {
  const ColorsPanel({super.key, required this.editor, this.scheme});

  final EditorController editor;

  /// The light/dark version being edited (the change goes to that version
  /// only); null for a file without such versions.
  final SvgColorScheme? scheme;

  @override
  State<ColorsPanel> createState() => _ColorsPanelState();
}

class _ColorsPanelState extends State<ColorsPanel> {
  var _custom = false;

  /// The stop of the gradient the palette and the hex field paint.
  var _stop = 0;
  final _random = math.Random();
  final _adjust = AdjustSession();

  EditorController get _editor => widget.editor;

  SelectionPainter get _painter => SelectionPainter(_editor.paintTargets, widget.scheme);

  @override
  void initState() {
    super.initState();
    _editor.onColorPicked = _picked;
  }

  @override
  void dispose() {
    _editor
      ..onColorPicked = null
      ..eyedropper = false;
    super.dispose();
  }

  /// The eyedropper found [hex] on the stage: it becomes the paint.
  void _picked(String hex) {
    _editor.eyedropper = false;
    _paint(hex);
  }

  void _paint(String hex) => _editor.commit(_painter.paint(_editor.svg, hex, stop: _stop));

  void _previewPaint(String hex) => _editor.preview(_painter.paint(_editor.svg, hex, stop: _stop));

  void _changeGradients(SvgGradient Function(SvgGradient gradient) change) =>
      _editor.commit(_painter.mapGradients(_editor.svg, change));

  /// Puts what is being previewed on the drawing as one undoable step.
  void _commitPreview() => _editor.commit(_editor.displaySvg);

  /// A new stop at [offset] on every gradient of the targets; it is selected.
  void _addStop(SvgGradient gradient, double offset) {
    _stop = gradient.indexForOffset(offset);
    _changeGradients((g) => g.withStopAt(offset));
  }

  void _removeStop(SvgGradient gradient) {
    final index = _stop.clamp(0, gradient.stops.length - 1);
    _stop = math.max(0, math.min(index, gradient.stops.length - 2));
    _changeGradients((g) => g.withoutStop(index));
  }

  void _setKind(SvgGradientKind? kind) {
    _stop = 0;
    _editor.commit(
      kind == null ? _painter.toSolid(_editor.svg) : _painter.toGradient(_editor.svg, kind),
    );
  }

  /// Lays one gradient across all the targets ([on]) or gives each its own.
  void _setSpan(bool on) => on
      ? _editor.commit(_painter.span(_editor.svg))
      : _changeGradients((gradient) => gradient.withoutSpan);

  /// Keeps the result of an adjustment as one undoable step.
  void _commitAdjust(String? svg) {
    if (svg == null) return;
    _editor.commit(svg);
    _adjust.committed(_editor.svg);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (_editor.paintTargets.isNotEmpty)
          _paintCard(l10n)
        else
          SectionCard(
            icon: Icons.format_color_fill_rounded,
            children: [
              Text(l10n.selectLayerHint, style: TextStyle(color: GalleryColors.of(context).muted)),
            ],
          ),
      ],
    );
  }

  Widget _paintCard(AppLocalizations l10n) {
    final painter = _painter;
    final svg = _editor.svg;
    // Every ticked layer takes the change; the card shows the first one's paint.
    final targets = painter.targets;
    _adjust.dropIfStale(svg, targets);
    final path = targets.first;
    final property = painter.propertyOf(svg, path);
    final gradient = painter.firstGradient(svg);
    if (gradient != null) _stop = _stop.clamp(0, gradient.stops.length - 1);
    // With a gradient the palette and the hex field edit the selected stop.
    final hex = gradient?.stops[_stop].color ?? painter.colorOf(svg, path, property);
    final color = colorFromHex(hex ?? '') ?? Theme.of(context).colorScheme.primary;
    final scheme = widget.scheme;
    return SectionCard(
      icon: Icons.format_color_fill_rounded,
      title: targets.length > 1 || _editor.selectedLayer == null
          ? l10n.multiSelectCount(targets.length)
          : l10n.layerPaint(l10n.layerLabel(_editor.selectedLayer!, _editor.layers)),
      trailing: ShuffleButton(
        key: const Key('shuffle-colors'),
        onSelected: (mode) => _editor.commit(_painter.shuffle(_editor.svg, mode, _random)),
      ),
      children: [
        if (scheme != null)
          ThemeStrip(
            key: const Key('colors-theme-strip'),
            svg: svg,
            path: path,
            property: property,
            active: scheme,
            onSwitch: _editor.toggleTheme,
          ),
        PaintKindSelector(kind: gradient?.kind, onChanged: _setKind),
        if (gradient != null)
          GradientEditor(
            // What the drag is showing, so the handles follow the finger.
            gradient: painter.firstGradient(_editor.displaySvg) ?? gradient,
            stop: _stop,
            canSpan: targets.length > 1,
            onSelectStop: (index) => setState(() => _stop = index),
            onAddStop: (offset) => _addStop(gradient, offset),
            onRemoveStop: () => _removeStop(gradient),
            onReverse: () => _changeGradients((g) => g.reversed),
            onSpan: _setSpan,
            onPreview: (change) => _editor.preview(_painter.mapGradients(_editor.svg, change)),
            onCommitPreview: _commitPreview,
          ),
        PresetPalette(
          current: color,
          customOpen: _custom,
          eyedropper: _editor.eyedropper,
          onToggleCustom: () => setState(() => _custom = !_custom),
          onToggleEyedropper: () => _editor.eyedropper = !_editor.eyedropper,
          onPreview: _previewPaint,
          onCommit: _paint,
        ),
        // Set apart from the palette: it is a different step (a typed color,
        // then the fine adjustments).
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: HslColorEditor(
            key: ValueKey('paint-$path-$_stop-$hex'),
            color: color,
            labels: HslLabels(
              hue: l10n.hue,
              saturation: l10n.saturation,
              lightness: l10n.lightness,
              hex: l10n.hex,
            ),
            showSliders: false,
            onChanged: (color) => _previewPaint(colorToHex(color)),
            onChangeEnd: (color) => _paint(colorToHex(color)),
          ),
        ),
        ColorAdjuster(
          amounts: _adjust.amounts,
          onPreview: (kind, amount) =>
              _editor.preview(_adjust.preview(_editor.svg, _painter, kind, amount)),
          onCommit: (kind, amount) =>
              _commitAdjust(_adjust.commit(_editor.svg, _painter, kind, amount)),
          onReset: _adjust.isActive
              ? () => _commitAdjust(_adjust.reset(_editor.svg, _painter))
              : null,
          onResetKind: (kind) => _commitAdjust(_adjust.commit(_editor.svg, _painter, kind, 0)),
        ),
      ],
    );
  }
}
