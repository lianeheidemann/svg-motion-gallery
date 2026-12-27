import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:svg_motion_gallery/src/data/svg_storage_io.dart';

void main() {
  test('keeps the files and drops the copies older versions made', () async {
    final support = await Directory.systemTemp.createTemp('svg_storage');
    addTearDown(() => support.delete(recursive: true));
    final old = File('${support.path}/library/backups/a-1.svg');
    await old.create(recursive: true);
    await File('${support.path}/library/a.svg').writeAsString('<svg/>');

    final storage = FileSvgStorage(directory: () async => support);
    expect(await storage.readIndex(), isNull);
    expect(await storage.readContent('a'), '<svg/>');
    expect(old.parent.existsSync(), isFalse);

    await storage.writeIndex([
      {'id': 'a'},
    ]);
    expect(await FileSvgStorage(directory: () async => support).readIndex(), [
      {'id': 'a'},
    ]);
  });
}
