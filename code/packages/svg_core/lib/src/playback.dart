import 'package:xml/xml.dart';

import 'xml_support.dart';

/// Makes every animation repeat forever: SMIL elements get
/// `repeatCount="indefinite"` and CSS animations an infinite iteration count.
/// Used at render time for the "repeat animation" setting; never saved.
///
/// An animation others wait for (`begin="a.end"`) keeps its own count: if it
/// never ended, they would never start.
String forceLoop(String content) {
  final document = tryParseXml(content);
  if (document == null) return content;
  final root = document.rootElement;
  var changed = false;
  final awaited = {
    for (final element in root.descendantElements)
      if (smilTags.contains(element.localName))
        for (final match in _awaitedEnd.allMatches(element.getAttribute('begin') ?? ''))
          match.group(1),
  };
  for (final element in root.descendantElements) {
    if (smilTags.contains(element.localName) &&
        element.localName != 'set' &&
        !awaited.contains(element.getAttribute('id'))) {
      element
        ..setAttribute('repeatCount', 'indefinite')
        ..removeAttribute('repeatDur');
      changed = true;
    }
  }
  final hasCss = [root, ...root.descendantElements].any(
    (element) =>
        (element.localName == 'style' && styleText(element).contains('animation')) ||
        (element.getAttribute('style')?.contains('animation') ?? false),
  );
  if (hasCss) {
    root.children.add(
      buildElement(
        'style',
        attributes: {'data-sm-loop': ''},
        children: [XmlText('*{animation-iteration-count:infinite !important}')],
      ),
    );
    changed = true;
  }
  return changed ? document.toXmlString() : content;
}

/// `a.end` in a `begin` list: the animation `a` has to end first.
final _awaitedEnd = RegExp(r'([^\s;]+)\.end\b');

/// Makes every animation play a single time and stay on its last frame: SMIL
/// elements get `repeatCount="1"` and `fill="freeze"`, CSS animations one
/// iteration that keeps the final state. Used at render time when "repeat
/// animation" is off; never saved.
String forcePlayOnce(String content) {
  final document = tryParseXml(content);
  if (document == null) return content;
  final root = document.rootElement;
  var changed = false;
  for (final element in root.descendantElements) {
    if (smilTags.contains(element.localName) && element.localName != 'set') {
      element
        ..setAttribute('repeatCount', '1')
        ..setAttribute('fill', 'freeze')
        ..removeAttribute('repeatDur');
      // `0s;b.end` starts by itself and again after another one: a chain that
      // goes round forever. Only the first start stays.
      final begins = element.getAttribute('begin')?.split(';') ?? const [];
      final own = begins.where((begin) => !_awaitedEnd.hasMatch(begin)).toList();
      if (own.isNotEmpty && own.length < begins.length) {
        element.setAttribute('begin', own.join(';'));
      }
      changed = true;
    }
  }
  final hasCss = [root, ...root.descendantElements].any(
    (element) =>
        (element.localName == 'style' && styleText(element).contains('animation')) ||
        (element.getAttribute('style')?.contains('animation') ?? false),
  );
  if (hasCss) {
    root.children.add(
      buildElement(
        'style',
        attributes: {'data-sm-loop': 'once'},
        children: [
          XmlText(
            '*{animation-iteration-count:1 !important;animation-fill-mode:forwards !important}',
          ),
        ],
      ),
    );
    changed = true;
  }
  return changed ? document.toXmlString() : content;
}
