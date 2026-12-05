import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/player_profile.dart';
import 'save_backend.dart';

/// Loads and saves the player profile through a platform [SaveBackend].
///
/// Saves are serialized (never two writes at once) and can be debounced.
/// On load, the first candidate that parses wins (main, then backup); if
/// none do — first install or corruption — a fresh profile is returned.
class StorageService {
  StorageService({SaveBackend? backend}) : _backend = backend ?? SaveBackend.platformDefault();

  final SaveBackend _backend;
  Future<void> _writeChain = Future.value();
  Timer? _debounce;
  PlayerProfile? _pending;

  Future<PlayerProfile> load() async {
    for (final text in await _backend.readCandidates()) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map<String, dynamic>) return PlayerProfile.fromJson(decoded);
      } catch (e) {
        debugPrint('StorageService: skipping unreadable save: $e');
      }
    }
    return PlayerProfile();
  }

  /// Saves soon, coalescing bursts of changes (e.g. many shop taps).
  void scheduleSave(PlayerProfile profile, {Duration delay = const Duration(milliseconds: 400)}) {
    _debounce?.cancel();
    _pending = profile;
    _debounce = Timer(delay, () => save(profile));
  }

  /// Serialized save. Concurrent calls are queued.
  Future<void> save(PlayerProfile profile) {
    _debounce?.cancel();
    _pending = null;
    final json = jsonEncode(profile.toJson());
    _writeChain = _writeChain.then((_) => _backend.write(json)).catchError((Object e) {
      debugPrint('StorageService: save failed: $e');
    });
    return _writeChain;
  }

  /// Writes any debounced save immediately and waits for all writes.
  Future<void> flush() async {
    final pending = _pending;
    if ((_debounce?.isActive ?? false) && pending != null) {
      await save(pending);
    }
    await _writeChain;
  }
}
