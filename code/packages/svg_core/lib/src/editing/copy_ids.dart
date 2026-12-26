import 'package:xml/xml.dart';

import '../css.dart';
import '../xml_support.dart';

/// Attribute the editor's per-theme rules find an element by.
const _themeAttribute = 'data-sm-t';

final _reference = RegExp(r'''url\(\s*["']?#([^)"']+)["']?\s*\)|^#(.+)$''');
final _timing = RegExp(r'([^\s;]+)(\.(?:begin|end|repeat)\b)');
final _themeRule = RegExp(r'(\[data-sm-t="\d+"\])(\s*\{[^{}]*\})');
final _rulePrelude = RegExp(r'([^{};]+)\{');

/// Makes [copy], a copy of an element of [root] not yet inserted, stand on its
/// own: new `id`s and theme numbers, the references inside it pointing at
/// them, and the rules of the stylesheets that name the old ones naming the
/// new ones too, so it looks the same.
void separateCopy(XmlElement root, XmlElement copy) {
  final nodes = [copy, ...copy.descendantElements];
  final all = [root, ...root.descendantElements];
  final taken = {for (final element in all) ?element.getAttribute('id')};
  var theme = 0;
  for (final element in all) {
    final number = int.tryParse(element.getAttribute(_themeAttribute) ?? '') ?? 0;
    if (number > theme) theme = number;
  }

  final ids = <String, String>{};
  final marks = <String, String>{};
  final selectors = <String, String>{};
  for (final node in nodes) {
    final id = node.getAttribute('id');
    if (id != null) {
      var next = '$id-copy';
      for (var i = 2; !taken.add(next); i++) {
        next = '$id-copy$i';
      }
      node.setAttribute('id', next);
      ids[id] = next;
      selectors['#$id'] = '#$next';
    }
    final mark = node.getAttribute(_themeAttribute);
    if (mark != null) {
      node.setAttribute(_themeAttribute, '${++theme}');
      marks['[$_themeAttribute="$mark"]'] = '[$_themeAttribute="$theme"]';
    }
  }
  if (selectors.isEmpty && marks.isEmpty) return;

  for (final node in nodes) {
    for (final attribute in node.attributes) {
      if (attribute.localName == 'begin' || attribute.localName == 'end') {
        attribute.value = attribute.value.replaceAllMapped(
          _timing,
          (match) => '${ids[match.group(1)] ?? match.group(1)}${match.group(2)}',
        );
      } else if (attribute.value.contains('#')) {
        attribute.value = attribute.value.replaceAllMapped(_reference, (match) {
          final id = match.group(1) ?? match.group(2);
          final next = ids[id];
          return next == null ? match.group(0)! : match.group(0)!.replaceFirst('#$id', '#$next');
        });
      }
    }
  }
  for (final style in all.where((element) => element.localName == 'style')) {
    final css = styleText(style);
    // The editor writes one rule per mark and reads them back that way.
    final next = _alsoFor(css, selectors).replaceAllMapped(_themeRule, (match) {
      final copied = marks[match.group(1)];
      return copied == null ? match.group(0)! : '${match.group(0)}$copied${match.group(2)}';
    });
    if (next != css) setStyleText(style, next);
  }
}

/// [css] with every selector that uses a key of [selectors] followed by the
/// same one for its value.
String _alsoFor(String css, Map<String, String> selectors) =>
    css.replaceAllMapped(_rulePrelude, (match) {
      final prelude = match.group(1)!;
      if (prelude.contains('@')) return match.group(0)!;
      final out = <String>[];
      for (final selector in splitTopLevel(prelude, ',')) {
        out.add(selector);
        var copied = selector;
        for (final MapEntry(key: old, value: next) in selectors.entries) {
          copied = copied.replaceAll(RegExp('${RegExp.escape(old)}(?![\\w-])'), next);
        }
        if (copied != selector) out.add(copied.trim());
      }
      return '${out.join(',')}{';
    });
