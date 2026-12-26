import 'device_storage.dart';

/// In-memory [DeviceStorage] that stands in for a phone in tests.
class MemoryDeviceStorage implements DeviceStorage {
  MemoryDeviceStorage({this.supported = true, this.granted = false, this.grantOnRequest = true});

  final bool supported;

  /// Whether file access is currently allowed.
  bool granted;

  /// Simulates the user flipping the switch on the system screen.
  bool grantOnRequest;

  /// How many times [requestAccess] was called.
  int requestCount = 0;

  /// Paths whose deletion fails (read-only files, revoked permission...).
  final failDeletes = <String>{};

  /// Paths that are listed but cannot be read.
  final failReads = <String>{};

  /// Runs before each [write] goes through, to act while a file is saved.
  Future<void> Function()? onWrite;

  /// Simulates a full or read-only storage: [create] fails.
  bool failCreates = false;

  final _files = <String, ({String content, DateTime modified})>{};

  Iterable<String> get paths => _files.keys;

  bool contains(String path) => _files.containsKey(path);

  String? contentAt(String path) => _files[path]?.content;

  void addFile(String path, String content, {DateTime? modified}) {
    _files[path] = (content: content, modified: modified ?? DateTime.now());
  }

  @override
  bool get isSupported => supported;

  @override
  Future<bool> hasAccess() async => supported && granted;

  @override
  Future<void> requestAccess() async {
    requestCount++;
    if (grantOnRequest) granted = true;
  }

  @override
  Future<List<DeviceSvgEntry>> scan() async {
    if (!granted) return const [];
    final entries = [
      for (final entry in _files.entries)
        DeviceSvgEntry(
          path: entry.key,
          name: entry.key.substring(entry.key.lastIndexOf('/') + 1),
          sizeBytes: entry.value.content.length,
          modified: entry.value.modified,
        ),
    ]..sort((a, b) => b.modified.compareTo(a.modified));
    return entries;
  }

  @override
  Future<String?> read(String path) async =>
      granted && !failReads.contains(path) ? _files[path]?.content : null;

  @override
  Future<bool> write(String path, String content) async {
    await onWrite?.call();
    if (!granted || !_files.containsKey(path)) return false;
    _files[path] = (content: content, modified: DateTime.now());
    return true;
  }

  /// Where [create] puts files: the phone's main storage.
  static const mainRoot = '/storage/emulated/0';

  @override
  Future<String?> create(
    String folder,
    String name,
    String content, {
    bool keepName = false,
    DateTime? modified,
  }) async {
    if (!granted || failCreates || !name.toLowerCase().endsWith('.svg')) return null;
    final base = name.substring(0, name.length - 4);
    var counter = 2;
    var path = '$mainRoot/$folder/${keepName ? base : '$base-${counter++}'}.svg';
    while (_files.containsKey(path)) {
      path = '$mainRoot/$folder/$base-${counter++}.svg';
    }
    addFile(path, content, modified: modified);
    return path;
  }

  @override
  Future<String?> rename(String path, String newName) async {
    if (!granted || !_files.containsKey(path)) return null;
    final target = '${path.substring(0, path.lastIndexOf('/'))}/$newName';
    if (target != path && _files.containsKey(target)) return null;
    final file = _files.remove(path)!;
    _files[target] = file;
    return target;
  }

  @override
  Future<bool> delete(String path) async {
    if (!granted || failDeletes.contains(path)) return false;
    _files.remove(path);
    return true;
  }
}
