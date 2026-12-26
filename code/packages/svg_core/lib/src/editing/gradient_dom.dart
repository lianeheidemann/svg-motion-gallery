import 'package:xml/xml.dart';

import '../colors.dart';
import '../xml_support.dart';
import 'gradient.dart';
import 'paint.dart';

// The gradient elements of a parsed document, for SvgGradientEdit. These
// functions change the document they are given.

/// Ids of the gradients the editor creates start with this.
const editorGradientPrefix = 'sm-grad-';

// ---------------------------------------------------------------- reading

/// The gradient element with [id], or null.
XmlElement? findGradient(XmlDocument document, String id) {
  for (final element in document.rootElement.descendantElements) {
    if (_isGradient(element) && element.getAttribute('id') == id) return element;
  }
  return null;
}

bool _isGradient(XmlElement element) =>
    element.localName == 'linearGradient' || element.localName == 'radialGradient';

/// [element] followed by the gradients its `href` chain leads to.
List<XmlElement> _hrefChain(XmlDocument document, XmlElement element) {
  final chain = [element];
  var current = element;
  while (true) {
    final href = current.getAttribute('href') ?? current.getAttribute('xlink:href');
    if (href == null || !href.trim().startsWith('#')) break;
    final next = findGradient(document, href.trim().substring(1));
    if (next == null || chain.contains(next)) break;
    chain.add(next);
    current = next;
  }
  return chain;
}

/// The gradient [element] describes, with what it takes from its `href` chain.
SvgGradient readGradient(XmlDocument document, XmlElement element) {
  final chain = _hrefChain(document, element);
  final attributes = <String, String>{};
  for (final link in chain.reversed) {
    for (final attribute in link.attributes) {
      final name = attribute.localName;
      final sameKind = link.localName == element.localName;
      final common = name == 'gradientUnits' || name == 'gradientTransform';
      if (name == 'spreadMethod' ||
          name == SvgGradient.spanKey ||
          common ||
          (sameKind && SvgGradient.geometryKeys.contains(name))) {
        attributes[name] = attribute.value;
      }
    }
  }
  var stops = <GradientStop>[];
  for (final link in chain) {
    stops = _stopsOf(link);
    if (stops.isNotEmpty) break;
  }
  return SvgGradient(
    id: element.getAttribute('id'),
    kind: element.localName == 'radialGradient' ? SvgGradientKind.radial : SvgGradientKind.linear,
    stops: stops,
    attributes: attributes,
  );
}

List<GradientStop> _stopsOf(XmlElement gradient) {
  final stops = <GradientStop>[];
  var last = 0.0;
  for (final stop in gradient.childElements.where((e) => e.localName == 'stop')) {
    final offset = (parseFraction(stop.getAttribute('offset')) ?? last).clamp(last, 1.0);
    last = offset;
    final raw = ownPaintValue(stop, 'stop-color');
    stops.add(
      GradientStop(
        offset: offset,
        color: (raw == null ? null : SvgColorValue.normalize(raw)) ?? '#000000',
        opacity: (parseFraction(ownPaintValue(stop, 'stop-opacity')) ?? 1).clamp(0.0, 1.0),
      ),
    );
  }
  return stops;
}

// ---------------------------------------------------------------- writing

/// Writes [gradient] into the document and returns the id it has there.
String defineGradient(XmlDocument document, SvgGradient gradient, {required bool inPlace}) {
  final id = gradient.id;
  final existing = id == null ? null : findGradient(document, id);
  if (inPlace && existing != null) {
    writeGradient(existing, gradient);
    return id!;
  }
  final fresh = _newId(document);
  // A copy keeps what the editor does not touch (animations on the stops).
  final element = writeGradient(existing?.copy() ?? buildElement(_tag(gradient.kind)), gradient);
  element.setAttribute('id', fresh);
  final parent = existing?.parent;
  if (existing != null && parent != null) {
    parent.children.insert(parent.children.indexOf(existing) + 1, element);
  } else {
    _defsOf(document).children.add(element);
  }
  return fresh;
}

String _tag(SvgGradientKind kind) =>
    kind == SvgGradientKind.radial ? 'radialGradient' : 'linearGradient';

/// Makes [element] describe [gradient]; returns it, or the element that
/// took its place when the kind changed.
XmlElement writeGradient(XmlElement element, SvgGradient gradient) {
  final tag = _tag(gradient.kind);
  var target = element;
  if (element.localName != tag) {
    target = buildElement(
      tag,
      attributes: {for (final a in element.attributes) a.qualifiedName: a.value},
      children: element.children.map((node) => node.copy()).toList(),
    );
    if (element.parent != null) element.replace(target);
  }
  for (final name in [
    ...SvgGradient.geometryKeys,
    SvgGradient.spanKey,
    'spreadMethod',
    'href',
    'xlink:href',
  ]) {
    target.removeAttribute(name);
  }
  for (final entry in gradient.attributes.entries) {
    target.setAttribute(entry.key, entry.value);
  }
  _writeStops(target, gradient.stops);
  return target;
}

void _writeStops(XmlElement gradient, List<GradientStop> stops) {
  final own = gradient.childElements.where((e) => e.localName == 'stop').toList();
  for (var i = 0; i < stops.length; i++) {
    final element = i < own.length ? own[i] : buildElement('stop');
    final stop = stops[i];
    element.setAttribute('offset', formatNumber(stop.offset));
    writePaintProperty(element, 'stop-color', stop.color);
    if (stop.opacity >= 0.999) {
      element.removeAttribute('stop-opacity');
    } else {
      writePaintProperty(element, 'stop-opacity', formatNumber(stop.opacity));
    }
    if (i >= own.length) gradient.children.add(element);
  }
  for (final extra in own.skip(stops.length)) {
    extra.remove();
  }
}

XmlElement _defsOf(XmlDocument document) {
  final root = document.rootElement;
  for (final child in root.childElements) {
    if (child.localName == 'defs') return child;
  }
  // At the end, so the paths of the layers do not move.
  final defs = buildElement('defs');
  root.children.add(defs);
  return defs;
}

String _newId(XmlDocument document) {
  final taken = {
    for (final element in document.rootElement.descendantElements) element.getAttribute('id'),
  };
  var n = 1;
  while (taken.contains('$editorGradientPrefix$n')) {
    n++;
  }
  return '$editorGradientPrefix$n';
}

// ------------------------------------------------------------- references

/// Every place that points at gradient [id]: a paint property that holds
/// `url(#id)`, an `href` to it, or a stylesheet (property `*`).
List<({XmlElement element, String property})> gradientReferences(XmlDocument document, String id) {
  final found = <({XmlElement element, String property})>[];
  final url = RegExp('url\\(\\s*[\'"]?#${RegExp.escape(id)}[\'"]?\\s*\\)');
  for (final element in document.rootElement.descendantElements) {
    if (element.localName == 'style') {
      if (url.hasMatch(styleText(element))) found.add((element: element, property: '*'));
      continue;
    }
    for (final attribute in element.attributes) {
      final name = attribute.localName;
      if (name == 'href') {
        if (attribute.value.trim() == '#$id') found.add((element: element, property: 'href'));
      } else if (name == 'style') {
        for (final declaration in attribute.value.split(';')) {
          final colon = declaration.indexOf(':');
          if (colon > 0 && url.hasMatch(declaration)) {
            found.add((element: element, property: declaration.substring(0, colon).trim()));
          }
        }
      } else if (url.hasMatch(attribute.value)) {
        found.add((element: element, property: name));
      }
    }
  }
  return found;
}

/// Removes editor-made gradients nothing uses; true when it removed any.
bool collectUnusedGradients(XmlDocument document) {
  var removed = false;
  var again = true;
  while (again) {
    again = false;
    final candidates = document.rootElement.descendantElements
        .where(
          (e) => _isGradient(e) && (e.getAttribute('id') ?? '').startsWith(editorGradientPrefix),
        )
        .toList();
    for (final gradient in candidates) {
      if (gradientReferences(document, gradient.getAttribute('id')!).isEmpty) {
        final holder = gradient.parent;
        gradient.remove();
        // The `<defs>` this editor opened for it goes too once it is empty.
        if (holder is XmlElement && holder.localName == 'defs' && holder.children.isEmpty) {
          holder.remove();
        }
        removed = again = true;
      }
    }
  }
  return removed;
}
