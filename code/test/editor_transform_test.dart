import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/editor.dart';

void main() {
  testWidgets('transform: the lock decides between Scale and Width/Height', (tester) async {
    await openDemoInEditor(tester, 'wave.svg');
    await tapTab(tester, 'Transformar');

    Slider bar(int i) => tester.widget<Slider>(find.byType(Slider).at(i));
    // Locked (default): Scale is the one that moves; Width and Height are grey.
    expect(bar(2).onChanged, isNotNull);
    expect(bar(3).onChanged, isNull);
    expect(bar(4).onChanged, isNull);

    await tester.tap(find.byKey(const Key('keep-proportion')));
    await tester.pumpAndSettle();
    expect(bar(2).onChanged, isNull, reason: 'unlocked: Scale is grey');
    expect(bar(3).onChanged, isNotNull);
    expect(bar(4).onChanged, isNotNull);

    final heightBefore = bar(4).value;
    await tester.drag(find.byType(Slider).at(3), const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(bar(3).value, greaterThan(100));
    expect(bar(4).value, closeTo(heightBefore, 0.5), reason: 'only the width moves');

    await tester.tap(find.byKey(const Key('keep-proportion')));
    await tester.pumpAndSettle();
    expect(bar(2).onChanged, isNotNull, reason: 'locked again');
    expect(bar(3).onChanged, isNull);
  });

  testWidgets('transform: width and height can be changed on their own', (tester) async {
    await openDemoInEditor(tester, 'wave.svg');

    await tapTab(tester, 'Transformar');
    // The pair for the selection (%) sits right after Escala.
    expect(find.text('Largura'), findsOneWidget);
    expect(find.text('Altura'), findsOneWidget);
    expect(find.text('Escala'), findsOneWidget);
    expect(find.text('Tamanho do documento'), findsNothing, reason: 'it has its own tab');

    FilledButton save() => tester.widget<FilledButton>(find.byKey(const Key('save')));
    expect(save().onPressed, isNull);
    await tester.tap(find.byKey(const Key('keep-proportion'))); // unlock Width/Height
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Slider).at(3), const Offset(60, 0)); // Largura (%)
    await tester.pumpAndSettle();
    expect(save().onPressed, isNotNull, reason: 'stretching the width is an edit');

    // The card is just "Transformar", and the document size has no tab.
    expect(find.text('Transformar'), findsWidgets);
    expect(find.byTooltip('Tamanho'), findsNothing);
  });
}
