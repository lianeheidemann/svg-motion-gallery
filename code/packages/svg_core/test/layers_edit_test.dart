import 'package:svg_core/svg_core.dart';
import 'package:test/test.dart';

void main() {
  test('a long text is given whole, and short for the list', () {
    const long = 'A sentence with more than twenty-four letters';
    final layer = SvgLayers.list('<svg><text>$long</text></svg>').single;
    expect(layer.text, long);
    expect(layer.shortText, 'A sentence with more tha…');
  });

  group('duplicate', () {
    const first = ElementPath([1]);

    test('ids stay unique however many copies are made', () {
      var svg = '<svg><style/><rect id="a"/></svg>';
      for (var i = 0; i < 3; i++) {
        svg = SvgLayers.duplicate(svg, first).svg;
      }
      final ids = [for (final layer in SvgLayers.list(svg)) layer.id];
      expect(ids.toSet(), hasLength(4));
    });

    test('the copy keeps the look its id gives, and points at its own parts', () {
      final svg = SvgLayers.duplicate(
        '<svg><style>#a,.x{fill:red}#ab{fill:blue}</style>'
        '<g id="a"><linearGradient id="g"/><rect fill="url(#g)"/><use href="#g"/></g></svg>',
        first,
      ).svg;
      expect(svg, contains('#a,#a-copy,.x{fill:red}#ab{fill:blue}'));
      expect(svg, contains('url(#g-copy)'));
      expect(svg, contains('href="#g-copy"'));
      expect(svg, contains('url(#g)'));
    });

    test('painting the copy in one theme leaves the original alone', () {
      const base =
          '<svg><style>@media (prefers-color-scheme:dark){.z{fill:#111111}}</style>'
          '<rect fill="#ff0000"/></svg>';
      final painted = SvgThemeEdit.setPaint(base, first, '#00FF00', SvgColorScheme.dark, 'fill');
      String? dark(String svg, ElementPath path) =>
          SvgThemeEdit.paintFor(svg, path, SvgColorScheme.dark, 'fill');
      expect(dark(painted, first), '#00FF00');

      final copied = SvgLayers.duplicate(painted, first);
      expect(dark(copied.svg, copied.selection!), '#00FF00');
      final repainted = SvgThemeEdit.setPaint(
        copied.svg,
        copied.selection!,
        '#0000FF',
        SvgColorScheme.dark,
        'fill',
      );
      expect(dark(repainted, copied.selection!), '#0000FF');
      expect(dark(repainted, first), '#00FF00');
    });
  });

  test('the box of a shape counts its own transform and px sizes', () {
    final moved = SvgHitTest.movables(
      '<svg><rect x="1" width="10px" height="20px" transform="translate(5 6) scale(2)"/></svg>',
    ).single.bounds;
    expect([moved.left, moved.top, moved.right, moved.bottom], [7, 6, 27, 46]);
  });

  test('fill on an animation says what stays after it, not a color', () {
    expect(
      lintSvgValues('<svg><animate fill="freeze"/><animateTransform fill="remove"/></svg>'),
      isEmpty,
    );
    expect(lintSvgValues('<svg><rect fill="freeze"/></svg>'), hasLength(1));
    expect(lintSvgValues('<svg><animate fill="frozen"/></svg>'), hasLength(1));
  });
}
