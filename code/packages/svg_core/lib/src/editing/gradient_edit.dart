import 'package:xml/xml.dart';

import '../theme/color_scheme.dart';
import '../xml_support.dart';
import 'affine.dart';
import 'element_path.dart';
import 'geometry.dart';
import 'gradient.dart';
import 'gradient_dom.dart';
import 'hit_test.dart';
import 'paint.dart';
import 'theme_edit.dart';

/// Reads and writes the gradients of an SVG document.
///
/// Every function takes SVG text and returns new SVG text. A gradient lives in
/// `<defs>` and is shared by whatever points at it with `url(#id)`, so an edit
/// that reaches only some of those shapes writes a copy for them instead of
/// changing the original.
class SvgGradientEdit {
  const SvgGradientEdit._();

  /// Ids of the gradients the editor creates start with this.
  static const idPrefix = editorGradientPrefix;

  static final _reference = RegExp(r'''url\(\s*['"]?#([^'")\s]+)['"]?\s*\)''');

  /// The id inside a paint value such as `url(#wing)`, or null.
  static String? idOf(String? paint) =>
      paint == null ? null : _reference.firstMatch(paint)?.group(1);

  /// The gradient with [id], or null when the document has none.
  static SvgGradient? read(String svg, String id) {
    final document = tryParseSvg(svg);
    final element = document == null ? null : findGradient(document, id);
    return element == null ? null : readGradient(document!, element);
  }

  /// The gradient the element at [path] paints its [property] (`fill` or
  /// `stroke`) with: its own, else its nearest ancestor's. Null when that is
  /// not a gradient.
  static SvgGradient? of(String svg, ElementPath path, String property) {
    final document = tryParseSvg(svg);
    var element = paintTarget(document, path);
    while (element != null) {
      final value = ownPaintValue(element, property);
      if (value != null) {
        final id = idOf(value);
        return id == null ? null : read(svg, id);
      }
      element = element.parentElement;
    }
    return null;
  }

  /// Same as [of] for what the [scheme] variant of the file shows.
  static SvgGradient? ofScheme(
    String svg,
    ElementPath path,
    String property,
    SvgColorScheme scheme,
  ) {
    final id = idOf(SvgThemeEdit.paintFor(svg, path, scheme, property));
    return id == null ? null : read(svg, id);
  }

  /// Paints [property] of every element in [paths] with [gradient].
  ///
  /// When [gradient] has the [SvgGradient.id] of one that exists and nothing
  /// outside [paths] uses it, that gradient is updated where it is; otherwise
  /// a copy with a new id is written, so shapes that were not picked keep
  /// their colors.
  static String apply(String svg, List<ElementPath> paths, String property, SvgGradient gradient) {
    final document = tryParseSvg(svg);
    if (document == null) return svg;
    final targets = <XmlElement>[];
    for (final path in paths) {
      final element = paintTarget(document, path);
      if (element != null && !targets.contains(element)) targets.add(element);
    }
    if (targets.isEmpty) return svg;
    final id = gradient.id;
    final existing = id == null ? null : findGradient(document, id);
    final inPlace =
        existing != null &&
        gradientReferences(document, id!).every(
          (reference) => targets.contains(reference.element) && reference.property == property,
        );
    final written = defineGradient(document, gradient, inPlace: inPlace);
    for (final target in targets) {
      writePaintProperty(target, property, 'url(#$written)');
    }
    collectUnusedGradients(document);
    return document.toXmlString();
  }

  /// Same as [apply] for one variant of a file with light and dark versions:
  /// the other variant keeps the paint it has.
  static String applyScheme(
    String svg,
    List<ElementPath> paths,
    String property,
    SvgColorScheme scheme,
    SvgGradient gradient,
  ) {
    final document = tryParseSvg(svg);
    if (document == null) return svg;
    final id = gradient.id;
    final existing = id == null ? null : findGradient(document, id);
    // The only user of a gradient the editor made: change it where it is.
    if (existing != null &&
        id!.startsWith(idPrefix) &&
        RegExp('#${RegExp.escape(id)}(?![\\w-])').allMatches(svg).length == 1 &&
        paths.every((p) => idOf(SvgThemeEdit.paintFor(svg, p, scheme, property)) == id)) {
      writeGradient(existing, gradient);
      return document.toXmlString();
    }
    final written = defineGradient(document, gradient, inPlace: false);
    var out = document.toXmlString();
    for (final path in paths) {
      out = SvgThemeEdit.setPaint(out, path, 'url(#$written)', scheme, property);
    }
    return collectGarbage(out);
  }

  /// Lays [gradient] across the shapes at [paths] as one continuous gradient:
  /// it runs over the box that holds all of them instead of repeating on each.
  ///
  /// The box and where each shape sits come from the markup
  /// ([SvgGeometry]). A gradient in user space is drawn in the coordinates of
  /// the shape that uses it, so shapes in differently moved or turned groups
  /// each get a copy that maps the shared box into their own coordinates.
  /// [propertyOf] says which paint of a shape (`fill` or `stroke`) takes it
  /// and [write] stores one gradient for some shapes (see [apply] and
  /// [applyScheme]).
  static String spread(
    String svg,
    List<ElementPath> paths,
    SvgGradient gradient, {
    required String Function(ElementPath path) propertyOf,
    required String Function(
      String svg,
      List<ElementPath> paths,
      String property,
      SvgGradient gradient,
    )
    write,
  }) {
    final document = tryParseSvg(svg);
    if (document == null) return svg;
    SvgBounds? box;
    final groups = <String, ({String property, Affine toLocal, List<ElementPath> paths})>{};
    final seen = <XmlElement>{};
    for (final path in paths) {
      final element = paintTarget(document, path);
      if (element == null || !seen.add(element)) continue;
      final here = SvgGeometry.rootBounds(element);
      if (here != null) box = box == null ? here : SvgGeometry.unionOf(box, here);
      final toLocal = SvgGeometry.toRoot(element).inverse;
      if (toLocal == null) continue;
      final property = propertyOf(path);
      groups
          .putIfAbsent(
            '$property|${toLocal.toSvg()}',
            () => (property: property, toLocal: toLocal, paths: <ElementPath>[]),
          )
          .paths
          .add(path);
    }
    if (box == null) return svg;
    var out = svg;
    for (final group in groups.values) {
      out = write(
        out,
        group.paths,
        group.property,
        gradient.spannedOver(box, toLocal: group.toLocal),
      );
    }
    return out;
  }

  /// Paints [property] of every element in [paths] with the plain [color]
  /// (null for `none`), dropping gradients nothing uses any more.
  static String toSolid(String svg, List<ElementPath> paths, String property, String? color) {
    final document = tryParseSvg(svg);
    if (document == null) return svg;
    for (final path in paths) {
      final element = paintTarget(document, path);
      if (element != null) writePaintProperty(element, property, color ?? 'none');
    }
    collectUnusedGradients(document);
    return document.toXmlString();
  }

  /// Removes the gradients this editor created that nothing points at.
  static String collectGarbage(String svg) {
    final document = tryParseSvg(svg);
    if (document == null) return svg;
    return collectUnusedGradients(document) ? document.toXmlString() : svg;
  }
}
