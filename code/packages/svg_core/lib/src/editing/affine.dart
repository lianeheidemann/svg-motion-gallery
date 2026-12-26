import 'dart:math' as math;

import '../xml_support.dart';
import 'hit_test.dart';

/// A 2D affine transform: `x' = a·x + c·y + e`, `y' = b·x + d·y + f` (the
/// order of the SVG `matrix(a b c d e f)`).
class Affine {
  const Affine(this.a, this.b, this.c, this.d, this.e, this.f);

  static const identity = Affine(1, 0, 0, 1, 0, 0);

  factory Affine.translate(double x, double y) => Affine(1, 0, 0, 1, x, y);

  final double a, b, c, d, e, f;

  bool get isIdentity => a == 1 && b == 0 && c == 0 && d == 1 && e == 0 && f == 0;

  /// This transform applied after [other] (`this · other`).
  Affine multiply(Affine other) => Affine(
    a * other.a + c * other.b,
    b * other.a + d * other.b,
    a * other.c + c * other.d,
    b * other.c + d * other.d,
    a * other.e + c * other.f + e,
    b * other.e + d * other.f + f,
  );

  /// The transform that undoes this one; null when it flattens the plane.
  Affine? get inverse {
    final det = a * d - b * c;
    if (det.abs() < 1e-12) return null;
    return Affine(
      d / det,
      -b / det,
      -c / det,
      a / det,
      (c * f - d * e) / det,
      (b * e - a * f) / det,
    );
  }

  (double, double) apply(double x, double y) => (a * x + c * y + e, b * x + d * y + f);

  /// The smallest axis-aligned box holding [box] after the transform.
  SvgBounds applyToBounds(SvgBounds box) {
    final corners = [
      apply(box.left, box.top),
      apply(box.right, box.top),
      apply(box.right, box.bottom),
      apply(box.left, box.bottom),
    ];
    return SvgBounds(
      corners.map((p) => p.$1).reduce(math.min),
      corners.map((p) => p.$2).reduce(math.min),
      corners.map((p) => p.$1).reduce(math.max),
      corners.map((p) => p.$2).reduce(math.max),
    );
  }

  /// `matrix(...)` with six decimals (an inverse scale needs more than the
  /// three [formatNumber] keeps).
  String toSvg() => 'matrix(${[a, b, c, d, e, f].map(_n).join(' ')})';

  static String _n(double v) {
    var text = v.toStringAsFixed(6);
    if (text.contains('.')) {
      text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    }
    return text == '-0' ? '0' : text;
  }

  @override
  bool operator ==(Object other) =>
      other is Affine &&
      other.a == a &&
      other.b == b &&
      other.c == c &&
      other.d == d &&
      other.e == e &&
      other.f == f;

  @override
  int get hashCode => Object.hash(a, b, c, d, e, f);

  static final _function = RegExp(r'(matrix|translate|scale|rotate|skewX|skewY)\s*\(([^)]*)\)');

  /// The matrix of a `transform` attribute: its functions applied in order. What
  /// cannot be read is skipped.
  static Affine parse(String text) {
    var matrix = Affine.identity;
    for (final match in _function.allMatches(text)) {
      final v = parseNumbers(match.group(2)!);
      final Affine? next = switch (match.group(1)) {
        'matrix' when v.length == 6 => Affine(v[0], v[1], v[2], v[3], v[4], v[5]),
        'translate' when v.isNotEmpty => Affine.translate(v[0], v.length > 1 ? v[1] : 0),
        'scale' when v.isNotEmpty => Affine(v[0], 0, 0, v.length > 1 ? v[1] : v[0], 0, 0),
        'rotate' when v.isNotEmpty => _rotate(
          v[0],
          v.length > 2 ? v[1] : 0,
          v.length > 2 ? v[2] : 0,
        ),
        'skewX' when v.isNotEmpty => Affine(1, 0, math.tan(v[0] * math.pi / 180), 1, 0, 0),
        'skewY' when v.isNotEmpty => Affine(1, math.tan(v[0] * math.pi / 180), 0, 1, 0, 0),
        _ => null,
      };
      if (next != null) matrix = matrix.multiply(next);
    }
    return matrix;
  }

  static Affine _rotate(double degrees, double cx, double cy) {
    final r = degrees * math.pi / 180;
    final rotation = Affine(math.cos(r), math.sin(r), -math.sin(r), math.cos(r), 0, 0);
    return Affine.translate(cx, cy).multiply(rotation).multiply(Affine.translate(-cx, -cy));
  }
}
