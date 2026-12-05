import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'save_backend.dart';

SaveBackend createBackend() => FileSaveBackend(getApplicationSupportDirectory);

/// Crash-safe file storage.
///
/// Write path: write `profile.tmp` -> flush -> copy the previous file to
/// `profile.bak` -> rename tmp over `profile.json`. A write interrupted at any
/// point leaves either the old or the new file intact.
class FileSaveBackend implements SaveBackend {
  FileSaveBackend(this._dirProvider);

  final Future<Directory> Function() _dirProvider;
  Directory? _dir;

  static const _main = 'profile.json';
  static const _tmp = 'profile.tmp';
  static const _bak = 'profile.bak';

  Future<Directory> _directory() async {
    final d = _dir ??= await _dirProvider();
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  File _file(Directory d, String name) => File('${d.path}${Platform.pathSeparator}$name');

  @override
  Future<List<String>> readCandidates() async {
    final dir = await _directory();
    final out = <String>[];
    for (final name in [_main, _bak]) {
      try {
        final f = _file(dir, name);
        if (await f.exists()) out.add(await f.readAsString());
      } catch (e) {
        debugPrint('FileSaveBackend: failed to read $name: $e');
      }
    }
    return out;
  }

  @override
  Future<void> write(String json) async {
    final dir = await _directory();
    final tmp = _file(dir, _tmp);
    final main = _file(dir, _main);
    final bak = _file(dir, _bak);

    await tmp.writeAsString(json, flush: true);
    if (await main.exists()) {
      try {
        if (await bak.exists()) await bak.delete();
        await main.copy(bak.path);
      } catch (_) {
        // Backup is best-effort.
      }
    }
    await tmp.rename(main.path);
  }
}
