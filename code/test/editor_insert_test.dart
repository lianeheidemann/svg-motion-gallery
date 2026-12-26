import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app.dart';
import 'support/editor.dart';

void main() {
  testWidgets(
    'insert: only shapes added there are resized; a new stretched one keeps its outline',
    (tester) async {
      final services = await testServices(tester);
      await pumpApp(tester, services);
      await openInEditor(tester, 'wave.svg');

      // A layer of the file selected in Layers is not resized from Insert.
      await tester.tap(find.text('Retângulo').first);
      await tester.pumpAndSettle();
      await tapTab(tester, 'Inserir');
      // The bars are greyed out: nothing of this tab is selected.
      Slider bar(String key) => tester.widget<Slider>(
        find.descendant(of: find.byKey(Key(key)), matching: find.byType(Slider)),
      );
      expect(bar('selected-size').onChanged, isNull);
      expect(bar('selected-width').onChanged, isNull);

      await tester.ensureVisible(find.byKey(const Key('insert-rectangle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('insert-rectangle')));
      await tester.pumpAndSettle();
      expect(bar('selected-size').onChanged, isNotNull, reason: 'its own shape');

      // A shape stretched keeps the outline's thickness.
      await tester.ensureVisible(find.byKey(const Key('selected-width')));
      await tester.pumpAndSettle();
      await tester.drag(
        find.descendant(of: find.byKey(const Key('selected-width')), matching: find.byType(Slider)),
        const Offset(80, 0),
      );
      await tester.pumpAndSettle();
      await tapTab(tester, 'Código');
      final code = tester.widget<TextField>(find.byKey(const Key('code-field'))).controller!.text;
      expect(code, contains('data-sm-ins'));
      expect(code, isNot(contains('data-sm-edit="element"')), reason: 'no scaling wrapper');
    },
  );

  testWidgets('insert: a color picked in the row repaints the selected shape', (tester) async {
    await openDemoInEditor(tester, 'wave.svg');

    await tapTab(tester, 'Inserir');
    await tester.ensureVisible(find.byKey(const Key('insert-rectangle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('insert-rectangle')));
    await tester.pumpAndSettle();

    // The second swatch is purple (#A04BFF); the shape is hollow, so its
    // outline changes.
    final swatch = find.descendant(
      of: find.byKey(const Key('insert-colors')),
      matching: find.byType(ColorDot),
    );
    await tester.ensureVisible(swatch.at(1));
    await tester.pumpAndSettle();
    await tester.tap(swatch.at(1));
    await tester.pumpAndSettle();

    await tapTab(tester, 'Código');
    final code = tester.widget<TextField>(find.byKey(const Key('code-field'))).controller!.text;
    expect(code, contains('stroke="#A04BFF"'));
    expect(code, contains('fill="none"'), reason: 'still hollow');
  });

  testWidgets('text: width and height bars stretch the text, without an outline bar', (
    tester,
  ) async {
    await openDemoInEditor(tester, 'wave.svg');
    await tapTab(tester, 'Texto');

    // Before the text is added, the bars are there but greyed out.
    for (final key in ['selected-width', 'selected-height']) {
      final bar = find.descendant(of: find.byKey(Key(key)), matching: find.byType(Slider));
      expect(tester.widget<Slider>(bar).onChanged, isNull);
    }
    expect(find.text('Contorno'), findsNothing, reason: 'text has no outline');

    await tester.ensureVisible(find.byKey(const Key('insert-shape')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('insert-shape')));
    await tester.pumpAndSettle();

    final width = find.byKey(const Key('selected-width'));
    final height = find.byKey(const Key('selected-height'));
    await tester.ensureVisible(width);
    await tester.pumpAndSettle();
    expect(find.descendant(of: width, matching: find.text('Largura')), findsOneWidget);
    expect(find.descendant(of: height, matching: find.text('Altura')), findsOneWidget);
    expect(find.text('Contorno'), findsNothing);

    // Each bar stretches on its own axis.
    await tester.drag(
      find.descendant(of: width, matching: find.byType(Slider)),
      const Offset(80, 0),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(height);
    await tester.pumpAndSettle();
    await tester.drag(
      find.descendant(of: height, matching: find.byType(Slider)),
      const Offset(-60, 0),
    );
    await tester.pumpAndSettle();
    await tapTab(tester, 'Código');
    final code = tester.widget<TextField>(find.byKey(const Key('code-field'))).controller!.text;
    final scale = RegExp(r'scale\(([-\d.]+) ([-\d.]+)\)').firstMatch(code);
    expect(scale, isNotNull, reason: 'width and height give the text two different scales');
    expect(double.parse(scale!.group(1)!), greaterThan(double.parse(scale.group(2)!)));
  });

  testWidgets('insert: width and height stretch the selected shape', (tester) async {
    await openDemoInEditor(tester, 'wave.svg');

    await tapTab(tester, 'Inserir');
    await tester.ensureVisible(find.byKey(const Key('insert-circle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('insert-circle')));
    await tester.pumpAndSettle();

    final width = find.byKey(const Key('selected-width'));
    final height = find.byKey(const Key('selected-height'));
    await tester.ensureVisible(width);
    await tester.pumpAndSettle();
    expect(find.descendant(of: width, matching: find.text('Largura')), findsOneWidget);
    expect(find.descendant(of: height, matching: find.text('Altura')), findsOneWidget);

    await tester.drag(
      find.descendant(of: width, matching: find.byType(Slider)),
      const Offset(60, 0),
    );
    await tester.pumpAndSettle();
    await tapTab(tester, 'Código');
    final code = tester.widget<TextField>(find.byKey(const Key('code-field'))).controller!.text;
    // The shape itself got wider (no scaling wrapper), so its outline keeps its width.
    expect(code, contains('data-sm-w='));
    expect(code, isNot(contains('data-sm-edit="element"')));
  });
}
