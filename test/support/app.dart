import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svg_motion_gallery/src/app.dart';
import 'package:svg_motion_gallery/src/app_scope.dart';
import 'package:svg_motion_gallery/src/data/app_settings.dart';
import 'package:svg_motion_gallery/src/data/svg_repository.dart';
import 'package:svg_motion_gallery/src/data/svg_storage.dart';
import 'package:svg_motion_gallery/src/services/device_storage.dart';
import 'package:svg_motion_gallery/src/services/svg_io_services.dart';
import 'package:svg_motion_gallery/src/state/library_controller.dart';
import 'package:svg_motion_gallery/src/state/settings_controller.dart';
import 'package:svg_view/svg_view.dart';

class FakeSharer implements SvgSharer {
  final shared = <String>[];

  @override
  Future<void> share(String name, String content, {Rect? origin}) async => shared.add(name);
}

/// Services backed by memory storage, with the bundled demos loaded and
/// [files] in front of them.
Future<AppServices> createTestServices({
  MemorySvgStorage? storage,
  DeviceStorage? device,
  List<({String name, String content})> files = const [],
  // Tests run at the design size; the interface scale has its own tests.
  AppSettings settings = const AppSettings(uiScale: 1),
}) async {
  SharedPreferences.setMockInitialValues({});
  final repository = SvgRepository(storage ?? MemorySvgStorage());
  if (files.isNotEmpty) {
    final demos = await repository.loadAll();
    await repository.writeIndex([
      for (final file in files) await repository.create(file.name, file.content),
      for (final demo in demos) demo.document,
    ]);
  }
  final library = LibraryController(repository, device: device);
  await library.load();
  return AppServices(
    settings: SettingsController(const SettingsStore(), settings),
    library: library,
    sharer: FakeSharer(),
  );
}

/// Pumps the whole app on a phone-sized screen.
Future<void> pumpApp(WidgetTester tester, AppServices services) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    SvgViewScope(forceStill: true, child: SvgMotionGalleryApp(services: services)),
  );
  await tester.pumpAndSettle();
}

/// The demos bundled in `assets/svgs/`, in the order the library seeds them:
/// the known [demoAssets] first, then the rest alphabetically.
List<String> bundledDemos() {
  final found =
      Directory('assets/svgs')
          .listSync()
          .map((entity) => entity.uri.pathSegments.last)
          .where((name) => name.endsWith('.svg'))
          .toList()
        ..sort();
  return [
    ...demoAssets.where(found.contains),
    ...found.where((name) => !demoAssets.contains(name)),
  ];
}

/// [createTestServices] from inside a widget test, where real I/O needs
/// [WidgetTester.runAsync].
Future<AppServices> testServices(
  WidgetTester tester, {
  DeviceStorage? device,
  List<({String name, String content})> files = const [],
  AppSettings settings = const AppSettings(uiScale: 1),
}) async => (await tester.runAsync(
  () => createTestServices(device: device, files: files, settings: settings),
))!;
