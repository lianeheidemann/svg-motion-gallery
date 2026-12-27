import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:svg_core/svg_core.dart';

/// A shape or text added in the Insert and Text tabs: what it looks like and
/// the edits those tabs make. Every edit returns the new markup.
class InsertedShape {
  InsertedShape(this.svg, this.path, {required this.side, required this.tag})
    : _paint = SvgPaintEdit.read(svg, path);

  final String svg;
  final ElementPath path;

  /// The smaller side of the canvas: outlines are a percentage of it, so the
  /// same slider suits a 24-unit icon and a 1000-unit drawing.
  final double side;

  /// The tag of what was drawn (a layer's editor groups, made when it is
  /// moved, scaled or rotated, are part of the layer).
  final String? tag;

  final ElementPaint _paint;

  /// The outline of a shape that had none, in percent of [side].
  static const _thinOutline = 1.5;

  bool get isText => tag == 'text';

  /// Closed shapes can be filled or hollow; lines and text cannot.
  bool get isFillable => const {'rect', 'circle', 'ellipse', 'polygon', 'path'}.contains(tag);

  bool get isFilled => _paint.hasFill;

  /// The outline color, or null when it has none.
  Color? get outlineColor =>
      _paint.stroke == 'none' ? null : colorFromHex(_paint.strokeColor ?? '');

  /// The fill color, or null when it is hollow.
  Color? get fillColor => _paint.hasFill ? colorFromHex(_paint.fillColor ?? '') : null;

  /// The outline color, else the fill (text has only a fill).
  Color? get color => outlineColor ?? fillColor;

  /// Outline width in percent of [side].
  double get outlinePercent => (_paint.strokeWidth ?? 0) / side * 100;

  /// Size, width and height as factors (1 = as drawn).
  SvgShapeFactors get factors {
    if (SvgShapeSize.canStretch(svg, path)) return SvgShapeSize.read(svg, path);
    final values = SvgTransformEdit.read(svg, path);
    return (size: values.scale, width: values.widthFactor, height: values.heightFactor);
  }

  /// Resized to these factors (the ones not given stay). Shapes change their
  /// own geometry, so the outline keeps its thickness; what cannot (text,
  /// paths) is scaled instead.
  SvgEditResult resized({double? size, double? width, double? height}) =>
      SvgShapeSize.stretch(svg, path, size: size, width: width, height: height) ??
      SvgTransformEdit.apply(
        svg,
        path,
        SvgTransformEdit.read(
          svg,
          path,
        ).copyWith(scale: size, widthFactor: width, heightFactor: height),
      );

  /// With an outline of [percent]; the first time it is painted [fallback].
  String outlined(double percent, Color fallback) {
    final out = percent > 0 && !_paint.hasStroke
        ? SvgPaintEdit.setStroke(svg, path, colorToHex(fallback))
        : svg;
    return SvgPaintEdit.setStrokeWidth(out, path, percent / 100 * side);
  }

  /// Filled with [color], or hollow. A hollow shape keeps an outline, so it
  /// does not disappear.
  String filled(bool on, Color color) {
    if (on) return recolorFill(color);
    var out = SvgPaintEdit.setFill(svg, path, 'none');
    if (!_paint.hasStroke) {
      final own = _paint.strokeColor ?? _paint.fillColor ?? colorToHex(color);
      out = SvgPaintEdit.setStroke(out, path, own);
    }
    return _paint.strokeWidth == null || _paint.strokeWidth! <= 0 ? _withThinOutline(out) : out;
  }

  String recolorFill(Color color) => SvgPaintEdit.setFill(svg, path, colorToHex(color));

  /// The outline painted [color]; one that is not there yet gets a thin one.
  String recolorOutline(Color color) {
    final out = SvgPaintEdit.setStroke(svg, path, colorToHex(color));
    return (SvgPaintEdit.read(out, path).strokeWidth ?? 0) <= 0 ? _withThinOutline(out) : out;
  }

  /// Everything painted [color]. Only for text, which has a single color.
  String recolorText(Color color) {
    final hex = colorToHex(color);
    final hasFill = _paint.fill != 'none' && (_paint.fill != null || !_paint.hasStroke);
    final out = hasFill ? SvgPaintEdit.setFill(svg, path, hex) : svg;
    return _paint.hasStroke ? SvgPaintEdit.setStroke(out, path, hex) : out;
  }

  String _withThinOutline(String svg) =>
      SvgPaintEdit.setStrokeWidth(svg, path, side * _thinOutline / 100);
}
