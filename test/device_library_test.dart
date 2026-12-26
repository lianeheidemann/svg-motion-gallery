import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svg_motion_gallery/src/data/svg_document.dart';
import 'package:svg_motion_gallery/src/data/svg_repository.dart';
import 'package:svg_motion_gallery/src/data/svg_storage.dart';
import 'package:svg_motion_gallery/src/services/device_storage.dart';
import 'package:svg_motion_gallery/src/services/device_storage_memory.dart';
import 'package:svg_motion_gallery/src/state/library_controller.dart';

import 'support/app.dart';

const _plain =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><rect width="4" height="4"/></svg>';
const _adaptive =
    '<svg xmlns="http://www.w3.org/2000/svg"><style>.a{fill:#000}'
    '@media (prefers-color-scheme: light){.a{fill:#fff}}</style><rect class="a"/></svg>';

const _download = '/storage/emulated/0/Download';

/// A phone whose scan answers with what it saw when it started, only when told.
class _SlowPhone extends MemoryDeviceStorage {
  _SlowPhone() : super(granted: true);

  Completer<void>? gate;

  @override
  Future<List<DeviceSvgEntry>> scan() async {
    final seen = await super.scan();
    await gate?.future;
    return seen;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MemorySvgStorage storage;
  late MemoryDeviceStorage phone;

  Future<LibraryController> open({bool granted = true}) async {
    SharedPreferences.setMockInitialValues({});
    storage = MemorySvgStorage();
    phone = MemoryDeviceStorage(granted: granted)
      ..addFile('$_download/old.svg', _plain, modified: DateTime(2020))
      ..addFile('$_download/new.svg', _adaptive, modified: DateTime(2024))
      ..addFile('/storage/emulated/0/Pictures/mid.svg', _plain, modified: DateTime(2022));
    final library = LibraryController(SvgRepository(storage), device: phone);
    await library.load();
    return library;
  }

  SvgDocument named(LibraryController library, String name) =>
      library.documents.firstWhere((doc) => doc.name == name);

  test('without support nothing about the phone appears', () async {
    final library = LibraryController(SvgRepository(MemorySvgStorage()));
    await library.load();
    expect(library.supportsDevice, isFalse);
    expect(library.deviceAccess, DeviceAccess.unsupported);
    expect(library.documents.where((doc) => doc.isOnDevice), isEmpty);
    expect(await library.shouldPromptForDevice(), isFalse);
  });

  test('access denied: no phone files until the user allows and it is refreshed', () async {
    final library = await open(granted: false);
    expect(library.deviceAccess, DeviceAccess.denied);
    expect(library.documents.where((doc) => doc.isOnDevice), isEmpty);

    await library.requestDeviceAccess();
    expect(phone.requestCount, 1);
    await library.refreshDevice();
    expect(library.deviceAccess, DeviceAccess.granted);
    expect(library.documents.where((doc) => doc.isOnDevice), hasLength(3 + bundledDemos().length));
  });

  test('phone files are described by their real path', () async {
    final device = named(await open(), 'new.svg');
    expect(device.isOnDevice, isTrue);
    expect(device.sourcePath, '$_download/new.svg');
    expect(device.folder, _download);
    expect(device.id, SvgDocument.deviceId('$_download/new.svg'));
  });

  test('"All" lists every file, demos included, newest first', () async {
    final library = await open();
    final demos = bundledDemos();
    final names = library.visible.map((doc) => doc.name).toList();
    // The phone files are all older than the demos here: they follow them.
    expect(names.take(demos.length), demos);
    expect(names.skip(demos.length), ['new.svg', 'mid.svg', 'old.svg']);

    // A file downloaded now goes to the very top, and the demos keep their order.
    phone.addFile(
      '$_download/fresh.svg',
      _plain,
      modified: DateTime.now().add(const Duration(days: 1)),
    );
    await library.refreshDevice();
    final after = library.visible.map((doc) => doc.name).toList();
    expect(after.first, 'fresh.svg');
    expect(after.skip(1).take(demos.length), demos);
    expect(after.skip(1 + demos.length), ['new.svg', 'mid.svg', 'old.svg']);
  });

  const copies = '/storage/emulated/0/SVG Gallery';

  test('duplicating a demo makes a phone file in the app folder', () async {
    final library = await open();
    final wave = named(library, 'wave.svg');

    final copy = (await library.duplicate(wave))!;
    expect(copy.isOnDevice, isTrue);
    expect(copy.sourcePath, '$copies/wave-2.svg');
    expect(phone.contentAt(copy.sourcePath!), library.contentOf(wave));
    expect(library.contentOf(copy), library.contentOf(wave));

    // First in "All" as the newest file; the original stays.
    expect(library.visible.first, copy);
    expect(phone.contains('$copies/wave.svg'), isTrue);

    // The next scan finds the same file: no duplicate entry.
    await library.refreshDevice();
    expect(library.documents.where((doc) => doc.sourcePath == copy.sourcePath), hasLength(1));
  });

  test('duplicating a phone file also goes to the app folder, original untouched', () async {
    final library = await open();
    final original = named(library, 'new.svg');
    expect(library.hasContent(original), isFalse, reason: 'not read yet');

    final copy = (await library.duplicate(original))!;
    expect(copy.sourcePath, '$copies/new-2.svg');
    expect(library.contentOf(copy), _adaptive);
    expect(phone.contentAt('$_download/new.svg'), _adaptive);

    final again = (await library.duplicate(original))!;
    expect(again.sourcePath, '$copies/new-3.svg');
  });

  test('without file access the copy is a library document', () async {
    final library = await open(granted: false);
    final wave = named(library, 'wave.svg');

    final copy = (await library.duplicate(wave))!;
    expect(copy.isOnDevice, isFalse);
    expect(copy.name, 'wave-2.svg');
    expect(library.contentOf(copy), library.contentOf(wave));
    expect(phone.paths.where((path) => path.contains('SVG Gallery')), isEmpty);
  });

  test('a phone file that cannot be read is not duplicated', () async {
    final library = await open();
    final gone = named(library, 'old.svg');
    phone.granted = false; // the read fails from now on
    final before = library.documents.length;

    expect(await library.duplicate(gone), isNull);
    expect(library.documents, hasLength(before));
  });

  test('markup is read on demand and the adaptive filter loads what it needs', () async {
    final library = await open();
    final document = named(library, 'new.svg');
    expect(library.hasContent(document), isFalse);
    expect(library.contentOf(document), isEmpty);

    await library.ensureContent(document);
    expect(library.hasContent(document), isTrue);
    expect(library.contentOf(document), _adaptive);
    expect(library.metadataOf(document).themeSupport.isAdaptive, isTrue);

    library.setFilter(GalleryFilter.adaptive);
    await library.loadAllDeviceContent();
    expect(library.visible.map((doc) => doc.name), containsAll(['new.svg', 'butterfly.svg']));
    expect(library.visible.map((doc) => doc.name), isNot(contains('old.svg')));
  });

  test('files that turn out not to be valid svgs disappear and stay hidden', () async {
    final library = await open();
    phone.addFile('$_download/broken.svg', '<svg><g></svg>', modified: DateTime(2025));
    await library.refreshDevice();
    final broken = named(library, 'broken.svg');

    await library.ensureContent(broken);
    expect(library.documents.map((doc) => doc.name), isNot(contains('broken.svg')));
    await library.refreshDevice();
    expect(library.documents.map((doc) => doc.name), isNot(contains('broken.svg')));
  });

  test('favorites and recents of phone files survive a restart', () async {
    final library = await open();
    await library.toggleFavorite(named(library, 'mid.svg'));
    await library.markOpened(named(library, 'old.svg'));

    final reopened = LibraryController(SvgRepository(storage), device: phone);
    await reopened.load();
    expect(named(reopened, 'mid.svg').isFavorite, isTrue);
    expect(named(reopened, 'old.svg').lastOpenedAt, isNotNull);
    expect(named(reopened, 'new.svg').isFavorite, isFalse);
    reopened.setFilter(GalleryFilter.favorites);
    expect(reopened.visible.map((doc) => doc.name), ['mid.svg']);
  });

  test('a refresh keeps ids and markup of unchanged files and reloads changed ones', () async {
    final library = await open();
    final before = named(library, 'new.svg');
    await library.ensureContent(before);

    await library.refreshDevice();
    expect(named(library, 'new.svg').id, before.id);
    expect(library.hasContent(named(library, 'new.svg')), isTrue);

    phone.addFile('$_download/new.svg', _plain, modified: DateTime(2030));
    await library.refreshDevice();
    expect(named(library, 'new.svg').id, before.id);
    expect(library.hasContent(named(library, 'new.svg')), isFalse);
    await library.ensureContent(named(library, 'new.svg'));
    expect(library.contentOf(named(library, 'new.svg')), _plain);
  });

  test('revoking access removes the phone files', () async {
    final library = await open();
    phone.granted = false;
    await library.refreshDevice();
    expect(library.deviceAccess, DeviceAccess.denied);
    expect(library.documents.where((doc) => doc.isOnDevice), isEmpty);
  });

  test('deleting a phone file deletes the real file; a failure keeps it listed', () async {
    final library = await open();
    final old = named(library, 'old.svg');
    final mid = named(library, 'mid.svg');
    phone.failDeletes.add(mid.sourcePath!);

    expect(await library.delete(old), isTrue);
    expect(phone.contains(old.sourcePath!), isFalse);
    expect(library.byId(old.id), isNull);

    expect(await library.delete(mid), isFalse);
    expect(phone.contains(mid.sourcePath!), isTrue);
    expect(library.byId(mid.id), isNotNull);
  });

  test('deleteMany mixes phone files and gallery files and reports failures', () async {
    final library = await open();
    final wave = named(library, 'wave.svg');
    final old = named(library, 'old.svg');
    final mid = named(library, 'mid.svg');
    final stuck = named(library, 'new.svg');
    phone.failDeletes.add(stuck.sourcePath!);

    final report = await library.deleteMany([wave, old, mid, stuck]);
    expect(report, (deleted: 3, failed: 1));
    expect(library.byId(wave.id), isNull);
    expect(phone.contains(wave.sourcePath!), isFalse);
    expect(phone.contains(old.sourcePath!), isFalse);
    expect(phone.contains(mid.sourcePath!), isFalse);
    expect(phone.contains(stuck.sourcePath!), isTrue);
    expect(library.documents.map((doc) => doc.name), contains('new.svg'));
  });

  test('saving an edit overwrites the original and keeps a backup when asked', () async {
    final library = await open();
    final old = named(library, 'old.svg');
    await library.ensureContent(old);

    final saved = await library.save(old, _adaptive, backup: true);
    expect(phone.contentAt(old.sourcePath!), _adaptive);
    expect(storage.backups.values, [_plain]);
    expect(saved.sizeBytes, _adaptive.length);
    expect(library.contentOf(named(library, 'old.svg')), _adaptive);

    await library.save(named(library, 'old.svg'), '<svg xmlns="http://www.w3.org/2000/svg"/>');
    expect(storage.backups, hasLength(1), reason: 'no backup unless requested');

    phone.granted = false;
    expect(() => library.save(named(library, 'old.svg'), _plain), throwsStateError);
  });

  test('renaming a phone file renames the real file and keeps its favorite', () async {
    final library = await open();
    final mid = named(library, 'mid.svg');
    await library.toggleFavorite(mid);

    final renamed = await library.rename(mid, 'sunrise');
    expect(renamed!.name, 'sunrise.svg');
    expect(renamed.id, mid.id, reason: 'the id stays stable so open screens keep working');
    expect(renamed.sourcePath, '/storage/emulated/0/Pictures/sunrise.svg');
    expect(phone.contains('/storage/emulated/0/Pictures/sunrise.svg'), isTrue);
    expect(phone.contains(mid.sourcePath!), isFalse);

    final reopened = LibraryController(SvgRepository(storage), device: phone);
    await reopened.load();
    expect(named(reopened, 'sunrise.svg').isFavorite, isTrue);
  });

  test('renaming to a name that is taken fails without changing anything', () async {
    final library = await open();
    phone.addFile('$_download/taken.svg', _plain);
    await library.refreshDevice();
    final old = named(library, 'old.svg');

    expect(await library.rename(old, 'taken.svg'), isNull);
    expect(phone.contains(old.sourcePath!), isTrue);
    expect(named(library, 'old.svg').name, 'old.svg');
  });

  group('SVGs kept inside the app become real files', () {
    Future<LibraryController> reopen() async {
      final library = LibraryController(SvgRepository(storage), device: phone);
      await library.load();
      return library;
    }

    Iterable<String> moved() => phone.paths.where((path) => path.startsWith(copies));

    test('once access is allowed, all of them, leaving nothing in the app', () async {
      final library = await open(granted: false);
      final before = {for (final doc in library.documents) doc.name: doc};
      final markup = library.contentOf(before['wave.svg']!);
      await library.toggleFavorite(before['wave.svg']!);
      await library.markOpened(before['butterfly.svg']!);
      await library.rename(before['sun-moon.svg']!, 'sky');
      expect(moved(), isEmpty);

      await library.requestDeviceAccess();
      await library.refreshDevice();

      expect(library.documents.every((doc) => doc.isOnDevice), isTrue);
      expect(moved(), hasLength(bundledDemos().length));
      expect(storage.contents, isEmpty);
      expect(storage.index, isEmpty);

      final wave = named(library, 'wave.svg');
      expect(wave.id, before['wave.svg']!.id, reason: 'open screens keep working');
      expect(wave.sourcePath, '$copies/wave.svg');
      expect(wave.modifiedAt, before['wave.svg']!.modifiedAt);
      expect(phone.contentAt(wave.sourcePath!), markup);
      expect(phone.contains('$copies/sky.svg'), isTrue, reason: 'renamed before the move');

      // Favorite and recent are remembered, and the demos do not come back.
      final reopened = await reopen();
      expect(named(reopened, 'wave.svg').isFavorite, isTrue);
      expect(named(reopened, 'butterfly.svg').lastOpenedAt, isNotNull);
      expect(moved(), hasLength(bundledDemos().length));
      expect(reopened.documents, hasLength(bundledDemos().length + 3));
    });

    test('renaming a demo renames the file on the phone', () async {
      final library = await open();
      final renamed = await library.rename(named(library, 'wave.svg'), 'ocean');
      expect(renamed!.sourcePath, '$copies/ocean.svg');
      expect(phone.contains('$copies/ocean.svg'), isTrue);
      expect(phone.contains('$copies/wave.svg'), isFalse);
    });

    test('a document taken before the move still renames the real file', () async {
      final library = await open(granted: false);
      final stale = named(library, 'wave.svg');
      await library.requestDeviceAccess();
      await library.refreshDevice();
      await library.rename(stale, 'ocean');
      expect(phone.contains('$copies/ocean.svg'), isTrue);
      expect(phone.contains('$copies/wave.svg'), isFalse);
    });

    test('an edit saved during the move ends up in the file', () async {
      final library = await open(granted: false);
      final wave = named(library, 'wave.svg');
      phone.granted = true;
      final refresh = library.refreshDevice();
      final save = library.save(wave, _plain);
      await Future.wait<void>([refresh, save]);
      expect(phone.contentAt('$copies/wave.svg'), _plain);
      expect(library.contentOf(named(library, 'wave.svg')), _plain);
    });

    test('identical files are reused, also when the samples are restored', () async {
      final library = await open();
      await library.restoreDemos();
      expect(moved(), hasLength(bundledDemos().length));

      // Reinstalled: the app starts empty but the files are still there.
      storage = MemorySvgStorage();
      final reinstalled = await reopen();
      expect(moved(), hasLength(bundledDemos().length));
      expect(storage.contents, isEmpty);
      expect(reinstalled.documents, hasLength(bundledDemos().length + 3));
    });

    test('a different file with the same name is never overwritten', () async {
      final library = await open(granted: false);
      phone
        ..addFile('$copies/wave.svg', _plain)
        ..granted = true;
      await library.refreshDevice();
      expect(phone.contentAt('$copies/wave.svg'), _plain);
      expect(phone.contains('$copies/wave-2.svg'), isTrue);
    });

    test('what cannot be written stays in the app until the next try', () async {
      final library = await open(granted: false);
      phone
        ..granted = true
        ..failCreates = true;
      await library.refreshDevice();
      expect(library.documents.where((doc) => !doc.isOnDevice), hasLength(bundledDemos().length));
      expect(storage.contents, hasLength(bundledDemos().length));

      phone.failCreates = false;
      await library.refreshDevice();
      expect(library.documents.every((doc) => doc.isOnDevice), isTrue);
    });

    test('files the scan would skip stay in the app', () async {
      final library = await open(granted: false);
      final wave = named(library, 'wave.svg');
      await library.save(wave, '<!--${' ' * 2000}-->$_plain');
      phone.granted = true;
      await library.refreshDevice();
      expect(library.byId(wave.id)!.isOnDevice, isFalse);
      expect(storage.contents.keys, [wave.id]);
      expect(moved(), hasLength(bundledDemos().length - 1));
    });
  });

  test('the access prompt is offered only once', () async {
    final library = await open(granted: false);
    expect(await library.shouldPromptForDevice(), isTrue);
    await library.markDevicePrompted();
    expect(await library.shouldPromptForDevice(), isFalse);
  });

  test('SvgDocument.deviceId is stable, distinct and safe for file names', () {
    final ids = {
      for (var i = 0; i < 5000; i++)
        SvgDocument.deviceId('/storage/emulated/0/Pictures/file_$i.svg'),
    };
    expect(ids, hasLength(5000));
    expect(SvgDocument.deviceId('/a.svg'), SvgDocument.deviceId('/a.svg'));
    expect(SvgDocument.deviceId('/a.svg'), matches(RegExp(r'^dev-[0-9a-f]{16}$')));
  });

  test('a new file with the old name of a renamed one is another document', () async {
    final library = await open();
    final renamed = (await library.rename(named(library, 'old.svg'), 'logo'))!;
    phone.addFile('$_download/old.svg', _adaptive);
    await library.refreshDevice();

    final ids = library.documents.map((doc) => doc.id);
    expect(ids.toSet(), hasLength(ids.length));
    expect(await library.delete(named(library, 'old.svg')), isTrue);
    expect(phone.contains('$_download/logo.svg'), isTrue);
    expect(library.byId(renamed.id)?.name, 'logo.svg');
  });

  test('what changes during a scan is not undone by it', () async {
    SharedPreferences.setMockInitialValues({});
    final slow = _SlowPhone()
      ..addFile('$_download/a.svg', _plain)
      ..addFile('$_download/b.svg', _plain);
    final library = LibraryController(SvgRepository(MemorySvgStorage()), device: slow);
    await library.load();

    final gate = slow.gate = Completer<void>();
    final scan = library.refreshDevice();
    await pumpEventQueue();
    await library.rename(named(library, 'a.svg'), 'renamed');
    await library.delete(named(library, 'b.svg'));
    gate.complete();
    slow.gate = null;
    await scan;

    final names = library.documents.map((doc) => doc.name);
    expect(names, contains('renamed.svg'));
    expect(names, isNot(contains('a.svg')));
    expect(names, isNot(contains('b.svg')));
  });

  test('"Light/Dark" also looks at files that arrive after it is chosen', () async {
    final library = await open();
    library.setFilter(GalleryFilter.adaptive);
    await library.loadAllDeviceContent();
    phone.addFile('$_download/later.svg', _adaptive);
    await library.refreshDevice();
    await pumpEventQueue();
    expect(library.visible.map((doc) => doc.name), contains('later.svg'));
  });

  test('restoring the samples without file access brings back only the missing ones', () async {
    final library = await open(granted: false);
    await library.delete(named(library, 'wave.svg'));
    await library.restoreDemos();
    await library.restoreDemos();
    expect(library.documents.map((doc) => doc.name).toList()..sort(), bundledDemos()..sort());
  });
}
