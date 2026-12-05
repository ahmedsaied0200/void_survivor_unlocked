import 'save_backend_stub.dart'
    if (dart.library.io) 'save_backend_io.dart'
    if (dart.library.js_interop) 'save_backend_web.dart' as platform;

/// Platform-specific raw storage for the serialized profile.
///
/// Mobile/desktop: atomic file writes with a backup copy.
/// Web: browser localStorage (main + backup keys).
abstract class SaveBackend {
  /// Saved documents in priority order (main first, then backup).
  /// Missing or unreadable entries are skipped.
  Future<List<String>> readCandidates();

  /// Persists [json] so that an interrupted write never destroys the
  /// previous good save.
  Future<void> write(String json);

  /// The default backend for the current platform.
  static SaveBackend platformDefault() => platform.createBackend();
}
