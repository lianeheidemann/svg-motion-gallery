import 'package:svg_core/svg_core.dart';
import 'package:test/test.dart';

void main() {
  group('SvgColorValue.normalize', () {
    test('knows every CSS color name', () {
      expect(SvgColorValue.normalize('peru'), '#CD853F');
      expect(SvgColorValue.normalize('AliceBlue'), '#F0F8FF');
      expect(SvgColorValue.named, hasLength(148));
      expect(SvgColorValue.normalize('none'), isNull);
    });

    test('reads hsl()', () {
      expect(SvgColorValue.normalize('hsl(0, 100%, 50%)'), '#FF0000');
      expect(SvgColorValue.normalize('hsl(120deg 100% 25%)'), '#008000');
      expect(SvgColorValue.normalize('hsla(210, 50%, 40%, .5)'), '#336699');
      expect(SvgColorValue.normalize('hsl(-120 100% 50%)'), '#0000FF');
      expect(SvgColorValue.normalize('hsl(var(--h) 1% 2%)'), isNull);
    });
  });

  test('the palette lists them, and replacing keeps the transparency', () {
    const svg = '<svg><rect fill="peru"/><rect fill="hsla(0, 100%, 50%, .5)"/></svg>';
    expect(SvgColors.palette(svg), ['#CD853F', '#FF0000']);
    expect(SvgColors.replace(svg, '#FF0000', '#00FF00'), contains('rgba(0, 255, 0, .5)'));
  });
}
