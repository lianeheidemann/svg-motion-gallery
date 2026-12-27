import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svg_motion_gallery/src/app_scope.dart';

import 'app.dart';

/// Scrolls to [finder], taps it and waits for the screen to settle.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, String key) => tapVisible(tester, find.byKey(Key(key)));

/// Taps an editor tab (icon-only tabs expose their label as tooltip).
Future<void> tapTab(WidgetTester tester, String label) =>
    tapVisible(tester, find.byTooltip(label, skipOffstage: false));

/// Scrolls the viewer until its "Edit SVG" button is built.
Future<void> scrollToEditButton(WidgetTester tester) => tester.scrollUntilVisible(
  find.byKey(const Key('edit-svg')),
  300,
  scrollable: find.byType(Scrollable).first,
);

/// From the gallery, opens the file called [name] in the viewer and then in
/// the editor.
Future<void> openInEditor(WidgetTester tester, String name) async {
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
  await scrollToEditButton(tester);
  await tester.tap(find.byKey(const Key('edit-svg')));
  await tester.pumpAndSettle();
}

/// Starts the app and opens one of the bundled demos in the editor.
Future<AppServices> openDemoInEditor(WidgetTester tester, String name) async {
  final services = await testServices(tester);
  await pumpApp(tester, services);
  await openInEditor(tester, name);
  return services;
}

/// Starts the app with [svg] in the gallery as [name] and opens it in the
/// editor.
Future<AppServices> openSvgInEditor(WidgetTester tester, String svg, {required String name}) async {
  final services = await testServices(tester, files: [(name: name, content: svg)]);
  await pumpApp(tester, services);
  await openInEditor(tester, name);
  return services;
}

/// Taps a swatch of the ready-made palette by its hex code.
Future<void> pickPreset(WidgetTester tester, String hex) => tapVisible(
  tester,
  find.descendant(
    of: find.byKey(const Key('preset-palette')),
    matching: find.bySemanticsLabel(hex),
  ),
);

/// Taps Save and returns what the file called [name] has now. With [changed]
/// false the drawing may equal the saved one, when there is nothing to save.
Future<String> saveEditor(
  WidgetTester tester,
  AppServices services,
  String name, {
  bool changed = true,
}) async {
  await tester.tap(find.byKey(const Key('save')));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pumpAndSettle();
  if (changed) expect(find.text('Alterações salvas'), findsOneWidget);
  final document = services.library.documents.firstWhere((d) => d.name == name);
  return services.library.contentOf(document);
}
