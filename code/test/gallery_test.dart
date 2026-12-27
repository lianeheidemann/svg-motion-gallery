import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svg_motion_gallery/src/data/app_settings.dart';

import 'support/app.dart';

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(Scaffold).first)).brightness;

void main() {
  testWidgets('home shows the demos with the theme and language buttons', (tester) async {
    // The default size, where the name of the app has room.
    final services = await testServices(tester, settings: const AppSettings());
    await pumpApp(tester, services);

    expect(find.text('butterfly.svg'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing, reason: 'nothing to import');
    expect(_brightness(tester), Brightness.dark);

    expect(find.byTooltip('Mudar para o modo claro'), findsOneWidget);
    await tester.tap(find.byKey(const Key('theme-toggle')));
    await tester.pumpAndSettle();
    expect(_brightness(tester), Brightness.light);
    expect(services.settings.value.darkMode, isFalse);
    expect(find.byTooltip('Mudar para o modo escuro'), findsOneWidget);
    expect(find.byIcon(Icons.dark_mode_rounded), findsOneWidget);

    await tester.tap(find.byKey(const Key('language-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('All'), findsOneWidget);
    expect(find.text('View and edit'), findsOneWidget);

    await tester.tap(find.byKey(const Key('language-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Todos'), findsOneWidget);
  });

  testWidgets('filters favorites and adaptive SVGs', (tester) async {
    final services = await testServices(tester);
    await pumpApp(tester, services);

    await tester.tap(find.byTooltip('Adicionar aos favoritos').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Favoritos'));
    await tester.pumpAndSettle();
    expect(find.text('butterfly.svg'), findsOneWidget);
    expect(find.text('wave.svg'), findsNothing);

    final adaptiveChip = find.ancestor(
      of: find.text('Claro/Escuro', skipOffstage: false),
      matching: find.byType(ChoiceChip, skipOffstage: false),
    );
    await tester.ensureVisible(adaptiveChip);
    await tester.pumpAndSettle();
    await tester.tap(adaptiveChip);
    await tester.pumpAndSettle();
    expect(services.library.visible.map((d) => d.name), ['butterfly.svg', 'sun-moon.svg']);
  });

  testWidgets('adaptive cards show only the contrast icon, without the label', (tester) async {
    await pumpApp(tester, await testServices(tester));

    expect(find.byIcon(Icons.contrast_rounded), findsNWidgets(2));
    expect(find.byTooltip('Claro/Escuro'), findsNWidgets(2), reason: 'kept as tooltip');
    expect(
      find.text('Claro/Escuro', skipOffstage: false),
      findsOneWidget,
      reason: 'the text remains only on the filter chip',
    );
  });

  testWidgets('pause-all stops the gallery for now without touching the settings', (tester) async {
    final services = await testServices(tester);
    await pumpApp(tester, services);

    expect(find.byTooltip('Pausar animações'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pause-all')));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Retomar animações'), findsOneWidget);
    expect(services.settings.value.autoplay, isTrue, reason: 'the setting stays as it was');

    await tester.tap(find.byKey(const Key('pause-all')));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Pausar animações'), findsOneWidget);
  });
}
