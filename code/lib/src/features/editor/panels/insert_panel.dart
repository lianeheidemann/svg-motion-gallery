import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:svg_core/svg_core.dart';

import '../../../l10n/l10n.dart';
import '../editor_controller.dart';
import 'insert/insert_widgets.dart';
import 'insert/inserted_shape.dart';

/// Adds shapes and text centered on the canvas.
class InsertPanel extends StatefulWidget {
  const InsertPanel({super.key, required this.editor, this.text = false});

  final EditorController editor;

  /// Inserts text instead of shapes (its own tab).
  final bool text;

  @override
  State<InsertPanel> createState() => _InsertPanelState();
}

class _InsertPanelState extends State<InsertPanel> {
  /// Outline color (the only color of lines and text) and fill color.
  Color? _color;
  Color? _fillColor;

  /// True while a color is being dragged in the free picker, so the row keeps
  /// showing that color instead of the one stored in the file.
  var _picking = false;

  /// How new shapes are born: hollow, a third of the canvas, thin outline.
  static const _size = .3;
  static const _stroke = 1.5;
  double? _liveWidth;
  double? _liveHeight;
  double? _liveScale;
  double? _liveStroke;
  var _picker = InsertColorPicker.none;
  var _fillPicker = InsertColorPicker.none;
  TextEditingController? _text;
  final _hex = TextEditingController();
  final _fillHex = TextEditingController();

  static Widget _icon(SvgShapeKind kind) => switch (kind) {
    SvgShapeKind.rectangle => const Icon(Icons.crop_square_rounded, size: 18),
    SvgShapeKind.circle => const Icon(Icons.circle_outlined, size: 18),
    // No stock icon is an oval: a circle would look like the one above.
    SvgShapeKind.ellipse => const EllipseIcon(),
    SvgShapeKind.line => const Icon(Icons.horizontal_rule_rounded, size: 18),
    SvgShapeKind.star => const Icon(Icons.star_outline_rounded, size: 18),
    SvgShapeKind.text => const Icon(Icons.text_fields_rounded, size: 18),
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _text ??= TextEditingController(text: context.l10n.defaultText);
  }

  @override
  void dispose() {
    _text?.dispose();
    _hex.dispose();
    _fillHex.dispose();
    super.dispose();
  }

  EditorController get editor => widget.editor;

  double get _side {
    final canvas = editor.metadata.canvas;
    return math.min(canvas.width, canvas.height);
  }

  /// What the controls change: only what this tab added (the Text tab edits
  /// text and the Insert tab edits shapes), never a layer of the file.
  InsertedShape? _selected() {
    final path = editor.selection;
    if (path == null || !SvgInsertEdit.isInserted(editor.svg, path)) return null;
    final layer = editor.layers.where((layer) => layer.path == path).firstOrNull;
    final shape = InsertedShape(editor.svg, path, side: _side, tag: layer?.tag);
    if (shape.isText != widget.text) return null;
    return SvgHitTest.movables(editor.svg).any((m) => m.path == path) ? shape : null;
  }

  /// A color was picked: it is the color of the next shapes, and it repaints
  /// the selected shape (right away when [live], as one undoable step when not).
  void _pick(Color value, InsertedShape? shape, {bool live = false}) {
    setState(() {
      _color = value;
      _picking = live;
    });
    if (shape == null) return;
    final svg = widget.text ? shape.recolorText(value) : shape.recolorOutline(value);
    live ? editor.preview(svg) : editor.commit(svg);
  }

  /// Same for the fill color.
  void _pickFill(Color value, InsertedShape? shape, {bool live = false}) {
    setState(() {
      _fillColor = value;
      _picking = live;
    });
    if (shape == null || !shape.isFilled) return;
    final svg = shape.recolorFill(value);
    live ? editor.preview(svg) : editor.commit(svg);
  }

  /// A shape button was tapped: the shape is added right away.
  void _insert(SvgShapeKind kind, Color outline, Color fill) => editor.apply(
    SvgInsertEdit.insert(
      editor.svg,
      kind,
      color: colorToHex(outline),
      fillColor: colorToHex(fill),
      size: _size,
      text: _text?.text ?? '',
      filled: false,
      strokeWidth: _stroke / 100 * _side,
    ),
  );

  /// A percentage slider of the selected shape, greyed out without one.
  /// Dragging previews [edit]; lifting the finger keeps it.
  Widget _slider(
    String name, {
    required String label,
    required double value,
    required double min,
    required double max,
    int fractionDigits = 0,
    required ValueChanged<double?> live,
    required void Function(double value, {required bool commit})? edit,
  }) => SliderField(
    key: Key('selected-$name'),
    label: label,
    value: value.clamp(min, max),
    min: min,
    max: max,
    fractionDigits: fractionDigits,
    unit: '%',
    onChanged: edit == null
        ? null
        : (v) {
            setState(() => live(v));
            edit(v, commit: false);
          },
    onChangeEnd: edit == null
        ? null
        : (v) {
            live(null);
            edit(v, commit: true);
          },
  );

  void _resize(SvgEditResult result, {required bool commit}) =>
      commit ? editor.apply(result) : editor.preview(result.svg);

  /// [children] greyed out and untouchable while [off].
  List<Widget> _dimmed(bool off, List<Widget> children) => off
      ? [for (final child in children) IgnorePointer(child: Opacity(opacity: .38, child: child))]
      : children;

  void _togglePicker(InsertColorPicker picker) =>
      setState(() => _picker = _picker == picker ? InsertColorPicker.none : picker);

  void _toggleFillPicker(InsertColorPicker picker) =>
      setState(() => _fillPicker = _fillPicker == picker ? InsertColorPicker.none : picker);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = [for (final hex in editor.palette) colorFromHex(hex)!];
    final shape = _selected();
    final factors = shape?.factors ?? (size: 1.0, width: 1.0, height: 1.0);
    // With a shape selected the rows show (and change) that shape's colors.
    final shown = _picking ? null : shape;
    final color =
        (widget.text ? shown?.color : shown?.outlineColor) ??
        _color ??
        Theme.of(context).colorScheme.primary;
    final fill = shown?.fillColor ?? _fillColor ?? color;
    // The fill color only matters while the shapes are filled.
    final showFill = !widget.text && shape != null && shape.isFillable && shape.isFilled;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        SectionCard(
          icon: Icons.add_box_outlined,
          title: widget.text ? l10n.insertTextTitle : l10n.insertTitle,
          children: [
            if (!widget.text)
              // Tapping a shape adds it right away.
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final kind in SvgShapeKind.values)
                    if (kind != SvgShapeKind.text)
                      ActionChip(
                        key: Key('insert-${kind.name}'),
                        avatar: _icon(kind),
                        label: Text(l10n.shape(kind)),
                        onPressed: () => _insert(kind, color, fill),
                      ),
                  // Last in the row, after the shapes: acts on the selected shape.
                  FilterChip(
                    key: const Key('selected-filled'),
                    label: Text(l10n.filledShape),
                    selected: shape != null && shape.isFilled,
                    onSelected: shape == null || !shape.isFillable
                        ? null
                        : (v) => editor.commit(shape.filled(v, fill)),
                  ),
                ],
              ),
            if (showFill)
              ...insertColorSection(
                context,
                label: l10n.fill,
                keys: 'fill',
                color: fill,
                picker: _fillPicker,
                hex: _fillHex,
                togglePicker: _toggleFillPicker,
                pick: (value, {live = false}) => _pickFill(value, shape, live: live),
                closePicker: () => setState(() => _fillPicker = InsertColorPicker.none),
                palette: palette,
              ),
            ..._dimmed(
              shape == null,
              insertColorSection(
                context,
                label: widget.text ? l10n.color : l10n.outline,
                keys: 'insert',
                color: color,
                picker: _picker,
                hex: _hex,
                togglePicker: _togglePicker,
                pick: (value, {live = false}) => _pick(value, shape, live: live),
                closePicker: () => setState(() => _picker = InsertColorPicker.none),
                palette: palette,
              ),
            ),
            _slider(
              'size',
              label: l10n.shapeSize,
              value: _liveScale ?? factors.size * 100,
              min: 5,
              max: 400,
              live: (v) => _liveScale = v?.roundToDouble(),
              edit: shape == null
                  ? null
                  : (v, {required commit}) =>
                        _resize(shape.resized(size: v.roundToDouble() / 100), commit: commit),
            ),
            _slider(
              'width',
              label: l10n.width,
              value: _liveWidth ?? factors.width * 100,
              min: 10,
              max: 400,
              live: (v) => _liveWidth = v?.roundToDouble(),
              edit: shape == null
                  ? null
                  : (v, {required commit}) =>
                        _resize(shape.resized(width: v.roundToDouble() / 100), commit: commit),
            ),
            _slider(
              'height',
              label: l10n.height,
              value: _liveHeight ?? factors.height * 100,
              min: 10,
              max: 400,
              live: (v) => _liveHeight = v?.roundToDouble(),
              edit: shape == null
                  ? null
                  : (v, {required commit}) =>
                        _resize(shape.resized(height: v.roundToDouble() / 100), commit: commit),
            ),
            if (!widget.text)
              _slider(
                'stroke',
                label: l10n.outline,
                value: _liveStroke ?? shape?.outlinePercent ?? 0,
                min: 0,
                max: 10,
                fractionDigits: 1,
                live: (v) => _liveStroke = v,
                edit: shape == null
                    ? null
                    : (v, {required commit}) {
                        final svg = shape.outlined(v, color);
                        commit ? editor.commit(svg) : editor.preview(svg);
                      },
              ),
            if (widget.text)
              TextField(
                controller: _text,
                decoration: InputDecoration(labelText: l10n.textContent),
              ),
            Row(
              children: [
                IconButton.outlined(
                  key: const Key('delete-shape'),
                  tooltip: l10n.deleteSelectedElement,
                  onPressed: shape == null
                      ? null
                      : () => editor.apply(SvgLayers.remove(editor.svg, shape.path)),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
                const Spacer(),
                if (widget.text)
                  FilledButton.icon(
                    key: const Key('insert-shape'),
                    onPressed: () => _insert(SvgShapeKind.text, color, color),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(l10n.insertAction),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
