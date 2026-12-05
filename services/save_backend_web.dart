import 'dart:js_interop';

import 'package:flutter/foundation.dart';

import 'save_backend.dart';

SaveBackend createBackend() => WebSaveBackend();

@JS('localStorage')
external _Storage? get _localStorage;

extension type _Storage(JSObject _) implements JSObject {
  external JSString? getItem(JSString key);
  external void setItem(JSString key, JSString value);
}

/// Browser storage. The previous save is kept under a backup key before
/// each write, mirroring the file backend's safety guarantees.
class WebSaveBackend implements SaveBackend {
  static const _main = 'void_survivor.profile';
  static const _bak = 'void_survivor.profile.bak';

  @override
  Future<List<String>> readCandidates() async {
    final out = <String>[];
    try {
      final s = _localStorage;
      if (s == null) return out;
      for (final k in [_main, _bak]) {
        final v = s.getItem(k.toJS)?.toDart;
        if (v != null) out.add(v);
      }
    } catch (e) {
      // Private mode / blocked storage: start fresh, play still works.
      debugPrint('WebSaveBackend: read failed: $e');
    }
    return out;
  }

  @override
  Future<void> write(String json) async {
    try {
      final s = _localStorage;
      if (s == null) return;
      final prev = s.getItem(_main.toJS);
      if (prev != null) s.setItem(_bak.toJS, prev);
      s.setItem(_main.toJS, json.toJS);
    } catch (e) {
      debugPrint('WebSaveBackend: write failed: $e');
    }
  }
}
