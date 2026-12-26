import 'dart:convert';

import 'package:svg_core/svg_core.dart';

import '../data/device_meta_store.dart';
import '../data/svg_document.dart';
import '../data/svg_storage.dart';
import '../services/device_storage.dart';
import 'svg_content_cache.dart';

/// The `.svg` files found on the phone, with what the app remembers about
/// them (favorite, last opened). Every change is made to the real file first.
class DeviceCatalog {
  DeviceCatalog(this._device, this._metaStore, this._cache);

  /// Folder of the phone's storage for copies and for the demos.
  static const copiesFolder = 'SVG Gallery';

  final DeviceStorage _device;
  final DeviceMetaStore _metaStore;
  final SvgContentCache _cache;

  var _documents = <SvgDocument>[];
  Map<String, DeviceFileMeta>? _meta;
  final _loading = <String>{};

  /// Files that could not be read; retried after the next rescan.
  final _unreadable = <String>{};

  /// Files that turned out not to be valid SVGs, by path and modification
  /// time, so rescans do not list them again.
  final _invalid = <String, DateTime>{};

  bool get isSupported => _device.isSupported;

  /// Newest first. Never changed in place, so it can be iterated safely.
  List<SvgDocument> get documents => _documents;

  bool isUnreadable(String id) => _unreadable.contains(id);

  Future<bool> hasAccess() => _device.hasAccess();

  Future<void> requestAccess() => _device.requestAccess();

  Future<bool> shouldPrompt() async => _device.isSupported && !await _metaStore.wasPrompted();

  Future<void> markPrompted() => _metaStore.markPrompted();

  /// Forgets every file (access was taken away).
  void clear() {
    for (final doc in _documents) {
      _cache.remove(doc.id);
    }
    _documents = [];
  }

  /// Lists the phone's files again.
  Future<void> rescan() async {
    _meta ??= await _metaStore.load();
    _apply(await _device.scan());
  }

  void _apply(List<DeviceSvgEntry> entries) {
    final meta = _meta ?? const <String, DeviceFileMeta>{};
    final previous = {for (final doc in _documents) doc.sourcePath!: doc};
    _unreadable.clear();
    final next = <SvgDocument>[];
    final keep = <String>{};
    for (final entry in entries) {
      if (_invalid[entry.path] == entry.modified) continue;
      final old = previous[entry.path];
      final id = old?.id ?? SvgDocument.deviceId(entry.path);
      final unchanged =
          old != null && old.sizeBytes == entry.sizeBytes && old.modifiedAt == entry.modified;
      if (!unchanged) _cache.remove(id);
      final saved = meta[entry.path];
      next.add(
        SvgDocument(
          id: id,
          name: entry.name,
          sizeBytes: entry.sizeBytes,
          createdAt: old?.createdAt ?? entry.modified,
          modifiedAt: entry.modified,
          lastOpenedAt: saved?.lastOpenedAt,
          isFavorite: saved?.isFavorite ?? false,
          sourcePath: entry.path,
        ),
      );
      keep.add(id);
    }
    for (final doc in _documents) {
      if (!keep.contains(doc.id)) _cache.remove(doc.id);
    }
    _documents = next;
  }

  /// Reads the markup of [document] into the cache. A file that is not a
  /// valid SVG leaves the list, as the scan only peeks at the first bytes.
  /// Returns whether anything was tried.
  Future<bool> load(SvgDocument document) async {
    final id = document.id;
    if (_cache.has(id) || _unreadable.contains(id) || !_loading.add(id)) return false;
    try {
      final text = await _device.read(document.sourcePath!);
      if (text == null) {
        _unreadable.add(id);
      } else if (validateSvg(text).isValid) {
        _cache[id] = text;
      } else {
        _invalid[document.sourcePath!] = document.modifiedAt;
        _drop(id);
      }
      return true;
    } finally {
      _loading.remove(id);
    }
  }

  /// Writes [content] to a new file in [copiesFolder]; null when it fails.
  Future<String?> create(
    String name,
    String content, {
    bool keepName = false,
    DateTime? modified,
  }) => _device.create(copiesFolder, name, content, keepName: keepName, modified: modified);

  /// Lists the file just made at [path], in front of the others.
  SvgDocument addCreated(String path, String content) {
    final now = DateTime.now();
    final document = SvgDocument(
      id: SvgDocument.deviceId(path),
      name: path.substring(path.lastIndexOf('/') + 1),
      sizeBytes: utf8.encode(content).length,
      createdAt: now,
      modifiedAt: now,
      sourcePath: path,
    );
    _cache[document.id] = content;
    add(document);
    return document;
  }

  /// Puts [document] in front of the others.
  void add(SvgDocument document) =>
      _documents = [document, ..._documents.where((doc) => doc.id != document.id)];

  /// The file in [copiesFolder] named [name] that already holds [content].
  Future<SvgDocument?> find(String name, String content) async {
    for (final doc in _documents) {
      if (doc.name.toLowerCase() != name.toLowerCase()) continue;
      if (!doc.folder!.endsWith('/$copiesFolder')) continue;
      if (await _device.read(doc.sourcePath!) == content) return doc;
    }
    return null;
  }

  /// Renames the real file; null when that fails (the name is taken).
  Future<String?> rename(SvgDocument document, String name) async {
    final oldPath = document.sourcePath!;
    final newPath = await _device.rename(oldPath, name);
    if (newPath == null) return null;
    final moved = _meta?.remove(oldPath);
    if (moved != null) _meta![newPath] = moved;
    return newPath;
  }

  Future<bool> write(SvgDocument document, String content) =>
      _device.write(document.sourcePath!, content);

  /// Permanently deletes the real file.
  Future<bool> delete(SvgDocument document) async {
    final path = document.sourcePath!;
    if (!await _device.delete(path)) return false;
    _drop(document.id);
    _meta?.remove(path);
    return true;
  }

  void _drop(String id) => _documents = [
    for (final doc in _documents)
      if (doc.id != id) doc,
  ];

  /// Changes the listed document with [id]; null when it is not listed.
  SvgDocument? update(String id, SvgDocument Function(SvgDocument current) change) {
    final index = _documents.indexWhere((doc) => doc.id == id);
    if (index == -1) return null;
    final updated = change(_documents[index]);
    _documents = [..._documents]..[index] = updated;
    final meta = _meta ??= {};
    if (updated.isFavorite || updated.lastOpenedAt != null) {
      meta[updated.sourcePath!] = DeviceFileMeta(
        isFavorite: updated.isFavorite,
        lastOpenedAt: updated.lastOpenedAt,
      );
    } else {
      meta.remove(updated.sourcePath);
    }
    return updated;
  }

  Future<void> saveMeta() async {
    final meta = _meta;
    if (meta == null) return;
    try {
      await _metaStore.save(meta);
    } catch (error, stack) {
      reportStorageError(error, stack);
    }
  }
}
