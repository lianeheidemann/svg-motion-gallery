import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svg_core/svg_core.dart';

import 'support/app.dart';
import 'support/editor.dart';

const _valid =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><rect width="10" height="10"/></svg>';

void main() {
  testWidgets('editor crops the window and has a separate text tab', (tester) async {
    await openDemoInEditor(tester, 'wave.svg');

    await tapTab(tester, 'Texto');
    expect(find.text('Inserir texto'), findsOneWidget);
    expect(find.text('Retângulo'), findsNothing);
    await tapTab(tester, 'Inserir');
    expect(find.text('Retângulo'), findsOneWidget);

    await tapTab(tester, 'Janela');
    expect(find.byKey(const Key('ratio-1:1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('ratio-1:1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ratio-9:16')));
    await tester.pumpAndSettle();
    final restore = tester.widget<IconButton>(find.byKey(const Key('window-restore')));
    expect(restore.onPressed, isNotNull, reason: 'the window was cropped');
    await tester.tap(find.byKey(const Key('window-restore')));
    await tester.pumpAndSettle();
  });

  testWidgets('dragging a shape moves it in every tab; Insert and Text only move their own', (
    tester,
  ) async {
    await openDemoInEditor(tester, 'wave.svg');

    await tapTab(tester, 'Inserir');
    await tester.ensureVisible(find.byKey(const Key('insert-rectangle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('insert-rectangle')));
    await tester.pumpAndSettle();

    Future<void> dragShape() async {
      final stage = find.byKey(const Key('stage-drag'));
      await tester.dragFrom(tester.getCenter(stage), const Offset(40, 0));
      await tester.pumpAndSettle();
    }

    // The move is kept in an editor group, which is not a layer of its own.
    Future<void> expectMoved(String reason) async {
      await tapTab(tester, 'Camadas');
      expect(find.text('Ajuste do editor'), findsNothing, reason: reason);
      expect(find.textContaining('Selecionado: Retângulo'), findsOneWidget, reason: reason);
      await tapTab(tester, 'Código');
      final code = tester.widget<TextField>(find.byKey(const Key('code-field'))).controller!.text;
      expect(code, contains('data-sm-edit="element"'), reason: reason);
      await tapTab(tester, 'Camadas');
    }

    for (final tab in ['Inserir', 'Texto']) {
      await tapTab(tester, tab);
      await dragShape();
      await expectMoved('moved from $tab');
      await tester.tap(find.byTooltip('Desfazer').first);
      await tester.pumpAndSettle();
    }

    // Layers: the same drag moves it.
    await dragShape();
    await expectMoved('moved in Layers');
  });

  testWidgets('editor inserts a shape, undoes, validates code and saves', (tester) async {
    final services = await testServices(tester);
    await pumpApp(tester, services);
    final wave = services.library.documents.firstWhere((d) => d.name == 'wave.svg');

    await openInEditor(tester, 'wave.svg');

    FilledButton save() => tester.widget<FilledButton>(find.byKey(const Key('save')));
    expect(save().onPressed, isNull);

    await tapTab(tester, 'Inserir');
    expect(find.byKey(const Key('insert-shape')), findsNothing, reason: 'no Add button');
    // Tapping a shape adds it right away.
    await tester.ensureVisible(find.byKey(const Key('insert-rectangle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('insert-rectangle')));
    await tester.pumpAndSettle();
    expect(save().onPressed, isNotNull);
    expect(find.textContaining('Selecionado: Retângulo'), findsOneWidget);
    expect(find.text('Contorno'), findsWidgets);
    expect(find.text('Preenchimento'), findsNothing, reason: 'hollow: no fill color yet');

    // New shapes are hollow; the box fills them.
    FilterChip filled() => tester.widget<FilterChip>(find.byKey(const Key('selected-filled')));
    await tester.ensureVisible(find.byKey(const Key('selected-filled')));
    await tester.pumpAndSettle();
    expect(filled().selected, isFalse);
    await tester.tap(find.byKey(const Key('selected-filled')));
    await tester.pumpAndSettle();
    expect(filled().selected, isTrue);
    expect(find.text('Preenchimento'), findsOneWidget, reason: 'filled: pick the fill color too');
    // The fill colors pushed the box down.
    await tester.ensureVisible(find.byKey(const Key('selected-filled')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('selected-filled')));
    await tester.pumpAndSettle();
    expect(filled().selected, isFalse);
    // Back to the state right after inserting (two undoable steps).
    await tester.tap(find.byTooltip('Desfazer'));
    await tester.tap(find.byTooltip('Desfazer'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('delete-shape')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-shape')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Selecionado: Retângulo'), findsNothing);
    await tester.tap(find.byTooltip('Desfazer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Selecionado: Retângulo'), findsOneWidget);

    await tester.drag(find.byKey(const Key('resize-handle')), const Offset(30, 30));
    await tester.pumpAndSettle();
    await tapTab(tester, 'Camadas');
    expect(
      find.text('Ajuste do editor'),
      findsNothing,
      reason: 'resizing changes the shape itself, with no transform group',
    );
    expect(save().onPressed, isNotNull);
    await tester.tap(find.byTooltip('Desfazer'));
    await tester.pumpAndSettle();
    await tapTab(tester, 'Inserir');

    await tester.drag(find.byKey(const Key('rotate-handle')), const Offset(-40, 30));
    await tester.pumpAndSettle();
    await tapTab(tester, 'Camadas');
    expect(find.text('Ajuste do editor'), findsNothing, reason: 'its group is not a layer');
    expect(find.textContaining('Selecionado: Retângulo'), findsOneWidget);
    await tester.tap(find.byTooltip('Desfazer'));
    await tester.pumpAndSettle();
    await tapTab(tester, 'Inserir');

    await tester.tap(find.byTooltip('Desfazer'));
    await tester.pumpAndSettle();
    expect(save().onPressed, isNull);
    await tester.tap(find.byTooltip('Refazer'));
    await tester.pumpAndSettle();

    await tapTab(tester, 'Camadas');
    await tester.ensureVisible(find.textContaining('Retângulo').last);
    await tester.pumpAndSettle();
    await tester.longPress(find.textContaining('Retângulo').last);
    await tester.pumpAndSettle();
    expect(find.text('Excluir camada?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Selecionado: Retângulo'), findsOneWidget);
    await tester.ensureVisible(find.textContaining('Retângulo').last);
    await tester.pumpAndSettle();
    await tester.longPress(find.textContaining('Retângulo').last);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Excluir')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Selecionado: Retângulo'), findsNothing);
    await tester.tap(find.byTooltip('Desfazer'));
    await tester.pumpAndSettle();

    await tapTab(tester, 'Código');
    expect(
      tester.widget<TextField>(find.byKey(const Key('code-field'))).style?.fontSize,
      11,
      reason: 'the code editor starts at font size 11',
    );
    await tester.enterText(find.byKey(const Key('code-field')), '<svg><g></svg>');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(); // the editor hears about the error, then Save rebuilds
    expect(find.text('SVG inválido'), findsNothing, reason: 'never the banner below the code');
    // The error is told once, under the code, without the parser's English text.
    expect(find.byKey(const Key('code-error')), findsOneWidget);
    expect(find.textContaining('expected'), findsNothing);
    expect(find.textContaining('XML malformado'), findsOneWidget);
    // Apply becomes the way to the error, and Save explains itself when tapped.
    expect(
      find.descendant(of: find.byKey(const Key('apply-code')), matching: find.text('Ver erro')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('save')));
    await tester.pump();
    expect(find.textContaining('Não dá para salvar'), findsOneWidget);
    expect(services.library.contentOf(services.library.byId(wave.id)!), isNot(contains('<g>')));

    await tester.enterText(find.byKey(const Key('code-field')), _valid);
    await tester.pump();
    // Right after typing the old error no longer counts: Apply applies again.
    await tester.tap(find.byKey(const Key('apply-code')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('code-error')), findsNothing);
    expect(
      find.descendant(of: find.byKey(const Key('apply-code')), matching: find.text('Aplicado')),
      findsOneWidget,
      reason: 'a clean apply shows in the button, not in a message over the tabs',
    );
    expect(find.text('Código aplicado'), findsNothing);
    expect(find.text('SVG válido'), findsNothing, reason: 'shown only after saving');

    // Nonsense inside <style> is still XML: a warning, and saving stays possible.
    await tester.enterText(
      find.byKey(const Key('code-field')),
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10">'
      '<style>.a { fill red; }</style><rect width="10" height="10"/></svg>',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('apply-code')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('code-hint')), findsOneWidget);
    expect(
      find.text('SVG válido, com um aviso'),
      findsNothing,
      reason: 'told once, under the code',
    );
    expect(save().onPressed, isNotNull);

    await tester.enterText(find.byKey(const Key('code-field')), _valid);
    await tester.pump();
    await tester.tap(find.byKey(const Key('apply-code')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('code-hint')), findsNothing);

    await tester.tap(find.byKey(const Key('save')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Alterações salvas'), findsOneWidget);
    expect(find.text('SVG válido'), findsOneWidget);
    expect(services.library.contentOf(services.library.byId(wave.id)!), formatSvg(_valid));
  });

  testWidgets('editor: the preview background can be switched', (tester) async {
    await openDemoInEditor(tester, 'wave.svg');

    StageBackground shown() => tester.widget<Stage>(find.byType(Stage).first).background;
    expect(shown(), StageBackground.current);

    for (final (key, expected) in [
      ('preview-bg-light', StageBackground.light),
      ('preview-bg-dark', StageBackground.dark),
      ('preview-bg-checkerboard', StageBackground.checkerboard),
      ('preview-bg-current', StageBackground.current),
    ]) {
      await tester.tap(find.byKey(const Key('preview-bg')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      expect(shown(), expected, reason: key);
    }
  });
}
