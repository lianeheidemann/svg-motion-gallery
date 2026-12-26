import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'svg_storage.dart';

SvgStorage createPlatformStorage() => FileSvgStorage();

/// Stores each SVG as `<id>.svg` plus `index.json` in the app support
/// directory.
class FileSvgStorage implements SvgStorage {
  FileSvgStorage({Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directory;
  Directory? _root;

  Future<Directory> _library() async {
    final known = _root;
    if (known != null) return known;
    final root = Directory('${(await _directory()).path}/library');
    await root.create(recursive: true);
    // Older versions kept copies of every edited file here; nothing uses them.
    final backups = Directory('${root.path}/backups');
    if (backups.existsSync()) await backups.delete(recursive: true);
    return _root = root;
  }

  Future<File> _file(String id) async => File('${(await _library()).path}/$id.svg');

  @override
  Future<List<Object?>?> readIndex() async {
    final file = File('${(await _library()).path}/index.json');
    if (!file.existsSync()) return null;
    final decoded = jsonDecode(await file.readAsString());
    return decoded is List ? decoded : null;
  }

  @override
  Future<void> writeIndex(List<Object?> index) async {
    final file = File('${(await _library()).path}/index.json');
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode(index), flush: true);
    await temp.rename(file.path);
  }

  @override
  Future<String?> readContent(String id) async {
    final file = await _file(id);
    return file.existsSync() ? file.readAsString() : null;
  }

  @override
  Future<void> writeContent(String id, String content) async =>
      (await _file(id)).writeAsString(content, flush: true);

  @override
  Future<void> deleteContent(String id) async {
    final file = await _file(id);
    if (file.existsSync()) await file.delete();
  }
}
