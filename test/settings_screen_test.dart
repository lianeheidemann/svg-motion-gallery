import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app.dart';

void main() {
  testWidgets('settings change playback and appearance', (tester) async {
    final services = await testServices(tester);
    await pumpApp(tester, services);

    await tester.tap(find.byTooltip('Configurações'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Repetir animação'));
    await tester.pumpAndSettle();
    expect(services.settings.value.loop, isFalse);

    // Repeating needs autoplay: switching it off turns repeat off and locks it.
    await tester.tap(find.text('Repetir animação'));
    await tester.pumpAndSettle();
    expect(services.settings.value.loop, isTrue);
    await tester.tap(find.text('Reprodução automática'));
    await tester.pumpAndSettle();
    expect(services.settings.value.loop, isFalse);
    await tester.tap(find.text('Repetir animação'));
    await tester.pumpAndSettle();
    expect(services.settings.value.loop, isFalse, reason: 'disabled while autoplay is off');
    await tester.tap(find.text('Reprodução automática'));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Rosa'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('Aparência'))).colorScheme.primary,
      const Color(0xFFFF4D8D),
    );
  });

  testWidgets('leaving while the samples are restored is quiet, and they are back', (tester) async {
    final services = await testServices(tester);
    await services.library.deleteMany(services.library.documents);
    await pumpApp(tester, services);
    await tester.tap(find.byTooltip('Configurações'));
    await tester.pumpAndSettle();
    final restore = find.byKey(const Key('restore-demos'));
    await tester.scrollUntilVisible(restore, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(restore);
    await tester.pump();
    await tester.tap(find.byType(BackButton));
    // The samples are read from the real asset files.
    for (var i = 0; i < 100 && services.library.documents.isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(services.library.documents, hasLength(bundledDemos().length));
    expect(find.text('Exemplos adicionados à galeria'), findsOneWidget);
  });
}
