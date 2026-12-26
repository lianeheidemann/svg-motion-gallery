import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app.dart';
import 'support/editor.dart';

void main() {
  testWidgets('viewer offers light/dark variants only for adaptive SVGs', (tester) async {
    final services = await testServices(tester);
    await pumpApp(tester, services);

    await tester.tap(find.text('butterfly.svg'));
    await tester.pumpAndSettle();
    expect(find.text('Versão clara e escura'), findsOneWidget);
    // Light, dark and side by side are icons only; the name is the tooltip.
    expect(find.text('Lado a lado'), findsNothing);
    expect(find.text('Clara'), findsNothing);
    await tester.tap(find.byTooltip('Lado a lado'));
    await tester.pumpAndSettle();
    expect(find.text('Clara'), findsWidgets);
    expect(find.text('Escura'), findsWidgets);

    await tester.tap(find.byTooltip('Próximo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Próximo'));
    await tester.pumpAndSettle();
    expect(find.text('wave.svg'), findsWidgets);
    expect(find.text('Versão clara e escura'), findsNothing);

    await scrollToEditButton(tester);
    expect(find.text('Editar SVG'), findsOneWidget, reason: 'a single edit button');
  });

  testWidgets('the viewer has the light/dark toggle in its bar', (tester) async {
    final services = await testServices(tester);
    await pumpApp(tester, services);
    await tester.tap(find.text('wave.svg'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('theme-toggle')), findsOneWidget);
  });
}
