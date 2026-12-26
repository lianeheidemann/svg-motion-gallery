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
}
