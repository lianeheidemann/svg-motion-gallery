import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svg_motion_gallery/src/services/device_storage_memory.dart';

import 'support/app.dart';
import 'support/editor.dart';

const _svg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><rect width="4" height="4"/></svg>';
const _dir = '/storage/emulated/0/Download';

/// Dated in the future so they lead the gallery, before the demos.
MemoryDeviceStorage _phone({bool granted = false}) => MemoryDeviceStorage(granted: granted)
  ..addFile('$_dir/alpha.svg', _svg, modified: DateTime(2100, 3))
  ..addFile('$_dir/beta.svg', _svg, modified: DateTime(2100, 2))
  ..addFile('$_dir/gamma.svg', _svg, modified: DateTime(2100));

/// The user leaves for the system screen and comes back.
Future<void> _returnToApp(WidgetTester tester) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('asks for file access once, then lists the phone files after it is allowed', (
    tester,
  ) async {
    final phone = _phone();
    await pumpApp(tester, await testServices(tester, device: phone));

    expect(find.text('Mostrar seus SVGs'), findsOneWidget);
    await tester.tap(find.byKey(const Key('device-allow')));
    await tester.pumpAndSettle();
    expect(phone.requestCount, 1);

    await _returnToApp(tester);
    expect(
      find.text('Mostrar os SVGs do celular'),
      findsNothing,
      reason: 'banner gone once allowed',
    );
    expect(find.text('alpha.svg'), findsOneWidget);
    expect(find.text('beta.svg'), findsOneWidget);
    expect(find.text('gamma.svg'), findsOneWidget);
    expect(find.text('No celular', skipOffstage: false), findsNothing);
    expect(find.byIcon(Icons.smartphone_rounded), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('"Not now" leaves a banner that can ask again or be dismissed', (tester) async {
    final phone = _phone();
    await pumpApp(tester, await testServices(tester, device: phone));

    await tester.tap(find.text('Agora não'));
    await tester.pumpAndSettle();
    expect(phone.requestCount, 0);
    expect(find.text('Mostrar os SVGs do celular'), findsOneWidget);

    await tester.tap(find.byKey(const Key('banner-allow')));
    await tester.pumpAndSettle();
    expect(phone.requestCount, 1);

    await tester.tap(find.byTooltip('Agora não'));
    await tester.pumpAndSettle();
    expect(find.text('Mostrar os SVGs do celular'), findsNothing);
  });

  testWidgets('an empty gallery offers access, then a new search', (tester) async {
    final phone = MemoryDeviceStorage();
    final services = await testServices(tester, device: phone);
    await pumpApp(tester, services);
    await tester.tap(find.text('Agora não'));
    await tester.pumpAndSettle();
    await services.library.deleteMany(services.library.documents);
    await tester.pumpAndSettle();

    expect(find.text('Nenhum SVG ainda'), findsOneWidget);
    expect(find.text('Permita o acesso aos arquivos para ver os SVGs do celular.'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Permitir').last);
    await _returnToApp(tester);

    phone.addFile('$_dir/late.svg', _svg);
    await tester.tap(find.text('Procurar de novo'));
    await tester.pumpAndSettle();
    expect(find.text('late.svg'), findsOneWidget);
  });

  testWidgets('platforms without file access show nothing about the phone', (tester) async {
    await pumpApp(tester, await testServices(tester));

    expect(find.text('Mostrar seus SVGs'), findsNothing);
    expect(find.text('Mostrar os SVGs do celular'), findsNothing);
    expect(find.text('No celular', skipOffstage: false), findsNothing);
  });

  testWidgets('long press selects several files and deletes them from the phone', (tester) async {
    final phone = _phone(granted: true);
    await pumpApp(tester, await testServices(tester, device: phone));
    expect(find.text('Mostrar seus SVGs'), findsNothing);

    await tester.longPress(find.text('alpha.svg'));
    await tester.pumpAndSettle();
    expect(find.text('1 selecionado'), findsOneWidget);
    expect(find.byKey(const Key('delete-selected')), findsOneWidget);

    await tester.tap(find.text('beta.svg'));
    await tester.pumpAndSettle();
    expect(find.text('2 selecionados'), findsOneWidget);

    await tester.tap(find.byKey(const Key('delete-selected')));
    await tester.pumpAndSettle();
    expect(find.text('Excluir 2 arquivos?'), findsOneWidget);
    expect(find.textContaining('apagados definitivamente do celular'), findsOneWidget);
    expect(find.textContaining('Esta ação não pode ser desfeita.'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Excluir'));
    await tester.pumpAndSettle();
    expect(phone.paths.where((path) => path.startsWith(_dir)), ['$_dir/gamma.svg']);
    expect(find.text('2 arquivos excluídos'), findsOneWidget);
    expect(find.text('alpha.svg'), findsNothing);
    expect(find.text('gamma.svg'), findsOneWidget);
    expect(find.textContaining('selecionado'), findsNothing);
  });

  testWidgets('cancelling the confirmation deletes nothing; back leaves selection mode', (
    tester,
  ) async {
    final phone = _phone(granted: true);
    await pumpApp(tester, await testServices(tester, device: phone));

    await tester.longPress(find.text('alpha.svg'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-selected')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(phone.paths.where((path) => path.startsWith(_dir)), hasLength(3));
    expect(find.text('1 selecionado'), findsOneWidget);

    await tester.tap(find.byTooltip('Fechar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('selecionado'), findsNothing);
  });

  testWidgets('select all covers what the filter shows, demos included', (tester) async {
    final phone = _phone(granted: true);
    final services = await testServices(tester, device: phone);
    await pumpApp(tester, services);

    await tester.longPress(find.text('alpha.svg'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Selecionar todos'));
    await tester.pumpAndSettle();
    expect(find.text('${services.library.visible.length} selecionados'), findsOneWidget);
    await tester.tap(find.byKey(const Key('delete-selected')));
    await tester.pumpAndSettle();
    expect(find.textContaining('removidos da galeria'), findsNothing);
    expect(find.textContaining('apagados definitivamente do celular'), findsOneWidget);
  });

  testWidgets('a phone file card offers rename, duplicate, share and delete', (tester) async {
    final phone = _phone(granted: true);
    await pumpApp(tester, await testServices(tester, device: phone));

    await tester.tap(find.byTooltip('Mais ações').first);
    await tester.pumpAndSettle();
    expect(find.text('Renomear'), findsOneWidget);
    expect(find.text('Compartilhar'), findsOneWidget);
    expect(find.text('Duplicar'), findsOneWidget);

    await tester.tap(find.text('Excluir'));
    await tester.pumpAndSettle();
    expect(find.text('Excluir do celular?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Excluir'));
    await tester.pumpAndSettle();
    expect(phone.contains('$_dir/alpha.svg'), isFalse);
    expect(find.text('alpha.svg excluído'), findsOneWidget);
  });

  testWidgets('duplicating a phone file makes a new file in the app folder', (tester) async {
    final phone = _phone(granted: true);
    final services = await testServices(tester, device: phone);
    await pumpApp(tester, services);

    // Its markup has not been read: duplicating reads it first.
    await tester.tap(find.byTooltip('Mais ações').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duplicar'));
    await tester.pumpAndSettle();

    const copy = '/storage/emulated/0/SVG Gallery/alpha-2.svg';
    expect(phone.contentAt(copy), _svg);
    expect(phone.contains('$_dir/alpha.svg'), isTrue);
    expect(find.text('Cópia criada: alpha-2.svg'), findsOneWidget);
    expect(services.library.visible.map((d) => d.name), contains('alpha-2.svg'));
  });

  testWidgets('the pencil next to the name renames the file on the phone', (tester) async {
    final phone = _phone(granted: true);
    await pumpApp(tester, await testServices(tester, device: phone));
    await tester.tap(find.text('alpha.svg'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.slideshow_outlined), findsNothing);
    expect(find.byTooltip('Próximo'), findsOneWidget, reason: 'the arrows stay');
    final pencil = find.byKey(const Key('rename-svg'));
    await tester.scrollUntilVisible(pencil, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(pencil);
    await tester.pumpAndSettle();
    expect(find.text('Renomear arquivo'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'logo');
    await tester.tap(find.widgetWithText(FilledButton, 'Renomear'));
    await tester.pumpAndSettle();

    expect(phone.contentAt('$_dir/logo.svg'), _svg);
    expect(phone.contains('$_dir/alpha.svg'), isFalse);
    expect(find.text('logo.svg'), findsNWidgets(2), reason: 'title and information');
  });

  testWidgets('the viewer shows where a phone file lives and editing saves back to it', (
    tester,
  ) async {
    final phone = _phone(granted: true);
    await pumpApp(tester, await testServices(tester, device: phone));

    await tester.tap(find.text('alpha.svg'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(_dir),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Local'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('edit-svg')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('edit-svg')));
    await tester.pumpAndSettle();

    final insertTab = find.byTooltip('Inserir', skipOffstage: false);
    await tester.ensureVisible(insertTab);
    await tester.pumpAndSettle();
    await tester.tap(insertTab);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('insert-rectangle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('insert-rectangle')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('save')));
    await tester.pumpAndSettle();
    expect(find.text('Alterações salvas'), findsOneWidget);
    expect(phone.contentAt('$_dir/alpha.svg'), contains('rx='), reason: 'the inserted rectangle');
  });

  testWidgets('coming back to the app shows what was downloaded meanwhile', (tester) async {
    final phone = _phone(granted: true);
    await pumpApp(tester, await testServices(tester, device: phone));
    phone.addFile('$_dir/fresh.svg', _svg, modified: DateTime(2101));
    await _returnToApp(tester);
    expect(find.text('fresh.svg'), findsOneWidget);
  });

  testWidgets('the selection forgets files that vanished', (tester) async {
    final phone = _phone(granted: true);
    await pumpApp(tester, await testServices(tester, device: phone));
    await tester.longPress(find.text('alpha.svg'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('beta.svg'));
    await tester.pumpAndSettle();

    await phone.delete('$_dir/alpha.svg');
    await _returnToApp(tester);
    expect(find.text('1 selecionado'), findsOneWidget);
    await phone.delete('$_dir/beta.svg');
    await _returnToApp(tester);
    expect(find.textContaining('selecionado'), findsNothing);
  });

  testWidgets('a file that cannot be read is not shared empty', (tester) async {
    final phone = _phone(granted: true)..failReads.add('$_dir/alpha.svg');
    final services = await testServices(tester, device: phone);
    await pumpApp(tester, services);
    await tester.tap(find.byTooltip('Mais ações').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compartilhar'));
    await tester.pumpAndSettle();
    expect((services.sharer as FakeSharer).shared, isEmpty);
    expect(find.text('Não foi possível compartilhar o arquivo.'), findsOneWidget);
  });

  testWidgets('the viewer reads what it shows after files go or change', (tester) async {
    // Enough files for the gallery behind not to have read them all.
    final phone = MemoryDeviceStorage(granted: true);
    for (var i = 0; i < 20; i++) {
      phone.addFile('$_dir/f$i.svg', _svg, modified: DateTime(2130 - i));
    }
    final services = await testServices(tester, device: phone);
    await pumpApp(tester, services);
    final library = services.library;
    await tester.tap(find.text('f0.svg'));
    await tester.pumpAndSettle();

    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    // Changed on the phone while it is open.
    phone.addFile('$_dir/f0.svg', _svg.replaceFirst('4', '5'), modified: DateTime(2131));
    await library.refreshDevice();
    await settle();
    expect(find.byType(CircularProgressIndicator), findsNothing);

    for (var i = 0; i < 15; i++) {
      await library.delete(library.documents.firstWhere((doc) => doc.name == 'f$i.svg'));
    }
    await settle();
    expect(find.text('f15.svg'), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('the viewer stays on its file when others vanish before it', (tester) async {
    final phone = _phone(granted: true);
    final services = await testServices(tester, device: phone);
    await pumpApp(tester, services);
    await tester.tap(find.text('gamma.svg'));
    await tester.pumpAndSettle();
    await phone.delete('$_dir/alpha.svg');
    await services.library.refreshDevice();
    await tester.pumpAndSettle();
    expect(find.text('gamma.svg'), findsWidgets);
    expect(find.text('beta.svg'), findsNothing);
  });

  testWidgets('going round from the first file to the last opens only the last', (tester) async {
    final phone = _phone(granted: true);
    final services = await testServices(tester, device: phone);
    await pumpApp(tester, services);
    await tester.tap(find.text('alpha.svg'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Anterior'));
    await tester.pumpAndSettle();
    final opened = services.library.documents.where((doc) => doc.lastOpenedAt != null);
    expect(opened, hasLength(2));
  });

  testWidgets('an edit made while the file is being saved is still unsaved', (tester) async {
    final phone = _phone(granted: true);
    await pumpApp(tester, await testServices(tester, device: phone));
    await openInEditor(tester, 'alpha.svg');
    await tapKey(tester, 'select-all-layers');
    await tapKey(tester, 'layer-duplicate');

    final writing = Completer<void>();
    phone.onWrite = () => writing.future;
    await tester.tap(find.byKey(const Key('save')));
    await tester.pump();
    await tester.tap(find.byTooltip('Desfazer'));
    await tester.pump();
    writing.complete();
    await tester.pumpAndSettle();
    expect('<rect'.allMatches(phone.contentAt('$_dir/alpha.svg')!), hasLength(2));
    final save = tester.widget<FilledButton>(find.byKey(const Key('save')));
    expect(save.onPressed, isNotNull, reason: 'undoing was not saved');
  });
}
