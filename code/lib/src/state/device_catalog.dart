import 'dart:convert';

import 'package:svg_core/svg_core.dart';

import '../data/device_meta_store.dart';
import '../data/svg_document.dart';
import '../data/svg_storage.dart';
import '../services/device_storage.dart';
import 'async_lock.dart';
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

  /// How many times a file was changed through here.
  var _changes = 0;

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

  /// Lists the phone's files again. A scan takes a while, and what it saw is
  /// old news if a file was changed meanwhile (every change holds [lock]): then
  /// it is done again, the last time with changes waiting for it.
  Future<void> rescan(AsyncLock lock) async {
    _meta ??= await _metaStore.load();
    for (var attempt = 0; attempt < 2; attempt++) {
      final before = _changes;
      final entries = await _device.scan();
      final fresh = await lock.run(() async {
        if (before != _changes) return false;
        _apply(entries);
        return true;
      });
      if (fresh) return;
    }
    await lock.run(() async => _apply(await _device.scan()));
  }

  /// An id for the file at [path] that no other listed file has: a renamed
  /// file keeps the id of its old path, which another file may take later.
  String _newId(String path, bool Function(String id) taken) {
    final id = SvgDocument.deviceId(path);
    var free = id;
    for (var i = 2; taken(free); i++) {
      free = '$id-$i';
    }
    return free;
  }

  void _apply(List<DeviceSvgEntry> entries) {
    final meta = _meta ?? const <String, DeviceFileMeta>{};
    final previous = {for (final doc in _documents) doc.sourcePath!: doc};
    _unreadable.clear();
    final next = <SvgDocument>[];
    final keep = {for (final entry in entries) ?previous[entry.path]?.id};
    for (final entry in entries) {
      if (_invalid[entry.path] == entry.modified) continue;
      final old = previous[entry.path];
      final id = old?.id ?? _newId(entry.path, keep.contains);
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
  Future<String?> create(String name, String content, {bool keepName = false, DateTime? modified}) {
    _changes++;
    return _device.create(copiesFolder, name, content, keepName: keepName, modified: modified);
  }

  /// Lists the file just made at [path], in front of the others.
  SvgDocument addCreated(String path, String content) {
    final now = DateTime.now();
    final document = SvgDocument(
      id: _newId(path, (id) => _documents.any((doc) => doc.id == id)),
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
    _changes++;
    final oldPath = document.sourcePath!;
    final newPath = await _device.rename(oldPath, name);
    if (newPath == null) return null;
    final moved = _meta?.remove(oldPath);
    if (moved != null) _meta![newPath] = moved;
    return newPath;
  }

  Future<bool> write(SvgDocument document, String content) {
    _changes++;
    return _device.write(document.sourcePath!, content);
  }

  /// Permanently deletes the real file.
  Future<bool> delete(SvgDocument document) async {
    _changes++;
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
