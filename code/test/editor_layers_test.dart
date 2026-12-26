import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app.dart';
import 'support/editor.dart';

void main() {
  testWidgets('layers: arrow folds a folder, double tap renames, header folds all', (tester) async {
    final services = await testServices(tester);
    await pumpApp(tester, services);

    await openInEditor(tester, 'sun-moon.svg');

    expect(find.text('Selecionado: Todas'), findsOneWidget);

    // Same-named siblings are numbered, nested like the tree.
    expect(find.textContaining(RegExp(r'^Grupo \d')), findsWidgets);

    // The arrow on a folder hides what is inside, and opens it again.
    final circles = find.textContaining('Círculo');
    final before = circles.evaluate().length;
    expect(before, greaterThan(0));
    final fold = find.byTooltip('Dobrar pasta').first;
    await tester.ensureVisible(fold);
    await tester.pumpAndSettle();
    await tester.tap(fold);
    await tester.pumpAndSettle();
    expect(circles.evaluate().length, lessThan(before), reason: 'the folder hides its layers');
    await tester.tap(find.byTooltip('Abrir pasta').first);
    await tester.pumpAndSettle();
    expect(circles.evaluate().length, before, reason: 'the arrow opens it again');

    // Two taps on a layer ask for a new name.
    final rect = find.text('Retângulo').first;
    await tester.ensureVisible(rect);
    await tester.pumpAndSettle();
    await tester.tap(rect);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(rect);
    await tester.pumpAndSettle();
    expect(find.text('Renomear camada'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Fundo da lua');
    await tester.tap(find.text('Renomear'));
    await tester.pumpAndSettle();
    expect(find.text('Fundo da lua'), findsWidgets);
    expect(find.text('Selecionado: Fundo da lua'), findsOneWidget);

    // Two taps on the "N camadas" header fold every folder, and again open them.
    final header = find.textContaining(RegExp(r'^\d+ camadas$'));
    await tester.ensureVisible(header);
    await tester.pumpAndSettle();
    Future<void> twoTaps() async {
      await tester.tap(header);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(header);
      await tester.pumpAndSettle();
    }

    final shown = circles.evaluate().length;
    await twoTaps();
    expect(find.byTooltip('Dobrar pasta'), findsNothing, reason: 'every folder is folded');
    expect(circles.evaluate().length, lessThan(shown));
    await twoTaps();
    expect(find.byTooltip('Abrir pasta'), findsNothing, reason: 'every folder is open');
    expect(circles.evaluate().length, shown);
  });

  testWidgets('layers: the corner box ticks several layers, even from different folders', (
    tester,
  ) async {
    await openDemoInEditor(tester, 'sun-moon.svg');

    final box = find.byKey(const Key('multi-select'));
    await tester.ensureVisible(box);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(box).value, isFalse);
    await tester.tap(box);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(box).value, isTrue);
    expect(find.text('Toque nas camadas para selecioná-las'), findsOneWidget);

    // Tapping a layer ticks it; tapping another one keeps the first ticked.
    for (final name in ['Retângulo', 'Círculo']) {
      final row = find.textContaining(name).first;
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
    }
    expect(find.text('2 camadas selecionadas'), findsWidgets);

    // Unticking the corner box goes back to a single selection.
    await tester.ensureVisible(box);
    await tester.pumpAndSettle();
    await tester.tap(box);
    await tester.pumpAndSettle();
    expect(find.text('2 camadas selecionadas'), findsNothing);
  });
}
