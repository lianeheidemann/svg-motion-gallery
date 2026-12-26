import '../data/svg_document.dart';
import '../data/svg_repository.dart';
import '../data/svg_storage.dart';
import '../services/device_storage.dart';
import 'device_catalog.dart';
import 'svg_content_cache.dart';

/// Turns the documents still kept inside the app into real files on the phone.
class LibraryMigrator {
  LibraryMigrator(this._repository, this._catalog, this._cache);

  final SvgRepository _repository;
  final DeviceCatalog _catalog;
  final SvgContentCache _cache;

  /// Moves the document [id] of [library] to the phone's storage; it leaves
  /// [library] and enters the catalog with the same id, so a screen showing
  /// it keeps working. What cannot be moved stays where it is.
  ///
  /// The copy inside the app is erased only after the file exists and the
  /// index no longer lists it, so an interruption never loses the SVG.
  Future<void> move(String id, List<SvgDocument> library) async {
    SvgDocument? find() => library.where((doc) => doc.id == id).firstOrNull;
    final document = find();
    final content = _cache[id];
    // A file the scan would skip would vanish from the gallery.
    if (document == null || content == null || !isListableSvg(content)) return;
    // Names starting with a dot are hidden files.
    final name = SvgDocument.normalizeName(document.name.replaceFirst(RegExp(r'^\.+'), ''));
    // It may already be there: the app was reinstalled, the samples were
    // restored or a move was interrupted.
    final twin = await _catalog.find(name, content);
    final path =
        twin?.sourcePath ??
        await _catalog.create(name, content, keepName: true, modified: document.modifiedAt);
    // Read again: it may have been opened or favorited meanwhile.
    final current = find();
    if (path == null || current == null) return;
    library.removeWhere((doc) => doc.id == id);
    if (twin == null) {
      _catalog.add(
        current.copyWith(
          name: path.substring(path.lastIndexOf('/') + 1),
          sizeBytes: utf8Length(content),
          sourcePath: path,
        ),
      );
    } else {
      _cache.remove(id);
    }
    _catalog.update(
      twin?.id ?? id,
      (doc) => doc.copyWith(
        isFavorite: doc.isFavorite || current.isFavorite,
        lastOpenedAt: doc.lastOpenedAt ?? current.lastOpenedAt,
      ),
    );
    await _catalog.saveMeta();
    await _repository.writeIndex(library);
    await _repository.delete(current);
  }
}
