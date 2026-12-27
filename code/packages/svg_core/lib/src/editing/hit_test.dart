import 'dart:math' as math;

import 'package:xml/xml.dart';

import '../xml_support.dart';
import 'affine.dart';
import 'element_path.dart';
import 'geometry.dart';
import 'transform.dart';

/// Axis-aligned box in user (viewBox) units.
class SvgBounds {
  const SvgBounds(this.left, this.top, this.right, this.bottom);

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;
  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;

  bool contains(double x, double y, {double slop = 0}) =>
      x >= left - slop && x <= right + slop && y >= top - slop && y <= bottom + slop;

  /// This box scaled by [scale] around its center, then moved by ([dx], [dy]).
  SvgBounds transformed({
    double scale = 1,
    double stretchX = 1,
    double stretchY = 1,
    double dx = 0,
    double dy = 0,
  }) {
    final halfW = width / 2 * scale * stretchX;
    final halfH = height / 2 * scale * stretchY;
    return SvgBounds(
      centerX + dx - halfW,
      centerY + dy - halfH,
      centerX + dx + halfW,
      centerY + dy + halfH,
    );
  }
}

/// A top-level shape the user can grab and drag on the stage.
class SvgMovable {
  const SvgMovable({required this.path, required this.bounds, this.rotation = 0});

  /// Address of the root child to pass to [SvgTransformEdit].
  final ElementPath path;

  /// Where the shape currently is, including its editor transform. The box is
  /// the unrotated one: it turns by [rotation] around its center.
  final SvgBounds bounds;

  /// Degrees, clockwise, around the center of [bounds].
  final double rotation;

  /// Whether the point ([x], [y]) is on the (rotated) shape, with [slop] units
  /// of tolerance.
  bool containsPoint(double x, double y, {double slop = 0}) {
    if (rotation == 0) return bounds.contains(x, y, slop: slop);
    final angle = -rotation * math.pi / 180;
    final dx = x - bounds.centerX;
    final dy = y - bounds.centerY;
    final localX = bounds.centerX + dx * math.cos(angle) - dy * math.sin(angle);
    final localY = bounds.centerY + dx * math.sin(angle) + dy * math.cos(angle);
    return bounds.contains(localX, localY, slop: slop);
  }
}

/// Finds the shapes drawn directly on the canvas (the ones the Insert tab
/// creates) so they can be dragged with a finger.
class SvgHitTest {
  const SvgHitTest._();

  static const _shapes = {'rect', 'circle', 'ellipse', 'line', 'polygon', 'text'};

  /// Movable shapes in paint order (last = on top).
  static List<SvgMovable> movables(String svg) {
    final document = tryParseSvg(svg);
    if (document == null) return const [];
    final result = <SvgMovable>[];
    var index = -1;
    for (final child in document.rootElement.childElements) {
      index++;
      if (!isVisual(child) || child.getAttribute(editorAttribute) == 'root') continue;
      final shape = unwrapEditorGroups(child);
      if (!_shapes.contains(shape.localName) || _isHidden(shape) || _isHidden(child)) continue;
      final base = _shapeBounds(shape);
      if (base == null) continue;
      final path = ElementPath([index]);
      final values = SvgTransformEdit.read(svg, path);
      result.add(
        SvgMovable(
          path: path,
          bounds: base.transformed(
            scale: values.scale,
            stretchX: values.widthFactor,
            stretchY: values.heightFactor,
            dx: values.translateX,
            dy: values.translateY,
          ),
          rotation: values.rotation,
        ),
      );
    }
    return result;
  }

  /// The topmost movable shape at ([x], [y]), with [slop] units of tolerance.
  static SvgMovable? at(String svg, double x, double y, {double slop = 0}) {
    for (final movable in movables(svg).reversed) {
      if (movable.containsPoint(x, y, slop: slop)) return movable;
    }
    return null;
  }

  static bool _isHidden(XmlElement element) =>
      element.getAttribute('display') == 'none' ||
      RegExp(r'display\s*:\s*none').hasMatch(element.getAttribute('style') ?? '');

  /// The box of [shape] with its own `transform`, before the editor's.
  static SvgBounds? _shapeBounds(XmlElement shape) {
    var box = SvgGeometry.localBounds(shape);
    if (box == null) return null;
    if (shape.localName == 'line') {
      // A line has no area to touch, so its thickness counts.
      final half = (parseLength(shape.getAttribute('stroke-width')) ?? 1) / 2;
      box = SvgBounds(box.left - half, box.top - half, box.right + half, box.bottom + half);
    }
    return Affine.parse(shape.getAttribute('transform') ?? '').applyToBounds(box);
  }
}
