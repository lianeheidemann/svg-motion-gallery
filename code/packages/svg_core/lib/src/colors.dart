import 'dart:math' as math;

import 'package:xml/xml.dart';

import 'css.dart';
import 'xml_support.dart';

/// Parsing and formatting of CSS/SVG color values.
class SvgColorValue {
  const SvgColorValue._();

  /// Every CSS color name, lower-cased.
  static const named = <String, String>{
    'aliceblue': '#F0F8FF',
    'antiquewhite': '#FAEBD7',
    'aqua': '#00FFFF',
    'aquamarine': '#7FFFD4',
    'azure': '#F0FFFF',
    'beige': '#F5F5DC',
    'bisque': '#FFE4C4',
    'black': '#000000',
    'blanchedalmond': '#FFEBCD',
    'blue': '#0000FF',
    'blueviolet': '#8A2BE2',
    'brown': '#A52A2A',
    'burlywood': '#DEB887',
    'cadetblue': '#5F9EA0',
    'chartreuse': '#7FFF00',
    'chocolate': '#D2691E',
    'coral': '#FF7F50',
    'cornflowerblue': '#6495ED',
    'cornsilk': '#FFF8DC',
    'crimson': '#DC143C',
    'cyan': '#00FFFF',
    'darkblue': '#00008B',
    'darkcyan': '#008B8B',
    'darkgoldenrod': '#B8860B',
    'darkgray': '#A9A9A9',
    'darkgreen': '#006400',
    'darkgrey': '#A9A9A9',
    'darkkhaki': '#BDB76B',
    'darkmagenta': '#8B008B',
    'darkolivegreen': '#556B2F',
    'darkorange': '#FF8C00',
    'darkorchid': '#9932CC',
    'darkred': '#8B0000',
    'darksalmon': '#E9967A',
    'darkseagreen': '#8FBC8F',
    'darkslateblue': '#483D8B',
    'darkslategray': '#2F4F4F',
    'darkslategrey': '#2F4F4F',
    'darkturquoise': '#00CED1',
    'darkviolet': '#9400D3',
    'deeppink': '#FF1493',
    'deepskyblue': '#00BFFF',
    'dimgray': '#696969',
    'dimgrey': '#696969',
    'dodgerblue': '#1E90FF',
    'firebrick': '#B22222',
    'floralwhite': '#FFFAF0',
    'forestgreen': '#228B22',
    'fuchsia': '#FF00FF',
    'gainsboro': '#DCDCDC',
    'ghostwhite': '#F8F8FF',
    'gold': '#FFD700',
    'goldenrod': '#DAA520',
    'gray': '#808080',
    'green': '#008000',
    'greenyellow': '#ADFF2F',
    'grey': '#808080',
    'honeydew': '#F0FFF0',
    'hotpink': '#FF69B4',
    'indianred': '#CD5C5C',
    'indigo': '#4B0082',
    'ivory': '#FFFFF0',
    'khaki': '#F0E68C',
    'lavender': '#E6E6FA',
    'lavenderblush': '#FFF0F5',
    'lawngreen': '#7CFC00',
    'lemonchiffon': '#FFFACD',
    'lightblue': '#ADD8E6',
    'lightcoral': '#F08080',
    'lightcyan': '#E0FFFF',
    'lightgoldenrodyellow': '#FAFAD2',
    'lightgray': '#D3D3D3',
    'lightgreen': '#90EE90',
    'lightgrey': '#D3D3D3',
    'lightpink': '#FFB6C1',
    'lightsalmon': '#FFA07A',
    'lightseagreen': '#20B2AA',
    'lightskyblue': '#87CEFA',
    'lightslategray': '#778899',
    'lightslategrey': '#778899',
    'lightsteelblue': '#B0C4DE',
    'lightyellow': '#FFFFE0',
    'lime': '#00FF00',
    'limegreen': '#32CD32',
    'linen': '#FAF0E6',
    'magenta': '#FF00FF',
    'maroon': '#800000',
    'mediumaquamarine': '#66CDAA',
    'mediumblue': '#0000CD',
    'mediumorchid': '#BA55D3',
    'mediumpurple': '#9370DB',
    'mediumseagreen': '#3CB371',
    'mediumslateblue': '#7B68EE',
    'mediumspringgreen': '#00FA9A',
    'mediumturquoise': '#48D1CC',
    'mediumvioletred': '#C71585',
    'midnightblue': '#191970',
    'mintcream': '#F5FFFA',
    'mistyrose': '#FFE4E1',
    'moccasin': '#FFE4B5',
    'navajowhite': '#FFDEAD',
    'navy': '#000080',
    'oldlace': '#FDF5E6',
    'olive': '#808000',
    'olivedrab': '#6B8E23',
    'orange': '#FFA500',
    'orangered': '#FF4500',
    'orchid': '#DA70D6',
    'palegoldenrod': '#EEE8AA',
    'palegreen': '#98FB98',
    'paleturquoise': '#AFEEEE',
    'palevioletred': '#DB7093',
    'papayawhip': '#FFEFD5',
    'peachpuff': '#FFDAB9',
    'peru': '#CD853F',
    'pink': '#FFC0CB',
    'plum': '#DDA0DD',
    'powderblue': '#B0E0E6',
    'purple': '#800080',
    'rebeccapurple': '#663399',
    'red': '#FF0000',
    'rosybrown': '#BC8F8F',
    'royalblue': '#4169E1',
    'saddlebrown': '#8B4513',
    'salmon': '#FA8072',
    'sandybrown': '#F4A460',
    'seagreen': '#2E8B57',
    'seashell': '#FFF5EE',
    'sienna': '#A0522D',
    'silver': '#C0C0C0',
    'skyblue': '#87CEEB',
    'slateblue': '#6A5ACD',
    'slategray': '#708090',
    'slategrey': '#708090',
    'snow': '#FFFAFA',
    'springgreen': '#00FF7F',
    'steelblue': '#4682B4',
    'tan': '#D2B48C',
    'teal': '#008080',
    'thistle': '#D8BFD8',
    'tomato': '#FF6347',
    'turquoise': '#40E0D0',
    'violet': '#EE82EE',
    'wheat': '#F5DEB3',
    'white': '#FFFFFF',
    'whitesmoke': '#F5F5F5',
    'yellow': '#FFFF00',
    'yellowgreen': '#9ACD32',
  };

  /// `#RRGGBB` (uppercase) for a hex, `rgb()`, `hsl()` or named color;
  /// null for anything else (`none`, `url(...)`, `currentColor`...).
  static String? normalize(String token) {
    final value = token.trim().toLowerCase();
    if (value.startsWith('#')) {
      final hex = value.substring(1);
      if (!RegExp(r'^[0-9a-f]+$').hasMatch(hex)) return null;
      return switch (hex.length) {
        3 || 4 => '#${hex[0] * 2}${hex[1] * 2}${hex[2] * 2}'.toUpperCase(),
        6 || 8 => '#${hex.substring(0, 6)}'.toUpperCase(),
        _ => null,
      };
    }
    final function = _function.firstMatch(value);
    if (function != null) {
      final parts = _arguments(function.group(2)!);
      if (parts.length < 3) return null;
      final channels = function.group(1) == 'hsl' ? _fromHsl(parts) : _fromRgb(parts);
      if (channels == null) return null;
      return '#${channels.map((c) => c.round().clamp(0, 255).toRadixString(16).padLeft(2, '0')).join()}'
          .toUpperCase();
    }
    return named[value];
  }

  static final _function = RegExp(r'^(rgb|hsl)a?\(([^)]*)\)$');

  static List<String> _arguments(String text) =>
      text.split(RegExp(r'[\s,/]+')).where((part) => part.isNotEmpty).toList();

  /// Red, green and blue (0..255) of `rgb()` arguments, or null.
  static List<double>? _fromRgb(List<String> parts) {
    final channels = <double>[];
    for (final part in parts.take(3)) {
      final number = double.tryParse(part.replaceAll('%', ''));
      if (number == null) return null;
      channels.add(part.endsWith('%') ? number * 2.55 : number);
    }
    return channels;
  }

  /// Red, green and blue (0..255) of `hsl()` arguments, or null.
  static List<double>? _fromHsl(List<String> parts) {
    final hue = double.tryParse(parts[0].replaceAll('deg', ''));
    final saturation = double.tryParse(parts[1].replaceAll('%', ''));
    final lightness = double.tryParse(parts[2].replaceAll('%', ''));
    if (hue == null || saturation == null || lightness == null) return null;
    final s = saturation.clamp(0, 100) / 100;
    final l = lightness.clamp(0, 100) / 100;
    double channel(int n) {
      final k = (n + hue / 30) % 12;
      return 255 * (l - s * math.min(l, 1 - l) * math.max(-1, math.min(k - 3, math.min(9 - k, 1))));
    }

    return [channel(0), channel(8), channel(4)];
  }

  static final _token = RegExp(
    r'url\([^)]*\)|var\([^)]*\)|#[0-9a-fA-F]{3,8}(?![\w-])|(?:rgb|hsl)a?\([^)]*\)|(?<![\w#.-])[a-zA-Z]+(?![\w(-])',
  );

  /// Calls [replace] for every color inside [value] (a paint value, a SMIL
  /// `values` list or a CSS declaration value) and splices the result back.
  /// [replace] receives the raw token and its normalized form.
  static String mapColors(String value, String Function(String token, String normalized) replace) =>
      value.replaceAllMapped(_token, (match) {
        final token = match.group(0)!;
        if (token.startsWith('url(') || token.startsWith('var(')) return token;
        final normalized = normalize(token);
        return normalized == null ? token : replace(token, normalized);
      });

  /// Rewrites [token] with the RGB of [hex], keeping the token's alpha.
  static String recolor(String token, String hex) {
    final lower = token.trim().toLowerCase();
    if (lower.startsWith('#') && (lower.length == 5 || lower.length == 9)) {
      final alpha = lower.length == 5 ? lower[4] * 2 : lower.substring(7);
      return '$hex${alpha.toUpperCase()}';
    }
    final function = _function.firstMatch(lower);
    if (function != null) {
      final parts = _arguments(function.group(2)!);
      if (parts.length == 4) {
        final value = int.parse(hex.substring(1), radix: 16);
        return 'rgba(${value >> 16 & 255}, ${value >> 8 & 255}, ${value & 255}, ${parts[3]})';
      }
    }
    return hex;
  }
}

const _paintAttributes = {'fill', 'stroke', 'stop-color', 'flood-color', 'lighting-color', 'color'};
const _cssColorProperties = {
  ..._paintAttributes,
  'background',
  'background-color',
  'border-color',
  'outline-color',
};
const _smilValueAttributes = {'values', 'from', 'to', 'by'};

/// Document-wide color operations (the editor's "Colors" tab).
class SvgColors {
  const SvgColors._();

  /// Distinct colors used by the document, in order of first appearance.
  static List<String> palette(String svg) {
    final colors = <String>{};
    _rewrite(svg, (token, normalized) {
      colors.add(normalized);
      return token;
    });
    return colors.toList();
  }

  /// Replaces every occurrence of color [from] (any notation) with [to].
  static String replace(String svg, String from, String to) {
    final source = SvgColorValue.normalize(from);
    final target = SvgColorValue.normalize(to);
    if (source == null || target == null || source == target) return svg;
    return _rewrite(
      svg,
      (token, normalized) => normalized == source ? SvgColorValue.recolor(token, target) : token,
    );
  }

  static String _rewrite(String svg, String Function(String token, String normalized) replace) {
    final document = tryParseSvg(svg);
    if (document == null) return svg;
    final root = document.rootElement;
    String mapCss(String property, String value) =>
        _cssColorProperties.contains(property) ? SvgColorValue.mapColors(value, replace) : value;

    for (final element in [root, ...root.descendantElements]) {
      final animatesColor = _paintAttributes.contains(element.getAttribute('attributeName'));
      for (final attribute in element.attributes) {
        final name = attribute.localName;
        if (_paintAttributes.contains(name) ||
            (animatesColor && _smilValueAttributes.contains(name))) {
          attribute.value = SvgColorValue.mapColors(attribute.value, replace);
        } else if (name == 'style') {
          attribute.value = mapDeclarations(attribute.value, mapCss);
        }
      }
      if (element.localName == 'style') {
        setStyleText(element, mapStylesheetDeclarations(styleText(element), mapCss));
      }
    }
    return document.toXmlString();
  }
}
