import 'package:svg_core/svg_core.dart';
import 'package:test/test.dart';

const base =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 50">'
    '<defs><linearGradient id="g"><stop stop-color="#0f0"/></linearGradient></defs>'
    '<rect id="bg" width="100" height="50" fill="#040D19"/>'
    '<g id="group" transform="translate(10 10)"><circle r="5" fill="red"/><path d="M0 0" stroke="#FF0000"/></g>'
    '<text x="5" y="5">Hi</text>'
    '</svg>';

void main() {
  group('SvgLayers', () {
    test('lists drawable elements with depth and paths', () {
      final layers = SvgLayers.list(base);
      expect(layers.map((l) => l.tag), ['rect', 'g', 'circle', 'path', 'text']);
      expect(layers.map((l) => l.depth), [0, 0, 1, 1, 0]);
      expect(layers[2].path, const ElementPath([2, 0]));
      expect(layers.first.id, 'bg');
      expect(layers.last.text, 'Hi');
    });

    test('toggles visibility', () {
      final hidden = SvgLayers.toggleVisibility(base, const ElementPath([1]));
      expect(SvgLayers.list(hidden).first.visible, isFalse);
      final shown = SvgLayers.toggleVisibility(hidden, const ElementPath([1]));
      expect(SvgLayers.list(shown).first.visible, isTrue);
    });

    group('the eye hides a layer in both versions', () {
      // Like the bundled sun-moon: the stylesheet shows the night in dark.
      const sunMoon =
          '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10">'
          '<style>.sun{display:none}.night{display:inline}'
          '@media (prefers-color-scheme: light){.sun{display:inline}.night{display:none}}</style>'
          '<g class="night"><circle r="1"/></g><g class="sun"><circle r="2"/></g></svg>';
      const night = ElementPath([1]);
      const sun = ElementPath([2]);

      test('even when a rule of the stylesheet shows it', () {
        final hidden = SvgLayers.toggleVisibility(sunMoon, night);
        expect(SvgLayers.list(hidden).first.visible, isFalse);
        for (final scheme in SvgColorScheme.values) {
          expect(SvgThemeEdit.isShown(hidden, night, scheme), isFalse, reason: '$scheme');
          expect(SvgThemeEdit.isShown(hidden, const ElementPath([1, 0]), scheme), isFalse);
        }
        final marks = SvgThemeMarks.list(hidden);
        expect(marks[night]!.shownIn, isEmpty);
        expect(marks[const ElementPath([1, 0])]!.shownIn, isEmpty);

        final shown = SvgLayers.toggleVisibility(hidden, night);
        expect(shown, isNot(contains('style=')), reason: 'nothing left behind');
        expect(SvgThemeEdit.isShown(shown, night, SvgColorScheme.dark), isTrue);
      });

      test('even when the theme settings show it in one version', () {
        final shownInDark = SvgThemeEdit.setShown(sunMoon, sun, true, SvgColorScheme.dark);
        expect(SvgThemeEdit.isShown(shownInDark, sun, SvgColorScheme.dark), isTrue);
        final hidden = SvgLayers.toggleVisibility(shownInDark, sun);
        expect(SvgThemeEdit.isShown(hidden, sun, SvgColorScheme.dark), isFalse);
        expect(SvgThemeEdit.isShown(hidden, sun, SvgColorScheme.light), isFalse);
        final back = SvgLayers.toggleVisibility(hidden, sun);
        expect(SvgThemeEdit.isShown(back, sun, SvgColorScheme.dark), isTrue, reason: 'kept');
      });

      test('keeps the rest of the style, and shows what older versions hid', () {
        const styled =
            '<svg xmlns="http://www.w3.org/2000/svg"><rect style="fill:red;display:inline"/>'
            '<circle display="none" r="1"/></svg>';
        final hidden = SvgLayers.toggleVisibility(styled, const ElementPath([0]));
        expect(hidden, contains('style="fill:red;display:none !important"'));
        expect(
          SvgLayers.toggleVisibility(hidden, const ElementPath([0])),
          contains('style="fill:red"'),
        );
        final old = SvgLayers.toggleVisibility(styled, const ElementPath([1]));
        expect(old, contains('<circle r="1"/>'), reason: 'the old attribute goes');
        expect(SvgLayers.list(old).last.visible, isTrue);
      });

      test('in the still renderer too', () {
        final hidden = SvgLayers.toggleVisibility(sunMoon, night);
        final still = SvgCssInliner.inline(SvgThemeResolver.resolve(hidden, SvgColorScheme.dark));
        expect(still, isNot(contains('!important')), reason: 'flutter_svg reads style too');
        expect(still, contains('display="none"'));
      });
    });

    test('renames a layer without touching its id, and clears the name', () {
      final named = SvgLayers.rename(base, const ElementPath([1]), '  Fundo  ');
      expect(named, contains('data-name="Fundo"'));
      expect(named, contains('id="bg"'));
      expect(SvgLayers.list(named).firstWhere((l) => l.id == 'bg').name, 'Fundo');
      final cleared = SvgLayers.rename(named, const ElementPath([1]), '   ');
      expect(cleared, isNot(contains('data-name')));
      expect(SvgLayers.list(cleared).firstWhere((l) => l.id == 'bg').name, isNull);
    });

    test('removes, duplicates and reorders', () {
      final removed = SvgLayers.remove(base, const ElementPath([1]));
      expect(removed.selection, isNull);
      expect(SvgLayers.list(removed.svg).first.tag, 'g');

      final duplicated = SvgLayers.duplicate(base, const ElementPath([1]));
      expect(duplicated.selection, const ElementPath([2]));
      expect(duplicated.svg, contains('id="bg-copy"'));

      final forward = SvgLayers.bringForward(base, const ElementPath([1]));
      expect(forward.selection, const ElementPath([2]));
      expect(SvgLayers.list(forward.svg).first.tag, 'g');

      final backward = SvgLayers.sendBackward(forward.svg, forward.selection!);
      expect(SvgLayers.list(backward.svg).first.tag, 'rect');
      expect(SvgLayers.sendBackward(base, const ElementPath([1])).svg, base);
    });

    test('edits text', () {
      final edited = SvgLayers.setText(base, const ElementPath([3]), 'Olá');
      expect(edited, contains('>Olá</text>'));
    });
  });

  group('SvgTransformEdit', () {
    test('stretches only the width or only the height, and reads it back', () {
      const values = SvgTransformValues(scale: 2, widthFactor: 0.5, heightFactor: 1.5);
      final result = SvgTransformEdit.apply(base, const ElementPath([2]), values);
      expect(result.svg, contains('scale(1 3)'), reason: 'scale 2 x (0.5, 1.5)');
      final read = SvgTransformEdit.read(result.svg, result.selection);
      // The bars read back exactly what was set.
      expect(read.scale, closeTo(2, 1e-9));
      expect(read.widthFactor, closeTo(0.5, 1e-9));
      expect(read.heightFactor, closeTo(1.5, 1e-9));
      // Without the note (e.g. code edited by hand) the products still read.
      final bare = result.svg.replaceAll(RegExp(r' data-sm-wh="[^"]*"'), '');
      final plain = SvgTransformEdit.read(bare, result.selection);
      expect(plain.scale * plain.widthFactor, closeTo(1, 1e-9));
      expect(plain.scale * plain.heightFactor, closeTo(3, 1e-9));
      // Equal factors (a locked pair) are kept apart from the scale too.
      final locked = SvgTransformEdit.apply(
        base,
        const ElementPath([2]),
        const SvgTransformValues(widthFactor: 1.5, heightFactor: 1.5),
      );
      final back = SvgTransformEdit.read(locked.svg, locked.selection);
      expect(back.scale, closeTo(1, 1e-9));
      expect(back.widthFactor, closeTo(1.5, 1e-9));
      expect(back.heightFactor, closeTo(1.5, 1e-9));
      expect(const SvgTransformValues(widthFactor: 2).isIdentity, isFalse);
      expect(
        SvgTransformEdit.apply(base, const ElementPath([2]), const SvgTransformValues()).svg,
        base,
      );
    });

    const values = SvgTransformValues(
      translateX: 5,
      translateY: -2.5,
      rotation: 30,
      scale: 1.5,
      opacity: .5,
    );

    test('wraps the whole drawing and reads the values back', () {
      final result = SvgTransformEdit.apply(base, null, values);
      expect(result.selection, isNull);
      expect(result.svg, contains('data-sm-edit="root"'));
      expect(result.svg, contains('translate(5 -2.5) rotate(30) scale(1.5)'));
      expect(result.svg, contains('<defs>'), reason: 'defs stay outside the wrapper');
      expect(SvgTransformEdit.read(result.svg, null), values);

      final again = SvgTransformEdit.apply(result.svg, null, values.copyWith(rotation: 45));
      expect(RegExp('data-sm-edit').allMatches(again.svg).length, 1);
      expect(SvgTransformEdit.read(again.svg, null).rotation, 45);
    });

    test('identity removes the wrapper again', () {
      final wrapped = SvgTransformEdit.apply(base, null, values).svg;
      final restored = SvgTransformEdit.apply(wrapped, null, SvgTransformValues.identity).svg;
      expect(restored, isNot(contains('data-sm-edit')));
      expect(SvgLayers.list(restored).map((l) => l.tag), SvgLayers.list(base).map((l) => l.tag));
    });

    test('wraps one element, keeps its own transform and selects the wrapper', () {
      final result = SvgTransformEdit.apply(base, const ElementPath([2]), values);
      expect(result.svg, contains('transform="translate(10 10)"'));
      expect(result.selection, const ElementPath([2]));
      expect(SvgTransformEdit.read(result.svg, result.selection), values);
      expect(
        SvgTransformEdit.read(result.svg, const ElementPath([2, 0])),
        values,
        reason: 'selecting the wrapped element finds its wrapper',
      );

      final undone = SvgTransformEdit.apply(
        result.svg,
        result.selection,
        SvgTransformValues.identity,
      );
      expect(undone.svg, isNot(contains('data-sm-edit')));
      expect(undone.selection, const ElementPath([2]));
    });
  });

  group('SvgDocumentEdit.ensureViewBox', () {
    test('adds a viewBox from the declared size only when missing', () {
      expect(
        SvgDocumentEdit.ensureViewBox('<svg width="40" height="20"/>'),
        contains('viewBox="0 0 40 20"'),
      );
      const withBox = '<svg width="40" height="20" viewBox="0 0 4 2"/>';
      expect(SvgDocumentEdit.ensureViewBox(withBox), same(withBox));
      const relative = '<svg width="100%" height="20"/>';
      expect(SvgDocumentEdit.ensureViewBox(relative), same(relative));
    });
  });

  group('SvgPaintEdit.inherited', () {
    const doc =
        '<svg xmlns="http://www.w3.org/2000/svg">'
        '<g fill="none" stroke="url(#g)"><path d="M0 0" stroke-width="2"/>'
        '<path d="M1 1" fill="#00FF00"/></g></svg>';
    const first = ElementPath([0, 0]);
    const second = ElementPath([0, 1]);

    test('falls back to the group when the element sets nothing', () {
      expect(SvgPaintEdit.inherited(doc, first, 'fill'), 'none');
      expect(SvgPaintEdit.inherited(doc, first, 'stroke'), 'url(#g)');
    });

    test('an own value wins; nothing set anywhere is null', () {
      expect(SvgPaintEdit.inherited(doc, second, 'fill'), '#00FF00');
      expect(
        SvgPaintEdit.inherited(
          '<svg xmlns="http://www.w3.org/2000/svg"><g/></svg>',
          const ElementPath([0]),
          'fill',
        ),
        isNull,
      );
    });
  });

  group('SvgDocumentEdit.copyWindow', () {
    test('takes viewBox, width and height from the other drawing, keeping the content', () {
      const original =
          '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="50" viewBox="0 0 100 50">'
          '<rect width="100" height="50" fill="#FF0000"/></svg>';
      final cropped = SvgDocumentEdit.setViewBox(
        original.replaceAll('#FF0000', '#00FF00'),
        minX: 10,
        minY: 5,
        width: 50,
        height: 25,
      );
      final result = SvgDocumentEdit.copyWindow(original, from: cropped);
      expect(result, contains('viewBox="10 5 50 25"'));
      expect(result, contains('width="50"'));
      expect(result, contains('height="25"'));
      expect(result, contains('#FF0000'), reason: 'the content is the original');
      expect(result, isNot(contains('#00FF00')));
    });

    test('removes what the other drawing does not have; invalid XML is left alone', () {
      const withSize = '<svg xmlns="http://www.w3.org/2000/svg" width="9" height="9"><g/></svg>';
      const bare = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 4 4"><g/></svg>';
      final result = SvgDocumentEdit.copyWindow(withSize, from: bare);
      expect(result, contains('viewBox="0 0 4 4"'));
      expect(result, isNot(contains('width=')));
      expect(SvgDocumentEdit.copyWindow('not xml', from: bare), 'not xml');
      expect(SvgDocumentEdit.copyWindow(bare, from: 'not xml'), bare);
    });
  });

  group('SvgDocumentEdit.setSize', () {
    test('adds a viewBox before resizing when missing', () {
      final resized = SvgDocumentEdit.setSize(
        '<svg width="10" height="20"/>',
        width: 30,
        height: 60,
      );
      expect(resized, contains('viewBox="0 0 10 20"'));
      expect(resized, contains('width="30"'));
      expect(SvgMetadata.parse(resized).height, 60);
    });
  });

  group('SvgColors', () {
    test('extracts a normalized palette in order', () {
      expect(SvgColors.palette(base), ['#00FF00', '#040D19', '#FF0000']);
    });

    test('replaces a color in every notation, ignoring url() references', () {
      const svg =
          '<svg><style>.a{fill:rgb(255,0,0)} .b{fill:url(#fade)}</style>'
          '<rect fill="red" stroke="#F00"/><circle style="fill:#ff000080"/>'
          '<animate attributeName="fill" values="#f00;#00f"/></svg>';
      final replaced = SvgColors.replace(svg, '#FF0000', '#00AAFF');
      expect(replaced, isNot(contains('red')));
      expect(replaced, contains('fill="#00AAFF" stroke="#00AAFF"'));
      expect(replaced, contains('fill:#00AAFF80'));
      expect(replaced, contains('values="#00AAFF;#00f"'));
      expect(replaced, contains('url(#fade)'));
      expect(replaced, contains('.a{fill:#00AAFF}'));
    });

    test('normalizes notations', () {
      expect(SvgColorValue.normalize('#abc'), '#AABBCC');
      expect(SvgColorValue.normalize('rgb(100%, 0%, 0%)'), '#FF0000');
      expect(SvgColorValue.normalize('rgba(0 128 255 / .5)'), '#0080FF');
      expect(SvgColorValue.normalize('White'), '#FFFFFF');
      expect(SvgColorValue.normalize('none'), isNull);
      expect(SvgColorValue.normalize('url(#a)'), isNull);
    });
  });

  group('ElementPaint', () {
    test('has an outline only when one is set and drawn', () {
      expect(const ElementPaint().hasStroke, isFalse);
      expect(const ElementPaint(stroke: 'none').hasStroke, isFalse);
      expect(const ElementPaint(stroke: 'url(#a)').hasStroke, isTrue);
    });

    test('is filled unless the fill is turned off', () {
      expect(const ElementPaint().hasFill, isTrue, reason: 'black by default');
      expect(const ElementPaint(fill: '#FF0000').hasFill, isTrue);
      expect(const ElementPaint(fill: 'none').hasFill, isFalse);
      expect(const ElementPaint(fill: 'transparent').hasFill, isFalse);
    });
  });

  group('SvgPaintEdit', () {
    test('reads and writes fill, stroke and stroke width', () {
      const circle = ElementPath([2, 0]);
      expect(SvgPaintEdit.read(base, circle).fillColor, '#FF0000');
      var svg = SvgPaintEdit.setFill(base, circle, '#123456');
      svg = SvgPaintEdit.setStroke(svg, circle, '#ABCDEF');
      svg = SvgPaintEdit.setStrokeWidth(svg, circle, 3);
      final paint = SvgPaintEdit.read(svg, circle);
      expect(paint.fillColor, '#123456');
      expect(paint.strokeColor, '#ABCDEF');
      expect(paint.strokeWidth, 3);
      expect(SvgPaintEdit.read(SvgPaintEdit.setFill(svg, circle, null), circle).fill, 'none');
    });

    test('style declarations are replaced by the new attribute', () {
      const svg = '<svg><rect style="fill:red;opacity:.5"/></svg>';
      final edited = SvgPaintEdit.setFill(svg, const ElementPath([0]), '#000000');
      expect(edited, contains('fill="#000000"'));
      expect(edited, contains('style="opacity:.5"'));
    });

    test('paints through editor wrappers', () {
      final wrapped = SvgTransformEdit.apply(
        base,
        const ElementPath([1]),
        const SvgTransformValues(rotation: 10),
      );
      final painted = SvgPaintEdit.setFill(wrapped.svg, wrapped.selection!, '#111111');
      expect(painted, contains('<rect id="bg" width="100" height="50" fill="#111111"/>'));
    });
  });

  group('SvgAnimationEdit', () {
    const animated =
        '<svg><style>.a{animation: spin 2s linear infinite; animation-delay: 500ms}</style>'
        '<circle><animate attributeName="r" dur="4s" begin="1s;x.end" repeatCount="indefinite"/></circle>'
        '<rect style="animation: pulse 1.5s"/></svg>';

    group('in the chosen layers only', () {
      const dots =
          '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10">'
          '<style>@keyframes pulse{50%{opacity:.5}}.s{animation:spin 3s linear infinite}</style>'
          '<circle r="1" style="animation:pulse 0.7s ease-in-out infinite"/>'
          '<circle r="2" style="animation:pulse 1.1s ease-in-out infinite"/>'
          '<rect class="s" width="1" height="1"/><rect class="s" width="2" height="2"/>'
          '<g><circle r="3"><animate attributeName="r" dur="4s" repeatCount="indefinite"/></circle></g>'
          '</svg>';
      const first = ElementPath([1]);
      const second = ElementPath([2]);
      const firstRect = ElementPath([3]);
      const group = ElementPath([5]);

      test('removing takes the animation off those layers and leaves the others', () {
        final out = SvgAnimationEdit.removeAll(dots, only: const [first, group]);
        expect(out, isNot(contains('0.7s')));
        expect(out, contains('1.1s'), reason: 'the other circle keeps its pulse');
        expect(out, isNot(contains('<animate')), reason: 'SMIL inside the group goes too');
        expect(out, contains('@keyframes pulse'), reason: 'the others still use it');
        expect(SvgAnimationEdit.animationIn(out, only: const [second]).animated, isTrue);
        expect(SvgAnimationEdit.animationIn(out, only: const [first]).animated, isFalse);
      });

      test('a shared stylesheet rule stays, and only the chosen layer stops', () {
        final out = SvgAnimationEdit.removeAll(dots, only: const [firstRect]);
        expect(out, contains('.s{animation:spin 3s linear infinite}'));
        expect(SvgAnimationEdit.animationIn(out, only: const [firstRect]).animated, isFalse);
        expect(
          SvgAnimationEdit.animationIn(
            out,
            only: const [
              ElementPath([4]),
            ],
          ).animated,
          isTrue,
        );
      });

      test('what is animated and for how long is read for the chosen layers', () {
        expect(
          SvgAnimationEdit.animationIn(dots, only: const [first]).cycle,
          const Duration(milliseconds: 700),
        );
        expect(
          SvgAnimationEdit.animationIn(dots, only: const [firstRect]).cycle,
          const Duration(seconds: 3),
        );
        expect(
          SvgAnimationEdit.animationIn(dots, only: const [group]).cycle,
          const Duration(seconds: 4),
        );
        expect(SvgAnimationEdit.animationIn(dots).cycle, const Duration(seconds: 4), reason: 'all');
        const still = '<svg xmlns="http://www.w3.org/2000/svg"><rect/></svg>';
        expect(
          SvgAnimationEdit.animationIn(
            still,
            only: const [
              ElementPath([0]),
            ],
          ).animated,
          isFalse,
        );
      });

      test('a preset that replaces leaves it as the only animation of the layer', () {
        final spun = SvgAnimationEdit.addPreset(
          dots,
          first,
          SvgAnimationPreset.spin,
          replace: true,
        );
        expect(spun.selection, first);
        expect(spun.svg, isNot(contains('0.7s')), reason: 'its own pulse is gone');
        expect(spun.svg, contains('1.1s'), reason: 'the other circle is not touched');
        final pulsed = SvgAnimationEdit.addPreset(
          spun.svg,
          spun.selection!,
          SvgAnimationPreset.pulse,
          replace: true,
        );
        expect(RegExp('<g[^>]*data-sm-anim=').allMatches(pulsed.svg), hasLength(1));
        expect(SvgAnimationEdit.presetAt(pulsed.svg, first), SvgAnimationPreset.pulse);
        final ruled = SvgAnimationEdit.addPreset(
          dots,
          firstRect,
          SvgAnimationPreset.fade,
          replace: true,
        );
        expect(
          SvgAnimationEdit.animationIn(ruled.svg, only: const [firstRect]).cycle,
          const Duration(seconds: 2),
          reason: 'the shared spin is off, only the fade plays',
        );
      });

      test('removing everything also takes the presets off', () {
        final spun = SvgAnimationEdit.addPreset(dots, first, SvgAnimationPreset.spin);
        final still = SvgAnimationEdit.removeAll(spun.svg);
        expect(RegExp('<g[^>]*data-sm-anim=').allMatches(still), isEmpty);
        expect(SvgAnimationEdit.animationIn(still).animated, isFalse);
      });
    });

    test('changes speed of SMIL and CSS animation', () {
      final faster = SvgAnimationEdit.changeSpeed(animated, 2);
      expect(faster, contains('dur="2s"'));
      expect(faster, contains('begin="0.5s;x.end"'));
      expect(faster, contains('animation: spin 1s linear infinite'));
      expect(faster, contains('animation-delay: 250ms'));
      expect(faster, contains('animation: pulse 0.75s'));
      expect(SvgMetadata.parse(faster).cycleDuration, const Duration(seconds: 2));
    });

    test('changes the speed of only the chosen elements', () {
      const doc =
          '<svg><style>.a{animation: spin 2s linear infinite}</style>'
          '<rect class="a"/><rect class="a"/>'
          '<circle style="animation: pulse 1.5s"/></svg>';
      final out = SvgAnimationEdit.changeSpeed(
        doc,
        2,
        only: [
          const ElementPath([1]),
        ],
      );
      // Shared rule untouched; only the first rect gets its own faster time.
      expect(out, contains('.a{animation: spin 2s linear infinite}'));
      expect(out, contains('class="a" style="animation:spin 1s linear infinite"'));
      expect(out, contains('<circle style="animation: pulse 1.5s"/>'));
      final inline = SvgAnimationEdit.changeSpeed(
        doc,
        2,
        only: [
          const ElementPath([3]),
        ],
      );
      expect(inline, contains('animation: pulse 0.75s'));
      expect(inline, isNot(contains('spin 1s')));
    });

    test('adding motions never shifts the paths of the other layers', () {
      const doc = '<svg><style>.a{fill:red}</style><rect/><circle/><path/></svg>';
      var out = doc;
      for (final i in [3, 2, 1]) {
        out = SvgAnimationEdit.addPreset(out, ElementPath([i]), SvgAnimationPreset.pulse).svg;
      }
      for (final i in [1, 2, 3]) {
        expect(SvgAnimationEdit.presetAt(out, ElementPath([i])), SvgAnimationPreset.pulse);
      }
    });

    test('removes every animation', () {
      final still = SvgAnimationEdit.removeAll(
        animated.replaceFirst('</style>', '@keyframes spin{to{transform:rotate(1turn)}}</style>'),
      );
      expect(SvgMetadata.parse(still).isAnimated, isFalse);
      expect(still, isNot(contains('keyframes')));
      expect(still, isNot(contains('<animate')));
    });

    test('adds, replaces and removes presets through a wrapper', () {
      final spun = SvgAnimationEdit.addPreset(
        base,
        const ElementPath([1]),
        SvgAnimationPreset.spin,
        seconds: 3,
      );
      expect(spun.svg, contains('animation:sm-spin 3s linear infinite'));
      expect(spun.svg, contains('@keyframes sm-spin'));
      expect(SvgAnimationEdit.presetAt(spun.svg, spun.selection!), SvgAnimationPreset.spin);
      expect(SvgMetadata.parse(spun.svg).isAnimated, isTrue);

      final pulsed = SvgAnimationEdit.addPreset(
        spun.svg,
        spun.selection!,
        SvgAnimationPreset.pulse,
      );
      expect(
        RegExp('data-sm-anim="').allMatches(pulsed.svg).length,
        2,
        reason: 'one keyframes style + one wrapper',
      );
      expect(SvgAnimationEdit.presetAt(pulsed.svg, pulsed.selection!), SvgAnimationPreset.pulse);

      final removed = SvgAnimationEdit.removePreset(pulsed.svg, pulsed.selection!);
      expect(removed.svg, isNot(contains('animation:sm-')));
      expect(SvgLayers.list(removed.svg).first.id, 'bg');
    });

    test('intensity is kept per layer and read back, and the keyframes use it', () {
      final soft = SvgAnimationEdit.addPreset(
        base,
        const ElementPath([1]),
        SvgAnimationPreset.sway,
        intensity: 0.5,
      );
      expect(soft.svg, contains('--sm-i:0.5'));
      expect(SvgAnimationEdit.intensityAt(soft.svg, soft.selection!), 0.5);
      // Every preset reads the strength, with 1 when it is missing.
      expect(soft.svg, contains('var(--sm-i,1)'));
      expect(RegExp(r'var\(--sm-i,1\)').allMatches(soft.svg).length, greaterThanOrEqualTo(4));

      // Another layer keeps its own; changing one does not touch the other.
      // (The keyframes style went in first, so the group is the 4th child.)
      final second = SvgAnimationEdit.addPreset(
        soft.svg,
        const ElementPath([3]),
        SvgAnimationPreset.pulse,
        intensity: 2,
      );
      expect(SvgAnimationEdit.intensityAt(second.svg, second.selection!), 2);
      expect(SvgAnimationEdit.intensityAt(second.svg, soft.selection!), 0.5);

      // Without a preset, or with an old wrapper that has no value: 1.
      expect(SvgAnimationEdit.intensityAt(base, const ElementPath([1])), 1);
      final plain = SvgAnimationEdit.addPreset(
        base,
        const ElementPath([1]),
        SvgAnimationPreset.fade,
      );
      expect(SvgAnimationEdit.intensityAt(plain.svg, plain.selection!), 1);
      final old = plain.svg.replaceAll('--sm-i:1;', '');
      expect(SvgAnimationEdit.intensityAt(old, plain.selection!), 1);
    });

    test('changing the speed does not scale the intensity', () {
      final pulsed = SvgAnimationEdit.addPreset(
        base,
        const ElementPath([1]),
        SvgAnimationPreset.pulse,
        seconds: 2,
        intensity: 1.5,
      );
      final faster = SvgAnimationEdit.changeSpeed(pulsed.svg, 2);
      expect(faster, contains('animation:sm-pulse 1s'));
      expect(SvgAnimationEdit.intensityAt(faster, pulsed.selection!), 1.5);
    });

    test('keyframes come back after removing all animation', () {
      final spun = SvgAnimationEdit.addPreset(
        base,
        const ElementPath([1]),
        SvgAnimationPreset.spin,
      );
      final still = SvgAnimationEdit.removeAll(spun.svg);
      final path = SvgLayers.list(still).first.path;
      final again = SvgAnimationEdit.addPreset(still, path, SvgAnimationPreset.fade);
      expect(again.svg, contains('@keyframes sm-fade'));
    });
  });

  group('SvgDocumentEdit window', () {
    const sized =
        '<svg xmlns="http://www.w3.org/2000/svg" width="800" height="600" viewBox="0 0 800 600">'
        '<rect x="100" y="50" width="200" height="100"/></svg>';

    test('crops the viewBox and keeps one unit the same size on screen', () {
      final cropped = SvgDocumentEdit.setViewBox(
        sized,
        minX: 100,
        minY: 50,
        width: 400,
        height: 300,
      );
      expect(cropped, contains('viewBox="100 50 400 300"'));
      expect(cropped, contains('width="400"'));
      expect(cropped, contains('height="300"'));
      final meta = SvgMetadata.parse(cropped);
      expect(meta.canvas.minX, 100);
      expect(meta.canvas.width, 400);
    });

    test('works without width/height and rejects empty windows', () {
      const bare = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"/>';
      final cropped = SvgDocumentEdit.setViewBox(bare, minX: 1, minY: 2, width: 5, height: 6);
      expect(cropped, contains('viewBox="1 2 5 6"'));
      expect(cropped, isNot(contains('width=')));
      expect(SvgDocumentEdit.setViewBox(bare, minX: 0, minY: 0, width: 0, height: 5), bare);
    });

    test('uses width/height as the old window when there is no viewBox', () {
      const noBox = '<svg xmlns="http://www.w3.org/2000/svg" width="200" height="100"/>';
      final cropped = SvgDocumentEdit.setViewBox(noBox, minX: 0, minY: 0, width: 100, height: 100);
      expect(cropped, contains('width="100"'));
      expect(cropped, contains('height="100"'));
    });

    test('fits the window to a content box with a margin', () {
      final fitted = SvgDocumentEdit.fitWindow(
        sized,
        x: 100,
        y: 50,
        width: 200,
        height: 100,
        margin: 0.1,
      );
      // 10 % of the larger side (200) = 20 on every side.
      expect(fitted, contains('viewBox="80 30 240 140"'));
    });
  });

  group('SvgInsertEdit', () {
    test('inserts centered shapes on top and selects them', () {
      for (final kind in SvgShapeKind.values) {
        final result = SvgInsertEdit.insert(base, kind, color: '#FF00AA');
        expect(validateSvg(result.svg).isValid, isTrue, reason: kind.name);
        expect(SvgLayers.list(result.svg).last.path, result.selection, reason: kind.name);
        expect(SvgColors.palette(result.svg), contains('#FF00AA'), reason: kind.name);
      }
      final circle = SvgInsertEdit.insert(
        base,
        SvgShapeKind.circle,
        color: '#FFFFFF',
        size: .5,
        filled: true,
        strokeWidth: 0,
      );
      expect(circle.svg, contains('<circle cx="50" cy="25" r="12.5" fill="#FFFFFF"'));
      // Marked, so the Insert tab only resizes what it added itself.
      expect(SvgInsertEdit.isInserted(circle.svg, circle.selection!), isTrue);
      expect(SvgInsertEdit.isInserted(circle.svg, const ElementPath([1])), isFalse);
      // Hollow by default: an outline, no fill.
      final hollow = SvgInsertEdit.insert(base, SvgShapeKind.rectangle, color: '#112233');
      expect(hollow.svg, contains('fill="none"'));
      expect(hollow.svg, contains('stroke="#112233"'));
      final ring = SvgInsertEdit.insert(
        base,
        SvgShapeKind.ellipse,
        color: '#112233',
        strokeWidth: 3,
      );
      expect(ring.svg, contains('stroke-width="3"'));
      // A filled shape can have a fill color of its own, apart from the outline.
      final both = SvgInsertEdit.insert(
        base,
        SvgShapeKind.rectangle,
        color: '#112233',
        fillColor: '#AABBCC',
        filled: true,
        strokeWidth: 2,
      );
      expect(both.svg, contains('fill="#AABBCC"'));
      expect(both.svg, contains('stroke="#112233"'));
      final text = SvgInsertEdit.insert(base, SvgShapeKind.text, color: '#FFFFFF', text: 'Oi');
      expect(text.svg, contains('>Oi</text>'));
    });
  });
}
