import 'package:xml/xml.dart';

import 'css.dart';
import 'xml_support.dart';

/// A rule of a `<style>` block, split per selector (`a, b {...}` gives two).
class CssRule {
  const CssRule(this.selector, this.declarations);

  final String selector;

  /// Lower-cased property → raw value (trimmed, `!important` kept).
  final Map<String, String> declarations;

  /// Whether [element] is matched by [selector] (simple selectors only, see
  /// [matchesSimpleSelector]).
  bool matches(XmlElement element) => matchesSimpleSelector(selector, element);
}

final _ruleText = RegExp(r'([^{};]+)\{([^{}]*)\}');

/// The rules of every `<style>` under [root], in document order, keeping the
/// declarations whose property passes [keep]. Rules left with nothing are
/// dropped. Only the rules that always apply are read (at-rules such as
/// `@media` are not entered), which is what the editor's lookups need.
List<CssRule> simpleRules(XmlElement root, bool Function(String property) keep) {
  final rules = <CssRule>[];
  for (final style in root.descendantElements.where((e) => e.localName == 'style')) {
    for (final match in _ruleText.allMatches(plainRules(styleText(style)))) {
      final declarations = <String, String>{};
      mapDeclarations(match.group(2)!, (property, value) {
        if (keep(property)) declarations[property] = value.trim();
        return value;
      });
      if (declarations.isEmpty) continue;
      for (final selector in match.group(1)!.split(',')) {
        rules.add(CssRule(selector.trim(), declarations));
      }
    }
  }
  return rules;
}

final _simple = RegExp(
  r'^([A-Za-z][\w-]*)?(?:\.([\w-]+))?(?:#([\w-]+))?(?:\[data-sm-t="(\d+)"\])?$',
);

/// Whether [element] is matched by [selector] when it is a simple one: a tag,
/// a `.class`, an `#id` and/or the editor's `[data-sm-t="n"]`, in that order
/// (`rect.bg`, `#sun`, `.a`). Anything else (combinators, pseudo-classes)
/// never matches.
bool matchesSimpleSelector(String selector, XmlElement element) {
  final match = _simple.firstMatch(selector);
  if (match == null || selector.isEmpty) return false;
  final tag = match.group(1);
  final cls = match.group(2);
  final id = match.group(3);
  final key = match.group(4);
  if (tag != null && tag != element.localName) return false;
  if (cls != null && !(element.getAttribute('class') ?? '').split(RegExp(r'\s+')).contains(cls)) {
    return false;
  }
  if (id != null && element.getAttribute('id') != id) return false;
  return key == null || element.getAttribute('data-sm-t') == key;
}

/// How strong a simple [selector] is: an id beats any class, a class (or the
/// editor's mark) beats a tag.
int _specificity(String selector) {
  final match = _simple.firstMatch(selector);
  if (match == null) return 0;
  return (match.group(3) == null ? 0 : 100) +
      (match.group(2) == null ? 0 : 10) +
      (match.group(4) == null ? 0 : 10) +
      (match.group(1) == null ? 0 : 1);
}

/// The value of [property] on [element], as CSS picks it: `!important` first,
/// then its inline `style`, then the matching rule of [rules] with the
/// strongest selector (the last one among equals), then its attribute.
/// `!important` is dropped. Null when none of them sets it (ancestors are not
/// looked at).
String? cssValueOf(XmlElement element, List<CssRule> rules, String property) {
  String? best;
  var strength = -1;
  void offer(String value, int priority) {
    final total = value.contains('!important') ? priority + 100000 : priority;
    if (total < strength) return;
    best = value.replaceAll('!important', '').trim();
    strength = total;
  }

  for (final rule in rules) {
    final value = rule.declarations[property];
    if (value != null && rule.matches(element)) offer(value, _specificity(rule.selector));
  }
  mapDeclarations(element.getAttribute('style') ?? '', (name, value) {
    if (name == property) offer(value, 10000);
    return value;
  });
  return best ?? element.getAttribute(property);
}
