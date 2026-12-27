import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:svg_core/svg_core.dart';

import '../../../../color/color_adjust.dart';
import '../../../../color/color_shuffle.dart';

/// Reads and changes what a set of shapes is painted with. Every edit takes
/// the markup and returns the new one; nothing is kept here.
class SelectionPainter {
  const SelectionPainter(this.targets, this.scheme);

  final List<ElementPath> targets;

  /// The light/dark version the paint goes to; null for a file without them.
  final SvgColorScheme? scheme;

  /// What painting [target] sets: its fill, except that an outline-only shape
  /// (fill none, with a stroke: an antenna, a smile) has its stroke painted,
  /// since a fill would turn the line into a blob.
  String propertyOf(String svg, ElementPath target) {
    // What the shape shows, so a fill or stroke set on its group or by a
    // stylesheet rule counts.
    if (_shownPaint(svg, target, 'fill') != 'none') return 'fill';
    final stroke = _shownPaint(svg, target, 'stroke');
    return stroke != null && stroke != 'none' ? 'stroke' : 'fill';
  }

  /// The raw [property] [target] shows: from its inline style, its own
  /// attribute, a stylesheet rule or its groups (in the version being edited
  /// for a light/dark file); null when nothing sets one.
  String? _shownPaint(String svg, ElementPath target, String property) {
    final shown = SvgThemeEdit.paintFor(svg, target, scheme ?? SvgColorScheme.light, property);
    return shown ?? (scheme == null ? SvgPaintEdit.inherited(svg, target, property) : null);
  }

  /// The `#RRGGBB` [property] of [target] as it shows, or null (no plain color).
  String? colorOf(String svg, ElementPath target, String property) {
    final scheme = this.scheme;
    final String? value;
    if (scheme != null) {
      value = SvgThemeEdit.paintFor(svg, target, scheme, property);
    } else {
      final paint = SvgPaintEdit.read(svg, target);
      value =
          (property == 'stroke' ? paint.strokeColor : paint.fillColor) ??
          // Set by a stylesheet rule rather than on the shape.
          SvgColorValue.normalize(_shownPaint(svg, target, property) ?? '');
    }
    return value != null && value.startsWith('#') ? value : null;
  }

  /// The color a gradient on [target] starts from: the one it shows, or black
  /// for a fill nothing sets (or `currentColor`). Null for no paint at all, or
  /// one that is not a plain color (a gradient already, a variable).
  String? _startColor(String svg, ElementPath target, String property) {
    final hex = colorOf(svg, target, property);
    if (hex != null) return hex;
    final shown = _shownPaint(svg, target, property);
    if (shown == null) return property == 'fill' ? '#000000' : null;
    return {'currentcolor', 'inherit'}.contains(shown.trim().toLowerCase()) ? '#000000' : null;
  }

  String _setColor(String svg, ElementPath target, String color, String property) {
    final scheme = this.scheme;
    if (scheme != null) {
      return SvgThemeEdit.setPaint(svg, target, color, scheme, property);
    }
    return property == 'stroke'
        ? SvgPaintEdit.setStroke(svg, target, color)
        : SvgPaintEdit.setFill(svg, target, color);
  }

  /// Paints every target: fills get the color, and so do the strokes of
  /// outline-only shapes, so everything ends up the same color. When the
  /// first one has a gradient, [stop] of the gradients is painted instead.
  String paint(String svg, String color, {int stop = 0}) {
    if (firstGradient(svg) != null) {
      return mapGradients(
        svg,
        (gradient) => withStop(gradient, stop, (s) => s.copyWith(color: color)),
      );
    }
    var out = svg;
    for (final target in targets) {
      out = _setColor(out, target, color, propertyOf(out, target));
    }
    return out;
  }

  /// The gradient the first target paints with, if it paints with one.
  SvgGradient? firstGradient(String svg) {
    if (targets.isEmpty) return null;
    return gradientOf(svg, targets.first, propertyOf(svg, targets.first));
  }

  SvgGradient? gradientOf(String svg, ElementPath target, String property) {
    final scheme = this.scheme;
    return scheme == null
        ? SvgGradientEdit.of(svg, target, property)
        : SvgGradientEdit.ofScheme(svg, target, property, scheme);
  }

  String _writeGradient(
    String svg,
    List<ElementPath> paths,
    String property,
    SvgGradient gradient,
  ) {
    final scheme = this.scheme;
    return scheme == null
        ? SvgGradientEdit.apply(svg, paths, property, gradient)
        : SvgGradientEdit.applyScheme(svg, paths, property, scheme, gradient);
  }

  /// [svg] with [change] applied to every gradient the targets paint with. A
  /// gradient shared by several targets is changed once for all of them.
  String mapGradients(String svg, SvgGradient Function(SvgGradient gradient) change) {
    final groups = <String, ({SvgGradient gradient, String property, List<ElementPath> paths})>{};
    for (final target in targets) {
      final property = propertyOf(svg, target);
      final gradient = gradientOf(svg, target, property);
      if (gradient == null) continue;
      final group = groups.putIfAbsent(
        '$property|${gradient.id}',
        () => (gradient: gradient, property: property, paths: <ElementPath>[]),
      );
      group.paths.add(target);
    }
    var out = svg;
    for (final group in groups.values) {
      out = _writeGradient(out, group.paths, group.property, change(group.gradient));
    }
    return out;
  }

  /// [gradient] with stop [index] (kept in range) changed by [change].
  static SvgGradient withStop(
    SvgGradient gradient,
    int index,
    GradientStop Function(GradientStop stop) change,
  ) {
    final at = index.clamp(0, gradient.stops.length - 1);
    return gradient.withStop(at, change(gradient.stops[at]));
  }

  /// Every target's paint becomes a [kind] gradient: one that fades from its
  /// color if it was plain, else the gradient it has, turned into [kind].
  String toGradient(String svg, SvgGradientKind kind) {
    final groups = <String, ({String hex, String property, List<ElementPath> paths})>{};
    for (final target in targets) {
      final property = propertyOf(svg, target);
      final hex = _startColor(svg, target, property);
      if (hex == null) continue;
      groups
          .putIfAbsent(
            '$property|$hex',
            () => (hex: hex, property: property, paths: <ElementPath>[]),
          )
          .paths
          .add(target);
    }
    var out = svg;
    for (final group in groups.values) {
      out = _writeGradient(
        out,
        group.paths,
        group.property,
        SvgGradient.fromColor(group.hex, kind: kind),
      );
    }
    return mapGradients(out, (gradient) => gradient.withKind(kind));
  }

  /// Every gradient the targets paint with becomes the plain color of its
  /// first stop.
  String toSolid(String svg) {
    final scheme = this.scheme;
    var out = svg;
    for (final target in targets) {
      final property = propertyOf(out, target);
      final gradient = gradientOf(out, target, property);
      if (gradient == null || gradient.stops.isEmpty) continue;
      final color = gradient.stops.first.color;
      out = scheme == null
          ? SvgGradientEdit.toSolid(out, [target], property, color)
          : SvgThemeEdit.setPaint(out, target, color, scheme, property);
    }
    return scheme == null ? out : SvgGradientEdit.collectGarbage(out);
  }

  /// [svg] with one gradient laid across all the targets.
  String span(String svg) {
    final first = firstGradient(svg);
    if (first == null) return svg;
    return SvgGradientEdit.spread(
      svg,
      targets,
      first,
      propertyOf: (path) => propertyOf(svg, path),
      write: _writeGradient,
    );
  }

  /// [svg] with every target's own color moved by [amount] of [kind]: each
  /// shape keeps its place in the palette, they are not all set to one color.
  /// Shapes with no color (none) are left alone.
  String adjust(String svg, ColorAdjustment kind, double amount) {
    var out = svg;
    for (final target in targets) {
      final property = propertyOf(out, target);
      final shown = colorOf(out, target, property);
      final base = shown == null ? null : colorFromHex(shown);
      if (base == null) continue;
      out = _setColor(out, target, colorToHex(adjustColor(base, kind, amount)), property);
    }
    // Gradients move every one of their stops.
    return mapGradients(
      out,
      (gradient) => gradient.copyWith(
        stops: [
          for (final stop in gradient.stops)
            stop.copyWith(
              color: colorToHex(
                adjustColor(colorFromHex(stop.color) ?? const Color(0xFF000000), kind, amount),
              ),
            ),
        ],
      ),
    );
  }

  /// [svg] with every target's color replaced by a new harmonious palette:
  /// one mapping for the whole selection, so equal colors stay equal.
  /// Shapes with no color (none) and neutrals are left alone.
  String shuffle(String svg, ShuffleMode mode, math.Random random) {
    final shown = <Color>[];
    for (final target in targets) {
      final hex = colorOf(svg, target, propertyOf(svg, target));
      final color = hex == null ? null : colorFromHex(hex);
      if (color != null) shown.add(color);
      final gradient = gradientOf(svg, target, propertyOf(svg, target));
      for (final stop in gradient?.stops ?? const <GradientStop>[]) {
        final stopColor = colorFromHex(stop.color);
        if (stopColor != null) shown.add(stopColor);
      }
    }
    final mapping = shuffleColors(shown, mode, random);
    if (mapping.isEmpty) return svg;
    var out = svg;
    for (final target in targets) {
      final property = propertyOf(out, target);
      final hex = colorOf(out, target, property);
      final color = hex == null ? null : colorFromHex(hex);
      final to = color == null ? null : mapping[colorKey(color)];
      if (to != null) out = _setColor(out, target, colorToHex(to), property);
    }
    return mapGradients(
      out,
      (gradient) => gradient.copyWith(
        stops: [
          for (final stop in gradient.stops)
            stop.copyWith(
              color: switch (colorFromHex(stop.color)) {
                final color? => colorToHex(mapping[colorKey(color)] ?? color),
                _ => stop.color,
              },
            ),
        ],
      ),
    );
  }
}
