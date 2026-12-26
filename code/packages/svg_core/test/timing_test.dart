import 'package:svg_core/svg_core.dart';
import 'package:test/test.dart';

void main() {
  group('changeSpeed keeps staggered animations in step', () {
    test('negative delays, in CSS and in SMIL', () {
      final css = SvgAnimationEdit.changeSpeed(
        '<svg><g style="animation:x 2s linear -0.5s infinite"/>'
        '<g style="animation-delay:-1s"/></svg>',
        2,
      );
      expect(css, contains('animation:x 1s linear -0.25s infinite'));
      expect(css, contains('animation-delay:-0.5s'));

      final smil = SvgAnimationEdit.changeSpeed('<svg><animate dur="2s" begin="-1s"/></svg>', 2);
      expect(smil, contains('dur="1s"'));
      expect(smil, contains('begin="-0.5s"'));
    });

    test('offsets from another animation', () {
      final svg = SvgAnimationEdit.changeSpeed(
        '<svg><animate id="ray-2" dur="2s"/>'
        '<animate dur="2s" begin="ray-2.end+1s;0s;click - 500ms;ray-2.end"/></svg>',
        2,
      );
      expect(svg, contains('begin="ray-2.end+0.5s;0s;click - 0.25s;ray-2.end"'));
    });

    test('a rule inside a media query is not taken for the usual one', () {
      final svg = SvgAnimationEdit.changeSpeed(
        '<svg><style>.a{animation:x 2s infinite}'
        '@media (prefers-reduced-motion:reduce){.a{animation:none}}</style>'
        '<rect class="a"/></svg>',
        2,
        only: const [
          ElementPath([1]),
        ],
      );
      expect(svg, contains('style="animation:x 1s infinite"'));
    });
  });

  test('an animation for who accepts motion is found in its media query', () {
    final svg = SvgAnimationEdit.changeSpeed(
      '<svg><style>@media (prefers-reduced-motion: no-preference){.a{animation:x 2s infinite}}'
      '</style><rect class="a"/></svg>',
      2,
      only: const [
        ElementPath([1]),
      ],
    );
    expect(svg, contains('style="animation:x 1s infinite"'));
  });

  test('a preset tells how long it lasts', () {
    const path = ElementPath([0]);
    final svg = SvgAnimationEdit.addPreset(
      '<svg><rect width="4" height="4"/></svg>',
      path,
      SvgAnimationPreset.pulse,
      seconds: 3.5,
    ).svg;
    expect(SvgAnimationEdit.secondsAt(svg, path), 3.5);
    expect(SvgAnimationEdit.secondsAt('<svg><rect/></svg>', path), isNull);
  });

  group('forceLoop and chained animations', () {
    test('an animation others wait for keeps its own count', () {
      final looped = forceLoop(
        '<svg><animate id="a" dur="1s"/><animate begin="a.end+.2s" dur="1s"/></svg>',
      );
      expect(looped, contains('<animate id="a" dur="1s"/>'));
      expect('indefinite'.allMatches(looped), hasLength(1));
    });

    test('playing once breaks a chain that starts itself again', () {
      final once = forcePlayOnce(
        '<svg><animate id="a" begin="0s;b.end" dur="1s"/><animate id="b" begin="a.end" dur="1s"/></svg>',
      );
      expect(once, contains('begin="0s"'));
      expect(once, contains('begin="a.end"'));
    });
  });
}
