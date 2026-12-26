import 'dart:math' as math;

import 'package:xml/xml.dart';

import '../xml_support.dart';
import 'affine.dart';
import 'hit_test.dart';
import 'path_bounds.dart';

/// Where elements are, worked out from the markup alone: the box of a shape
/// (paths included) and the transform from its own coordinates to the
/// drawing's (`viewBox`) coordinates. Strokes are not counted in the boxes,
/// and a curve's box is its true extent. Good enough to lay a gradient over
/// several shapes; it does not run animations.
class SvgGeometry {
  const SvgGeometry._();

  /// The box of [element]'s own drawing, in its own coordinates (before its
  /// own `transform`); null when it draws nothing measurable.
  static SvgBounds? localBounds(XmlElement element) {
    switch (element.localName) {
      case 'g' || 'a' || 'svg' || 'switch':
        return _children(element);
      case 'rect':
        final x = _n(element, 'x');
        final y = _n(element, 'y');
        return SvgBounds(x, y, x + _n(element, 'width'), y + _n(element, 'height'));
      case 'circle':
        final r = _n(element, 'r');
        return SvgBounds(
          _n(element, 'cx') - r,
          _n(element, 'cy') - r,
          _n(element, 'cx') + r,
          _n(element, 'cy') + r,
        );
      case 'ellipse':
        final cx = _n(element, 'cx');
        final cy = _n(element, 'cy');
        return SvgBounds(
          cx - _n(element, 'rx'),
          cy - _n(element, 'ry'),
          cx + _n(element, 'rx'),
          cy + _n(element, 'ry'),
        );
      case 'line':
        return _points([
          _n(element, 'x1'),
          _n(element, 'y1'),
          _n(element, 'x2'),
          _n(element, 'y2'),
        ]);
      case 'polygon' || 'polyline':
        return _points(parseNumbers(element.getAttribute('points') ?? ''));
      case 'path':
        return pathBounds(element.getAttribute('d') ?? '');
      case 'text':
        final size = parseLength(element.getAttribute('font-size')) ?? 16;
        final width = element.innerText.trim().length * size * 0.6;
        final x = _n(element, 'x');
        final y = _n(element, 'y');
        final left = switch (element.getAttribute('text-anchor')) {
          'middle' => x - width / 2,
          'end' => x - width,
          _ => x,
        };
        final middle = element.getAttribute('dominant-baseline') == 'middle';
        final top = middle ? y - size * 0.6 : y - size;
        return SvgBounds(left, top, left + width, top + size * 1.2);
    }
    return null;
  }

  /// [element]'s own `transform`. An editor wrapper turns around the center of
  /// what is inside it (`transform-origin:center` on the fill box), the way
  /// the renderer draws it.
  static Affine ownTransform(XmlElement element) {
    final matrix = Affine.parse(element.getAttribute('transform') ?? '');
    if (matrix.isIdentity || element.getAttribute(editorAttribute) == null) return matrix;
    final box = localBounds(element);
    if (box == null) return matrix;
    return Affine.translate(
      box.centerX,
      box.centerY,
    ).multiply(matrix).multiply(Affine.translate(-box.centerX, -box.centerY));
  }

  /// From [element]'s own coordinates (the ones its geometry and `x`/`d`
  /// are written in) to the drawing's: its transform and every ancestor's.
  static Affine toRoot(XmlElement element) {
    var matrix = Affine.identity;
    XmlElement? current = element;
    while (current != null && current.parentElement != null) {
      matrix = ownTransform(current).multiply(matrix);
      current = current.parentElement;
    }
    return matrix;
  }

  /// Where [element] is drawn, in the drawing's coordinates.
  static SvgBounds? rootBounds(XmlElement element) {
    final box = localBounds(element);
    return box == null ? null : toRoot(element).applyToBounds(box);
  }

  static SvgBounds? _children(XmlElement parent) {
    SvgBounds? union;
    for (final child in parent.childElements) {
      if (!isVisual(child)) continue;
      final box = localBounds(child);
      if (box == null) continue;
      final inParent = ownTransform(child).applyToBounds(box);
      union = union == null ? inParent : unionOf(union, inParent);
    }
    return union;
  }

  /// The smallest box holding both [a] and [b].
  static SvgBounds unionOf(SvgBounds a, SvgBounds b) => SvgBounds(
    math.min(a.left, b.left),
    math.min(a.top, b.top),
    math.max(a.right, b.right),
    math.max(a.bottom, b.bottom),
  );

  static double _n(XmlElement element, String name) => parseLength(element.getAttribute(name)) ?? 0;

  static SvgBounds? _points(List<double> numbers) {
    if (numbers.length < 4) return null;
    final box = BoundsBuilder()..add(numbers[0], numbers[1]);
    for (var i = 0; i + 1 < numbers.length; i += 2) {
      box.add(numbers[i], numbers[i + 1]);
    }
    return box.toBounds();
  }
}
