import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:svg_core/svg_core.dart';

import '../data/device_meta_store.dart';
import '../data/svg_document.dart';
import '../data/svg_repository.dart';
import '../data/svg_storage.dart';
import '../services/device_storage.dart';
import 'async_lock.dart';
import 'device_catalog.dart';
import 'gallery_filter.dart';
import 'library_migrator.dart';
import 'svg_content_cache.dart';

export 'gallery_filter.dart';

/// Outcome of deleting several documents at once.
typedef DeleteReport = ({int deleted, int failed});

/// Holds the gallery in memory and persists every change.
///
/// Documents are `.svg` files on the phone's storage, listed by
/// [DeviceCatalog] (**device** documents). The file itself is the source of
/// truth: its markup is read on demand, and editing, renaming or deleting it
/// changes the real file.
///
/// **Library** documents are the ones still kept inside the app through
/// [SvgRepository]: the demos and files from older versions. As soon as file
/// access is allowed [LibraryMigrator] turns them into real files.
class LibraryController extends ChangeNotifier {
  LibraryController(
    this._repository, {
    DeviceStorage? device,
    DeviceMetaStore deviceMeta = const DeviceMetaStore(),
  }) {
    _catalog = DeviceCatalog(device ?? const UnsupportedDeviceStorage(), deviceMeta, _cache);
    _migrator = LibraryMigrator(_repository, _catalog, _cache);
    _access = _catalog.isSupported ? DeviceAccess.unknown : DeviceAccess.unsupported;
  }

  final SvgRepository _repository;
  final _cache = SvgContentCache();
  late final DeviceCatalog _catalog;
  late final LibraryMigrator _migrator;

  /// A document must not be saved, renamed or deleted halfway through its
  /// move to the phone's storage.
  final _lock = AsyncLock();

  final _documents = <SvgDocument>[];
  Map<String, SvgDocument>? _byIdCache;

  var _loading = true;
  var _filter = GalleryFilter.all;
  var _query = '';
  late DeviceAccess _access;
  Future<void>? _refresh;
  var _scanning = false;
  Future<void>? _bulkLoad;

  bool get isLoading => _loading;
  GalleryFilter get filter => _filter;
  String get query => _query;

  /// Whether this platform can list files on the phone at all.
  bool get supportsDevice => _catalog.isSupported;
  DeviceAccess get deviceAccess => _access;

  /// True while the phone's storage is being scanned.
  bool get isScanningDevice => _scanning;

  /// Every document: the library first, then the phone's files (newest first).
  List<SvgDocument> get documents => List.unmodifiable([..._documents, ..._catalog.documents]);

  /// Documents matching the current filter and search query.
  List<SvgDocument> get visible {
    final needle = _query.trim().toLowerCase();
    // "All" puts a phone file that is newer than a library document before it,
    // so a file just downloaded shows at the top instead of after every demo.
    var list = (_filter == GalleryFilter.all ? _newestFirst() : documents).where(
      (doc) => needle.isEmpty || doc.name.toLowerCase().contains(needle),
    );
    switch (_filter) {
      case GalleryFilter.all:
        break;
      case GalleryFilter.favorites:
        list = list.where((doc) => doc.isFavorite);
      case GalleryFilter.adaptive:
        list = list.where((doc) => metadataOf(doc).themeSupport.isAdaptive);
      case GalleryFilter.recent:
        final recent = list.where((doc) => doc.lastOpenedAt != null).toList()
          ..sort((a, b) => b.lastOpenedAt!.compareTo(a.lastOpenedAt!));
        return recent;
    }
    return list.toList();
  }

  /// The library in its own order with the phone's files (newest first) woven
  /// in: each one goes ahead of the first library document it is newer than.
  /// The library's order is kept, so the demos do not shuffle.
  List<SvgDocument> _newestFirst() {
    final phone = [..._catalog.documents]..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    final out = <SvgDocument>[];
    var next = 0;
    for (final doc in _documents) {
      while (next < phone.length && phone[next].modifiedAt.isAfter(doc.modifiedAt)) {
        out.add(phone[next++]);
      }
      out.add(doc);
    }
    return [...out, ...phone.skip(next)];
  }

  SvgDocument? byId(String id) {
    final cache = _byIdCache ??= {
      for (final doc in _documents) doc.id: doc,
      for (final doc in _catalog.documents) doc.id: doc,
    };
    return cache[id];
  }

  @override
  void notifyListeners() {
    _byIdCache = null;
    super.notifyListeners();
  }

  String contentOf(SvgDocument document) => _cache[document.id] ?? '';

  /// False only for a phone file whose markup has not been read yet.
  bool hasContent(SvgDocument document) => !document.isOnDevice || _cache.has(document.id);

  /// True for a phone file that could not be read (deleted meanwhile, no
  /// permission...). Screens show a broken-image placeholder for it.
  bool isUnreadable(SvgDocument document) => _catalog.isUnreadable(document.id);

  SvgMetadata metadataOf(SvgDocument document) => _cache.metadataOf(document.id);

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    try {
      final loaded = await _repository.loadAll();
      _catalog.clear();
      _documents.clear();
      _cache.clear();
      for (final entry in loaded) {
        _documents.add(entry.document);
        _cache[entry.document.id] = entry.content;
      }
    } catch (error, stack) {
      reportStorageError(error, stack);
    } finally {
      _loading = false;
      notifyListeners();
    }
    await refreshDevice();
  }

  void setFilter(GalleryFilter filter) {
    if (filter == _filter) return;
    _filter = filter;
    notifyListeners();
    _readForFilter();
  }

  void setQuery(String query) {
    if (query == _query) return;
    _query = query;
    notifyListeners();
  }

  // ---------------------------------------------------------------- phone

  /// Whether the "Show your SVGs" dialog should be shown (once, ever).
  Future<bool> shouldPromptForDevice() => _catalog.shouldPrompt();

  Future<void> markDevicePrompted() => _catalog.markPrompted();

  /// Sends the user to the system screen that allows file access.
  Future<void> requestDeviceAccess() => _catalog.requestAccess();

  /// Checks the permission and, when granted, rescans the phone's storage and
  /// moves what is still inside the app to it. Calls made meanwhile share it.
  Future<void> refreshDevice() => _refresh ??= _refreshDevice().whenComplete(() {
    _refresh = null;
  });

  Future<void> _refreshDevice() async {
    if (!_catalog.isSupported) {
      _access = DeviceAccess.unsupported;
      return;
    }
    try {
      final granted = await _catalog.hasAccess();
      _access = granted ? DeviceAccess.granted : DeviceAccess.denied;
      if (!granted) {
        _catalog.clear();
        notifyListeners();
        return;
      }
      _scanning = true;
      notifyListeners();
      await _catalog.rescan(_lock);
      _byIdCache = null;
      await _moveLibraryToDevice();
    } catch (error, stack) {
      reportStorageError(error, stack);
    } finally {
      _scanning = false;
      notifyListeners();
    }
    _readForFilter();
  }

  /// "Light/Dark" needs the markup of every phone file to decide.
  void _readForFilter() {
    if (_filter == GalleryFilter.adaptive) unawaited(loadAllDeviceContent());
  }

  /// Turns every library document into a real file. One that cannot be moved
  /// stays in the app and is tried again on the next refresh.
  Future<void> _moveLibraryToDevice() async {
    // Last first: if the dates cannot be kept, the order still is.
    for (final document in _documents.reversed.toList()) {
      try {
        await _lock.run(() => _migrator.move(document.id, _documents));
        notifyListeners();
      } catch (error, stack) {
        reportStorageError(error, stack);
      }
    }
  }

  /// Reads the markup of a phone file (a no-op for library documents and
  /// files already read). Files that are not valid SVGs disappear from the
  /// list, as the scan only peeks at the first bytes.
  Future<void> ensureContent(SvgDocument document) => _ensureContent(document, notify: true);

  Future<void> _ensureContent(SvgDocument document, {required bool notify}) async {
    if (!document.isOnDevice) return;
    if (await _catalog.load(document)) {
      _byIdCache = null;
      if (notify) notifyListeners();
    }
  }

  /// Reads every phone file that is still unread, notifying in batches so
  /// the grid fills in without a rebuild per file.
  /// Calls made while a load is running share it.
  Future<void> loadAllDeviceContent() => _bulkLoad ??= _loadAllContent().whenComplete(() {
    _bulkLoad = null;
  });

  Future<void> _loadAllContent() async {
    try {
      final tried = <String>{};
      // The list may change on the way: go on until nothing new is left.
      while (true) {
        final next = _catalog.documents
            .where((doc) => !_cache.has(doc.id) && !tried.contains(doc.id))
            .firstOrNull;
        if (next == null) break;
        tried.add(next.id);
        await _ensureContent(next, notify: false);
        if (tried.length % 25 == 0) notifyListeners();
      }
    } finally {
      notifyListeners();
    }
  }

  // --------------------------------------------------------------- library

  Future<void> toggleFavorite(SvgDocument document) =>
      _replace(document, (doc) => doc.copyWith(isFavorite: !doc.isFavorite));

  Future<void> markOpened(SvgDocument document) =>
      _replace(document, (doc) => doc.copyWith(lastOpenedAt: _repository.now()));

  /// Renames the document; for a phone file this renames the real file.
  /// Returns null when a phone file could not be renamed (name taken).
  Future<SvgDocument?> rename(SvgDocument document, String name) =>
      _lock.run(() => _rename(byId(document.id) ?? document, name));

  Future<SvgDocument?> _rename(SvgDocument document, String name) async {
    final normalized = SvgDocument.normalizeName(name);
    if (normalized == document.name) return document;
    if (document.isOnDevice) {
      final newPath = await _catalog.rename(document, normalized);
      if (newPath == null) return null;
      return _replace(document, (doc) => doc.copyWith(name: normalized, sourcePath: newPath));
    }
    return _replace(document, (doc) => doc.copyWith(name: _uniqueName(normalized)));
  }

  /// Folder of the phone's storage for copies and for the demos.
  static const deviceCopiesFolder = DeviceCatalog.copiesFolder;

  /// Makes a copy that can be edited without touching the original. With
  /// access to the phone's files the copy is a new file in
  /// [deviceCopiesFolder]; without access,
  /// or when that fails, it is a new library document next to the original.
  /// Null when the original could not be read.
  Future<SvgDocument?> duplicate(SvgDocument document) async {
    // A phone file's markup is read on demand.
    await ensureContent(document);
    if (!hasContent(document) || isUnreadable(document)) return null;
    final content = contentOf(document);
    final onPhone = await _duplicateToDevice(document, content);
    if (onPhone != null) return onPhone;
    final copy = await _repository.create(_uniqueName(document.name), content);
    _cache[copy.id] = content;
    final index = _documents.indexWhere((doc) => doc.id == document.id);
    _documents.insert(index == -1 ? 0 : index + 1, copy);
    await _persist();
    return copy;
  }

  Future<SvgDocument?> _duplicateToDevice(SvgDocument original, String content) async {
    if (_access != DeviceAccess.granted) return null;
    final copy = await _lock.run(() async {
      try {
        final path = await _catalog.create(original.name, content);
        return path == null ? null : _catalog.addCreated(path, content);
      } catch (error, stack) {
        reportStorageError(error, stack);
        return null;
      }
    });
    if (copy == null) return null;
    notifyListeners();
    return copy;
  }

  /// Deletes the document: a library document leaves the gallery, a phone
  /// file is **permanently deleted from the phone**. Returns false when a
  /// phone file could not be deleted.
  Future<bool> delete(SvgDocument document) async {
    final done = await _deleteOne(document);
    if (done) {
      await _catalog.saveMeta();
      await _persist();
    }
    return done;
  }

  /// Deletes several documents; failures do not stop the others.
  Future<DeleteReport> deleteMany(Iterable<SvgDocument> documents) async {
    var deleted = 0;
    var failed = 0;
    for (final document in documents.toList()) {
      if (await _deleteOne(document)) {
        deleted++;
      } else {
        failed++;
      }
    }
    if (deleted > 0) {
      await _catalog.saveMeta();
      await _persist();
    }
    return (deleted: deleted, failed: failed);
  }

  Future<bool> _deleteOne(SvgDocument document) =>
      _lock.run(() => _deleteCurrent(byId(document.id) ?? document));

  Future<bool> _deleteCurrent(SvgDocument document) async {
    if (document.isOnDevice) {
      if (!await _catalog.delete(document)) return false;
    } else {
      _documents.removeWhere((doc) => doc.id == document.id);
      await _repository.delete(document);
    }
    _byIdCache = null;
    _cache.remove(document.id);
    return true;
  }

  /// Saves edited markup (keeping a backup of the previous version when
  /// [backup] is true) and returns the updated document. For a phone file
  /// this overwrites the original; it throws if the file cannot be written.
  Future<SvgDocument> save(SvgDocument document, String content, {bool backup = false}) =>
      _lock.run(() => _save(document, content, backup: backup));

  Future<SvgDocument> _save(SvgDocument document, String content, {required bool backup}) async {
    final current = byId(document.id) ?? document;
    if (current.isOnDevice) {
      final previous = _cache[current.id];
      if (backup && previous != null && previous != content) {
        await _repository.writeBackup(current.id, previous);
      }
      if (!await _catalog.write(current, content)) {
        throw StateError('Could not write ${current.name}');
      }
      final updated = current.copyWith(
        sizeBytes: utf8Length(content),
        modifiedAt: _repository.now(),
      );
      _cache[current.id] = content;
      await _replace(current, (_) => updated);
      return updated;
    }
    final updated = await _repository.save(
      current,
      content,
      previous: _cache[document.id],
      backup: backup,
    );
    _cache[document.id] = content;
    await _replace(current, (_) => updated);
    return updated;
  }

  /// Brings back the bundled demos that are missing, as files on the phone
  /// when access allows.
  Future<void> restoreDemos() async {
    final added = await _repository.restoreDemos(_documents, skipExisting: true);
    for (final entry in added) {
      _cache[entry.document.id] = entry.content;
    }
    _documents.insertAll(0, added.map((entry) => entry.document));
    notifyListeners();
    // One already running may be past the step that moves them.
    await _refresh;
    await refreshDevice();
  }

  Future<({int library, int backups})> usage() => _repository.usage();

  Future<void> clearBackups() => _repository.clearBackups();

  Future<SvgDocument?> _replace(
    SvgDocument document,
    SvgDocument Function(SvgDocument current) update,
  ) async {
    final index = _documents.indexWhere((doc) => doc.id == document.id);
    if (index != -1) {
      final updated = update(_documents[index]);
      _documents[index] = updated;
      await _persist();
      return updated;
    }
    final updated = _catalog.update(document.id, update);
    if (updated == null) return null;
    notifyListeners();
    await _catalog.saveMeta();
    return updated;
  }

  /// Writes the library index. Phone files are not part of it.
  Future<void> _persist() async {
    notifyListeners();
    try {
      await _repository.writeIndex(_documents);
    } catch (error, stack) {
      reportStorageError(error, stack);
    }
  }

  /// [name] or `name-2.svg`, `name-3.svg`... when already taken.
  String _uniqueName(String name) {
    final normalized = SvgDocument.normalizeName(name);
    final taken = _documents.map((doc) => doc.name.toLowerCase()).toSet();
    if (!taken.contains(normalized.toLowerCase())) return normalized;
    final base = normalized.substring(0, normalized.length - 4);
    var counter = 2;
    while (taken.contains('$base-$counter.svg'.toLowerCase())) {
      counter++;
    }
    return '$base-$counter.svg';
  }
}
