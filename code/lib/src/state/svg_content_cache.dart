import 'package:svg_core/svg_core.dart';

/// The markup read so far and what was worked out from it, by document id.
class SvgContentCache {
  final _contents = <String, String>{};
  final _metadata = <String, SvgMetadata>{};

  bool has(String id) => _contents.containsKey(id);

  String? operator [](String id) => _contents[id];

  void operator []=(String id, String content) {
    _contents[id] = content;
    _metadata.remove(id);
  }

  void remove(String id) {
    _contents.remove(id);
    _metadata.remove(id);
  }

  void clear() {
    _contents.clear();
    _metadata.clear();
  }

  SvgMetadata metadataOf(String id) => _metadata[id] ??= SvgMetadata.parse(_contents[id] ?? '');
}
