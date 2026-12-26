import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svg_motion_gallery/src/app_scope.dart';

import 'support/editor.dart';

void main() {
  testWidgets('wrapping lines in the code tab is not an unapplied edit', (tester) async {
    await openDemoInEditor(tester, 'wave.svg');
    await tapTab(tester, 'Código');

    String squash(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();
    String text() => tester.widget<TextField>(find.byKey(const Key('code-field'))).controller!.text;
    final before = squash(text());
    await tester.tap(find.text('Quebrar linhas'));
    await tester.pumpAndSettle();
    expect(squash(text()), before, reason: 'only whitespace changes');
    expect(tester.widget<FilledButton>(find.byKey(const Key('apply-code'))).onPressed, isNull);
    await tester.tap(find.text('Quebrar linhas'));
    await tester.pumpAndSettle();
    expect(squash(text()), before);
  });

  testWidgets('code tab: an #AARRGGBB color is flagged and can be converted', (tester) async {
    await openDemoInEditor(tester, 'wave.svg');
    await tapTab(tester, 'Código');

    final field = find.byKey(const Key('code-field'));
    String text() => tester.widget<TextField>(field).controller!.text;
    await tester.enterText(
      field,
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10">'
      '<rect width="4" height="4" fill="#FFFF0000"/></svg>',
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.byKey(const Key('code-hint')), findsOneWidget);
    expect(find.textContaining('0% opaca'), findsOneWidget);

    await tester.tap(find.byKey(const Key('code-convert-argb')));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(text(), contains('fill="#FF0000FF"'));
    expect(find.byKey(const Key('code-hint')), findsNothing);
  });

  testWidgets('code tab: with wrapping on, an applied edit is no longer pending and saves', (
    tester,
  ) async {
    await openDemoInEditor(tester, 'sun-moon.svg');
    await tapTab(tester, 'Código');
    await tester.tap(find.text('Quebrar linhas'));
    await tester.pumpAndSettle();

    final field = find.byKey(const Key('code-field'));
    final text = tester.widget<TextField>(field).controller!.text;
    await tester.enterText(field, text.replaceFirst('#0B1533', '#112233'));
    await tester.pump(const Duration(seconds: 1));
    FilledButton apply() => tester.widget<FilledButton>(find.byKey(const Key('apply-code')));
    expect(apply().onPressed, isNotNull, reason: 'typed, not applied yet');

    await tester.tap(find.byKey(const Key('apply-code')));
    await tester.pump(const Duration(seconds: 1));
    expect(apply().onPressed, isNull, reason: 'applied: nothing pending any more');

    await tester.tap(find.byKey(const Key('save')));
    await tester.pumpAndSettle();
    expect(find.text('Alterações salvas'), findsOneWidget);
  });

  testWidgets('code: the magnifier opens a search that finds and steps through matches', (
    tester,
  ) async {
    await openDemoInEditor(tester, 'sun-moon.svg');
    await tapTab(tester, 'Código');

    expect(find.byKey(const Key('code-search-field')), findsNothing);
    await tester.tap(find.byKey(const Key('code-search')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('code-search-field')), findsOneWidget);

    // Letter case does not matter, and every match is counted.
    await tester.enterText(find.byKey(const Key('code-search-field')), 'CIRCLE');
    await tester.pumpAndSettle();
    final code = tester.widget<TextField>(find.byKey(const Key('code-field'))).controller!.text;
    final total = RegExp('circle').allMatches(code).length;
    expect(total, greaterThan(1));
    final count = find.byKey(const Key('code-search-count'));
    expect(tester.widget<Text>(count).data, '1/$total');

    await tester.tap(find.byKey(const Key('code-search-next')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(count).data, '2/$total');
    await tester.tap(find.byKey(const Key('code-search-previous')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(count).data, '1/$total');
    await tester.tap(find.byKey(const Key('code-search-previous')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(count).data, '$total/$total', reason: 'goes around');

    await tester.enterText(find.byKey(const Key('code-search-field')), 'zzzz-not-there');
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(count).data, '0');

    await tester.tap(find.byKey(const Key('code-search-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('code-search-field')), findsNothing);
  });

  testWidgets('code: a broken SVG shows a red message, a wrong value an amber hint', (
    tester,
  ) async {
    await openDemoInEditor(tester, 'sun-moon.svg');
    await tapTab(tester, 'Código');

    final field = find.byKey(const Key('code-field'));
    const open = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10">';
    Future<void> type(String text) async {
      await tester.enterText(field, text);
      // The check waits for typing to pause.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 600));
    }

    expect(find.byKey(const Key('code-error')), findsNothing);
    expect(find.byKey(const Key('code-hint')), findsNothing);

    // Valid XML with a color that is not one: a hint, not an error.
    await type('$open\n<circle r="4" fill="#FFC----@83D"/>\n</svg>');
    expect(find.byKey(const Key('code-hint')), findsOneWidget);
    expect(find.byKey(const Key('code-error')), findsNothing);
    expect(find.textContaining('Valor inválido'), findsOneWidget);
    expect(find.textContaining('#FFC----@83D'), findsWidgets);
    expect(find.textContaining('linha 2'), findsOneWidget);

    // Broken XML: a red error that names the line.
    await type('$open\n<rect width="1" height=">\n</svg>');
    expect(find.byKey(const Key('code-error')), findsOneWidget);
    expect(find.byKey(const Key('code-hint')), findsNothing);
    expect(find.textContaining('XML malformado'), findsOneWidget);

    // The button jumps to the problem without breaking anything.
    await tester.tap(find.byKey(const Key('code-problem-go')));
    await tester.pumpAndSettle();

    // Fixed: both go away.
    await type('$open\n<circle r="4" fill="#FFC83D"/>\n</svg>');
    expect(find.byKey(const Key('code-error')), findsNothing);
    expect(find.byKey(const Key('code-hint')), findsNothing);
  });

  /// Opens wave.svg in the editor on the Code tab.
  Future<AppServices> openCodeTab(WidgetTester tester) async {
    final services = await openDemoInEditor(tester, 'wave.svg');
    await tapTab(tester, 'Código');
    return services;
  }

  const rectOnly =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><rect width="5" height="5"/></svg>';

  /// Types [text] in the code field and lets the editor hear about it.
  Future<void> typeCode(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(const Key('code-field')), text);
    await tester.pump(const Duration(milliseconds: 700)); // the check runs
    await tester.pump(); // the editor hears, Save rebuilds
  }

  testWidgets('code: typed text waits with a dot and is applied when leaving the tab', (
    tester,
  ) async {
    await openCodeTab(tester);
    expect(find.byKey(const Key('code-pending-dot')), findsNothing);

    await typeCode(tester, rectOnly);
    // Valid, but not applied by itself: the dot stays, however long it waits.
    expect(find.byKey(const Key('code-pending-dot')), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.byKey(const Key('code-pending-dot')), findsOneWidget);
    expect(find.text('Aplicado'), findsNothing);

    // Leaving the tab applies it.
    await tapTab(tester, 'Camadas');
    expect(find.text('Retângulo'), findsWidgets, reason: 'the typed rectangle is a layer now');
    await tapTab(tester, 'Código');
    expect(find.byKey(const Key('code-pending-dot')), findsNothing);
  });

  testWidgets('code: Save applies valid typed code and saves it', (tester) async {
    final services = await openCodeTab(tester);
    final wave = services.library.documents.firstWhere((d) => d.name == 'wave.svg');

    await typeCode(tester, rectOnly);
    FilledButton save() => tester.widget<FilledButton>(find.byKey(const Key('save')));
    expect(save().onPressed, isNotNull, reason: 'typed code that works can be saved');
    await tester.tap(find.byKey(const Key('save')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Alterações salvas'), findsOneWidget);
    expect(services.library.contentOf(services.library.byId(wave.id)!), contains('<rect'));
  });

  testWidgets('code: an error hides "SVG válido", is never applied, and Save explains', (
    tester,
  ) async {
    final services = await openCodeTab(tester);
    final wave = services.library.documents.firstWhere((d) => d.name == 'wave.svg');

    await typeCode(tester, rectOnly);
    await tester.tap(find.byKey(const Key('save')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('SVG válido'), findsOneWidget, reason: 'shown after a save');

    await typeCode(tester, '<svg><g></svg>');
    expect(find.byKey(const Key('code-error')), findsOneWidget);
    expect(find.text('SVG válido'), findsNothing, reason: 'not while there is an error');

    await tester.tap(find.byKey(const Key('save')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('Não dá para salvar'), findsOneWidget);
    expect(
      services.library.contentOf(services.library.byId(wave.id)!),
      isNot(contains('<g>')),
      reason: 'broken code is never written',
    );
  });

  testWidgets('code: leaving the editor with typed code that was not applied asks first', (
    tester,
  ) async {
    await openCodeTab(tester);
    await typeCode(tester, rectOnly);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Alterações não salvas'), findsOneWidget);
  });
}
