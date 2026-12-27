import 'dart:math' as math;

import '../colors.dart';
import '../xml_support.dart';
import 'affine.dart';
import 'hit_test.dart';

enum SvgGradientKind { linear, radial }

/// One color of a gradient.
class GradientStop {
  const GradientStop({required this.offset, required this.color, this.opacity = 1});

  /// Position along the gradient, 0 to 1.
  final double offset;

  /// `#RRGGBB`.
  final String color;
  final double opacity;

  GradientStop copyWith({double? offset, String? color, double? opacity}) => GradientStop(
    offset: offset ?? this.offset,
    color: color ?? this.color,
    opacity: opacity ?? this.opacity,
  );

  @override
  bool operator ==(Object other) =>
      other is GradientStop &&
      other.offset == offset &&
      other.color == color &&
      other.opacity == opacity;

  @override
  int get hashCode => Object.hash(offset, color, opacity);

  @override
  String toString() => 'GradientStop($offset, $color, $opacity)';
}

/// A `<linearGradient>` or `<radialGradient>` as the editor sees it.
///
/// The value is immutable: every `with...` method returns a changed copy that
/// is written back with [SvgGradientEdit.apply]. Whatever the editor does not
/// edit (`gradientUnits`, `gradientTransform`, `spreadMethod`...) is kept as
/// it was in [attributes].
class SvgGradient {
  const SvgGradient({required this.kind, required this.stops, this.attributes = const {}, this.id});

  /// A two-color gradient that starts at [hex] and fades to a lighter or
  /// darker neighbour of it, a sensible first gradient for a solid shape.
  factory SvgGradient.fromColor(String hex, {SvgGradientKind kind = SvgGradientKind.linear}) {
    final base = SvgColorValue.normalize(hex) ?? '#000000';
    return SvgGradient(
      kind: kind,
      stops: [
        GradientStop(offset: 0, color: base),
        GradientStop(offset: 1, color: _neighbour(base)),
      ],
      attributes: kind == SvgGradientKind.radial
          ? const {'cx': '0.5', 'cy': '0.5', 'r': '0.5'}
          : const {'x1': '0', 'y1': '0', 'x2': '1', 'y2': '0'},
    );
  }

  /// The `id` of the element in the document; null for a gradient that was not
  /// written yet.
  final String? id;
  final SvgGradientKind kind;
  final List<GradientStop> stops;

  /// Raw geometry attributes (`x1`, `cx`, `gradientUnits`...), resolved through
  /// `href` chains.
  final Map<String, String> attributes;

  bool get isLinear => kind == SvgGradientKind.linear;

  /// Direction of a linear gradient in degrees: 0 runs left to right, 90 top
  /// to bottom.
  double get angle {
    final dx = _number(attributes['x2'], 1) - _number(attributes['x1'], 0);
    final dy = _number(attributes['y2'], 0) - _number(attributes['y1'], 0);
    if (dx == 0 && dy == 0) return 0;
    final degrees = math.atan2(dy, dx) * 180 / math.pi;
    return degrees < 0 ? degrees + 360 : degrees;
  }

  double get centerX => _number(attributes['cx'], 0.5);
  double get centerY => _number(attributes['cy'], 0.5);
  double get radius => _number(attributes['r'], 0.5);

  SvgGradient copyWith({
    List<GradientStop>? stops,
    Map<String, String>? attributes,
    SvgGradientKind? kind,
    String? id,
  }) => SvgGradient(
    kind: kind ?? this.kind,
    stops: stops ?? this.stops,
    attributes: attributes ?? this.attributes,
    id: id ?? this.id,
  );

  /// Attribute that marks a gradient laid across several shapes: the box
  /// (`left top right bottom`, in the drawing's units) it spans.
  static const spanKey = 'data-sm-span';

  /// The box a continuous gradient spans, null for one that fits each shape.
  SvgBounds? get span {
    final parts = attributes[spanKey]?.trim().split(RegExp(r'\s+')).map(double.tryParse).toList();
    if (parts == null || parts.length != 4 || parts.contains(null)) return null;
    return SvgBounds(parts[0]!, parts[1]!, parts[2]!, parts[3]!);
  }

  bool get isSpanning => span != null;

  /// This gradient laid over [box] (the drawing's units) as one continuous
  /// gradient, keeping its colors and direction. [toLocal] maps the drawing's
  /// coordinates to those of the shape that uses it (see
  /// [SvgGradientEdit.spread]).
  SvgGradient spannedOver(SvgBounds box, {Affine toLocal = Affine.identity}) {
    final base = {
      for (final entry in attributes.entries)
        if (!geometryKeys.contains(entry.key) && entry.key != spanKey) entry.key: entry.value,
    };
    final degrees = isLinear ? angle : 0.0;
    return copyWith(
      attributes: {
        ...base,
        'gradientUnits': 'userSpaceOnUse',
        spanKey: [box.left, box.top, box.right, box.bottom].map(formatNumber).join(' '),
        if (!toLocal.isIdentity) 'gradientTransform': toLocal.toSvg(),
        ..._spanGeometry(kind, box, degrees),
      },
    );
  }

  /// This gradient fitted to each shape again, with the direction it had.
  SvgGradient get withoutSpan {
    if (!isSpanning) return this;
    final degrees = angle;
    final plain = copyWith(
      attributes: {
        for (final entry in attributes.entries)
          if (!geometryKeys.contains(entry.key) && entry.key != spanKey) entry.key: entry.value,
        if (!isLinear) ...{'cx': '0.5', 'cy': '0.5', 'r': '0.5'},
      },
    );
    return isLinear ? plain.withAngle(degrees) : plain;
  }

  static Map<String, String> _spanGeometry(SvgGradientKind kind, SvgBounds box, double degrees) {
    if (kind == SvgGradientKind.radial) {
      return {
        'cx': formatNumber(box.centerX),
        'cy': formatNumber(box.centerY),
        'r': formatNumber(
          math.max(math.sqrt(box.width * box.width + box.height * box.height) / 2, 0.001),
        ),
      };
    }
    final radians = degrees * math.pi / 180;
    final c = math.cos(radians);
    final s = math.sin(radians);
    // Half the box's extent along the direction, so the ends touch its corners.
    final half = math.max((c.abs() * box.width + s.abs() * box.height) / 2, 0.001);
    return {
      'x1': formatNumber(box.centerX - c * half),
      'y1': formatNumber(box.centerY - s * half),
      'x2': formatNumber(box.centerX + c * half),
      'y2': formatNumber(box.centerY + s * half),
    };
  }

  /// This gradient pointing at [degrees]; the line spans the whole shape (or
  /// the whole box of a continuous gradient).
  SvgGradient withAngle(double degrees) {
    final over = span;
    if (over != null) {
      return copyWith(
        attributes: {
          for (final entry in attributes.entries)
            if (!{'x1', 'y1', 'x2', 'y2'}.contains(entry.key)) entry.key: entry.value,
          ..._spanGeometry(SvgGradientKind.linear, over, degrees),
        },
      );
    }
    final radians = degrees * math.pi / 180;
    final c = math.cos(radians);
    final s = math.sin(radians);
    final half = 0.5 / math.max(c.abs(), s.abs());
    return copyWith(
      attributes: {
        ..._withoutGeometry(attributes),
        'x1': formatNumber(0.5 - c * half),
        'y1': formatNumber(0.5 - s * half),
        'x2': formatNumber(0.5 + c * half),
        'y2': formatNumber(0.5 + s * half),
      },
    );
  }

  /// This gradient as a [kind] one, with the default geometry (a left to
  /// right line, or a circle centered in the shape).
  SvgGradient withKind(SvgGradientKind kind) {
    if (kind == this.kind) return this;
    final over = span;
    if (over != null) {
      return copyWith(
        kind: kind,
        attributes: {
          for (final entry in attributes.entries)
            if (!geometryKeys.contains(entry.key) ||
                entry.key == 'gradientUnits' ||
                entry.key == 'gradientTransform')
              entry.key: entry.value,
          ..._spanGeometry(kind, over, 0),
        },
      );
    }
    return copyWith(
      kind: kind,
      attributes: {
        ..._withoutGeometry(attributes),
        if (kind == SvgGradientKind.radial) ...{'cx': '0.5', 'cy': '0.5', 'r': '0.5'},
      },
    );
  }

  /// The colors in the opposite order.
  SvgGradient get reversed =>
      copyWith(stops: [for (final stop in stops.reversed) stop.copyWith(offset: 1 - stop.offset)]);

  /// Replaces stop [index]; its position is kept between its neighbours so the
  /// stops never swap places and indices stay valid.
  SvgGradient withStop(int index, GradientStop stop) {
    if (index < 0 || index >= stops.length) return this;
    final low = index == 0 ? 0.0 : stops[index - 1].offset;
    final high = index == stops.length - 1 ? 1.0 : stops[index + 1].offset;
    final next = [...stops];
    next[index] = stop.copyWith(offset: stop.offset.clamp(low, high));
    return copyWith(stops: next);
  }

  /// Adds a stop at [offset] with the color the gradient has there. Returns
  /// the new gradient; the new stop's index is [indexForOffset].
  SvgGradient withStopAt(double offset) {
    final at = offset.clamp(0.0, 1.0);
    final index = indexForOffset(at);
    final color = colorAt(at);
    return copyWith(
      stops: [
        ...stops.sublist(0, index),
        GradientStop(offset: at, color: color.$1, opacity: color.$2),
        ...stops.sublist(index),
      ],
    );
  }

  /// Where a stop at [offset] would be inserted.
  int indexForOffset(double offset) {
    var index = 0;
    while (index < stops.length && stops[index].offset <= offset) {
      index++;
    }
    return index;
  }

  /// Without stop [index]; a gradient keeps at least two.
  SvgGradient withoutStop(int index) {
    if (stops.length <= 2 || index < 0 || index >= stops.length) return this;
    return copyWith(stops: [...stops]..removeAt(index));
  }

  /// `#RRGGBB` and opacity the gradient has at [offset].
  (String, double) colorAt(double offset) {
    if (stops.isEmpty) return ('#000000', 1);
    if (offset <= stops.first.offset) return (stops.first.color, stops.first.opacity);
    for (var i = 1; i < stops.length; i++) {
      final b = stops[i];
      if (offset > b.offset) continue;
      final a = stops[i - 1];
      final span = b.offset - a.offset;
      final t = span <= 0 ? 1.0 : (offset - a.offset) / span;
      return (_mix(a.color, b.color, t), a.opacity + (b.opacity - a.opacity) * t);
    }
    return (stops.last.color, stops.last.opacity);
  }

  /// The attributes that say where the gradient runs.
  static const geometryKeys = {
    'x1', 'y1', 'x2', 'y2', 'cx', 'cy', 'r', 'fx', 'fy', 'fr', //
    'gradientUnits', 'gradientTransform',
  };

  static Map<String, String> _withoutGeometry(Map<String, String> attributes) => {
    for (final entry in attributes.entries)
      if (!geometryKeys.contains(entry.key)) entry.key: entry.value,
  };

  static double _number(String? value, double fallback) => parseFraction(value) ?? fallback;

  static String _neighbour(String hex) {
    final value = int.parse(hex.substring(1), radix: 16);
    final luma = (0.299 * (value >> 16 & 255) + 0.587 * (value >> 8 & 255) + 0.114 * (value & 255));
    return luma < 150 ? _mix(hex, '#FFFFFF', 0.45) : _mix(hex, '#000000', 0.35);
  }
}

/// `0.5` or `50%` as a number; null when it is neither.
double? parseFraction(String? value) {
  if (value == null) return null;
  final text = value.trim();
  if (text.endsWith('%')) {
    final percent = double.tryParse(text.substring(0, text.length - 1));
    return percent == null ? null : percent / 100;
  }
  return double.tryParse(text);
}

/// Linear mix of two `#RRGGBB` colors; [t] 0 is [a], 1 is [b].
String _mix(String a, String b, double t) {
  final x = int.parse(a.substring(1), radix: 16);
  final y = int.parse(b.substring(1), radix: 16);
  int channel(int shift) {
    final from = x >> shift & 255;
    final to = y >> shift & 255;
    return (from + (to - from) * t).round().clamp(0, 255);
  }

  final value = channel(16) << 16 | channel(8) << 8 | channel(0);
  return '#${value.toRadixString(16).padLeft(6, '0')}'.toUpperCase();
}
