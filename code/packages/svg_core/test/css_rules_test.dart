import 'package:svg_core/svg_core.dart';
import 'package:test/test.dart';

void main() {
  group('comments in CSS', () {
    const path = ElementPath([1]);

    test('do not hide the rule after them', () {
      const svg = '<svg><style>/* sky: */ .a{fill:#ff0000}</style><rect class="a"/></svg>';
      expect(SvgThemeEdit.paintFor(svg, path, SvgColorScheme.light, 'fill'), '#FF0000');
    });

    test('do not hide the property after them', () {
      const svg = '<svg><style>.a{/* a:b */fill:#ff0000}</style><rect class="a"/></svg>';
      expect(SvgThemeEdit.paintFor(svg, path, SvgColorScheme.light, 'fill'), '#FF0000');
      expect(SvgColors.palette(svg), ['#FF0000']);
      expect(SvgColors.replace(svg, '#FF0000', '#00FF00'), contains('/* a:b */fill:#00FF00'));
    });
  });

  test('the strongest selector gives the color, not the last rule', () {
    const svg =
        '<svg><style>#a{fill:#ff0000}.x{fill:#0000ff}</style><rect id="a" class="x"/></svg>';
    String? fill(String svg) =>
        SvgThemeEdit.paintFor(svg, const ElementPath([1]), SvgColorScheme.light, 'fill');
    expect(fill(svg), '#FF0000');
    expect(fill(svg.replaceFirst('#0000ff', '#0000ff !important')), '#0000FF');
  });

  group('SvgCssInliner', () {
    test('a statement such as @import does not spoil the next rule', () {
      final out = SvgCssInliner.inline(
        '<svg><style>@charset "utf-8";'
        '@import url("https://fonts.example/css2?family=A:wght@400;700");'
        '.a{fill:#ff0000}</style><rect class="a"/></svg>',
      );
      expect(out, contains('fill="#ff0000"'));
    });

    test('!important wins over a later rule, a stronger selector and the style', () {
      final out = SvgCssInliner.inline(
        '<svg><style>.a{fill:red !important;stroke:red !important}#b{fill:blue}</style>'
        '<rect id="b" class="a" style="stroke:blue"/></svg>',
      );
      expect(out, contains('fill="red"'));
      expect(out, contains('stroke="red"'));
      expect(out, isNot(contains('blue')));
    });
  });
}
