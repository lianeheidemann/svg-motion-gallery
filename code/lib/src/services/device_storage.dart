import 'dart:convert';

/// Files above this size are ignored: they are not icons or illustrations
/// and would be slow to render.
const maxDeviceSvgBytes = 5 * 1024 * 1024;

/// How much of a file the scan reads to confirm it is an SVG.
const deviceSvgHeadBytes = 1024;

/// Whether the first bytes of a file look like an SVG.
bool looksLikeSvg(List<int> head) => latin1.decode(head).toLowerCase().contains('<svg');

/// Whether a file with this [content] would be found by [DeviceStorage.scan].
bool isListableSvg(String content) {
  final bytes = utf8.encode(content);
  return bytes.length <= maxDeviceSvgBytes && looksLikeSvg(bytes.take(deviceSvgHeadBytes).toList());
}

/// An `.svg` found on the phone's storage. The markup is read on demand.
class DeviceSvgEntry {
  const DeviceSvgEntry({
    required this.path,
    required this.name,
    required this.sizeBytes,
    required this.modified,
  });

  final String path;
  final String name;
  final int sizeBytes;
  final DateTime modified;
}

/// Whether the gallery may list files stored on the phone.
enum DeviceAccess {
  /// There is no shared storage to read (anything but Android).
  unsupported,

  /// Supported, but not checked yet.
  unknown,

  /// Supported, but the user has not allowed file access.
  denied,

  /// Allowed: files can be listed, read, changed and deleted.
  granted,
}

/// Reads and changes `.svg` files on the phone's shared storage.
///
/// Implementations: Android (`device_storage_io.dart`), none
/// ([UnsupportedDeviceStorage]) and memory (`device_storage_memory.dart`, for
/// tests).
abstract interface class DeviceStorage {
  /// False where the platform cannot expose shared storage at all.
  bool get isSupported;

  Future<bool> hasAccess();

  /// Sends the user to the system screen where file access is allowed.
  Future<void> requestAccess();

  /// Every readable `.svg`, newest first (metadata only).
  Future<List<DeviceSvgEntry>> scan();

  /// The markup of [path], or null when it cannot be read.
  Future<String?> read(String path);

  /// Overwrites an existing `.svg`. Returns false when it could not be saved.
  Future<bool> write(String path, String content);

  /// Creates a new `.svg` named after [name] in [folder] (made if missing) of
  /// the phone's main storage, never overwriting: when the name is taken it
  /// gets `-2`, `-3`... A copy always gets a number; with [keepName] the plain
  /// name is used when it is free. [modified] sets the file's date (best
  /// effort). Returns the new path, or null when it could not be saved.
  Future<String?> create(
    String folder,
    String name,
    String content, {
    bool keepName = false,
    DateTime? modified,
  });

  /// Renames [path] inside its folder and returns the new path, or null when
  /// it failed (for example because the name is already taken).
  Future<String?> rename(String path, String newName);

  /// Permanently deletes an `.svg`. Returns true when the file is gone.
  Future<bool> delete(String path);
}

/// Storage for platforms that cannot list the phone's files.
class UnsupportedDeviceStorage implements DeviceStorage {
  const UnsupportedDeviceStorage();

  @override
  bool get isSupported => false;

  @override
  Future<bool> hasAccess() async => false;

  @override
  Future<void> requestAccess() async {}

  @override
  Future<List<DeviceSvgEntry>> scan() async => const [];

  @override
  Future<String?> read(String path) async => null;

  @override
  Future<bool> write(String path, String content) async => false;

  @override
  Future<String?> create(
    String folder,
    String name,
    String content, {
    bool keepName = false,
    DateTime? modified,
  }) async => null;

  @override
  Future<String?> rename(String path, String newName) async => null;

  @override
  Future<bool> delete(String path) async => false;
}
