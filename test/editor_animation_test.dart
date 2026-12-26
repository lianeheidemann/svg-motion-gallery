import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app.dart';
import 'support/editor.dart';

void main() {
  testWidgets('animation: only the duration is shown, and it follows the speed bar', (
    tester,
  ) async {
    await openDemoInEditor(tester, 'sun-moon.svg');
    await tapTab(tester, 'Animação');

    expect(find.textContaining('Sim ('), findsNothing, reason: 'no CSS / SMIL jargon');
    final duration = find.textContaining('Duração:');
    expect(duration, findsOneWidget);
    double seconds() => double.parse(
      tester.widget<Text>(duration).data!.replaceAll(RegExp(r'[^0-9,]'), '').replaceAll(',', '.'),
    );
    final before = seconds();

    // Faster: the cycle gets shorter while the bar is still moving.
    final bar = find.byType(Slider).first;
    final gesture = await tester.startGesture(tester.getCenter(bar));
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();
    expect(seconds(), lessThan(before));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(seconds(), lessThan(before), reason: 'and it stays after the speed is applied');
  });

  testWidgets('animation: with nothing selected a motion applies to all and the chip follows', (
    tester,
  ) async {
    await openDemoInEditor(tester, 'sun-moon.svg');
    await tapTab(tester, 'Animação');

    bool chosen(String label) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label, skipOffstage: false))
        .selected;
    Future<void> tap(String label) async {
      final chip = find.widgetWithText(ChoiceChip, label, skipOffstage: false);
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle(); // the scroll lands on the next frame
      await tester.tap(chip);
      await tester.pumpAndSettle();
    }

    await tap('Girar');
    expect(chosen('Girar'), isTrue);
    await tap('Pulsar');
    expect(chosen('Pulsar'), isTrue);
    expect(chosen('Girar'), isFalse);
    await tap('Nenhum');
    expect(chosen('Nenhum'), isTrue);
  });

  testWidgets('animation: a motion applies as soon as it is tapped and "None" removes it', (
    tester,
  ) async {
    await openDemoInEditor(tester, 'sun-moon.svg');

    // A layer that has no motion yet.
    await tester.tap(find.text('Retângulo').first);
    await tester.pumpAndSettle();
    await tapTab(tester, 'Animação');
    await tester.ensureVisible(find.byKey(const Key('preset-none')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('apply-preset')), findsNothing, reason: 'no apply button');
    ChoiceChip none() => tester.widget<ChoiceChip>(find.byKey(const Key('preset-none')));
    expect(none().selected, isTrue);

    await tester.tap(find.text('Girar'));
    await tester.pumpAndSettle();
    expect(none().selected, isFalse, reason: 'the layer now has a motion');
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Girar')).selected, isTrue);

    await tester.ensureVisible(find.byKey(const Key('preset-none')));
    await tester.tap(find.byKey(const Key('preset-none')));
    await tester.pumpAndSettle();
    expect(none().selected, isTrue, reason: '"None" took the motion off');
  });

  testWidgets('moving and animating in turns leaves one layer, its move and one motion', (
    tester,
  ) async {
    await openDemoInEditor(tester, 'sun-moon.svg');
    await tester.tap(find.text('Retângulo').first);
    await tester.pumpAndSettle();

    double positionX() => tester.widget<Slider>(find.byType(Slider).at(0)).value;
    Future<void> move() async {
      await tapTab(tester, 'Transformar');
      await tester.drag(find.byType(Slider).at(0), const Offset(30, 0));
      await tester.pumpAndSettle();
    }

    Future<void> animate(String preset) async {
      await tapTab(tester, 'Animação');
      await tester.ensureVisible(find.text(preset));
      await tester.pumpAndSettle();
      await tester.tap(find.text(preset));
      await tester.pumpAndSettle();
    }

    await move();
    final moved = positionX();
    expect(moved, isNot(0));
    await animate('Girar');
    await tapTab(tester, 'Transformar');
    expect(positionX(), moved, reason: 'the motion does not hide the move');
    await move();
    await animate('Pulsar');

    await tapTab(tester, 'Camadas');
    expect(find.text('Ajuste do editor'), findsNothing);
    expect(find.textContaining('Selecionado: Retângulo'), findsOneWidget);
    await tapTab(tester, 'Código');
    final code = tester.widget<TextField>(find.byKey(const Key('code-field'))).controller!.text;
    expect(RegExp('data-sm-edit="element"').allMatches(code), hasLength(1));
    expect(RegExp('<g[^>]*data-sm-anim=').allMatches(code), hasLength(1), reason: 'pulse only');
    expect(code, isNot(contains('sm-spin 2s')));
  });

  testWidgets('animation: the card and the effects work on what is selected', (tester) async {
    final services = await testServices(tester);
    await pumpApp(tester, services);
    await tester.ensureVisible(find.text('dots-up.svg'));
    await tester.pumpAndSettle();
    await openInEditor(tester, 'dots-up.svg');

    Future<String> code() async {
      await tapTab(tester, 'Código');
      final text = tester.widget<TextField>(find.byKey(const Key('code-field'))).controller!.text;
      await tapTab(tester, 'Camadas');
      return text;
    }

    int pulses(String svg) => RegExp('animation:pulse').allMatches(svg).length;
    Future<void> selectThenAnimation(String layer) async {
      await tester.tap(find.text(layer));
      await tester.pumpAndSettle();
      await tapTab(tester, 'Animação');
    }

    Future<void> tapOnCard(String label) async {
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    final original = await code();
    expect(pulses(original), 5);

    // One circle: "Remover animações" takes only its pulse off.
    await selectThenAnimation('Círculo 1');
    expect(find.text('Efeitos'), findsOneWidget);
    expect(find.text('Animações do arquivo'), findsNothing);
    await tapOnCard('Remover animações');
    expect(pulses(await code()), 4, reason: 'the other circles keep theirs');
    await tester.tap(find.byTooltip('Desfazer'));
    await tester.pumpAndSettle();

    // An effect replaces the circle's own animation, and only its.
    await selectThenAnimation('Círculo 2');
    await tapOnCard('Girar');
    final spun = await code();
    expect(pulses(spun), 4);
    expect(spun, contains('sm-spin'));
    await tester.tap(find.byTooltip('Desfazer'));
    await tester.pumpAndSettle();

    // Nothing selected: the effect replaces the file's animations everywhere.
    await tester.tap(find.byKey(const Key('clear-selection')));
    await tester.pumpAndSettle();
    await tapTab(tester, 'Animação');
    await tapOnCard('Flutuar');
    final floated = await code();
    expect(pulses(floated), 0);
    expect(
      RegExp('data-sm-anim="float"').allMatches(floated),
      hasLength(6),
      reason: '5 dots + arrow',
    );
  });

  testWidgets('animation: the intensity bar changes how strong the chosen motion is', (
    tester,
  ) async {
    await openDemoInEditor(tester, 'sun-moon.svg');
    await tester.tap(find.text('Retângulo').first);
    await tester.pumpAndSettle();
    await tapTab(tester, 'Animação');

    final bar = find.byKey(const Key('preset-intensity'));
    Slider slider() =>
        tester.widget<Slider>(find.descendant(of: bar, matching: find.byType(Slider)));
    await tester.ensureVisible(bar);
    await tester.pumpAndSettle();
    expect(find.text('Intensidade'), findsOneWidget);
    expect(slider().onChanged, isNull, reason: 'no motion chosen yet');

    // A spin is a full turn whatever the strength: nothing to adjust.
    await tester.tap(find.text('Girar'));
    await tester.pumpAndSettle();
    expect(slider().onChanged, isNull);

    await tester.ensureVisible(find.text('Pulsar'));
    await tester.tap(find.text('Pulsar'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(bar);
    await tester.pumpAndSettle();
    expect(slider().onChanged, isNotNull);
    expect(slider().value, 100, reason: 'starts at the original strength');

    await tester.drag(find.descendant(of: bar, matching: find.byType(Slider)), const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(slider().value, greaterThan(100));

    await tapTab(tester, 'Código');
    final code = tester.widget<TextField>(find.byKey(const Key('code-field'))).controller!.text;
    expect(code, contains('--sm-i:'));
    expect(code, isNot(contains('--sm-i:1;')), reason: 'the new strength was written');
  });
}
