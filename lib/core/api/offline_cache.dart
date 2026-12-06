import 'dart:convert';
import 'dart:typed_data';

import 'package:mally_vault/mally_vault.dart';

/// Where sealed copies rest (the phone's vault; memory in tests).
abstract interface class OfflineStore {
  Future<Uint8List?> read(String name);
  Future<void> write(String name, Uint8List data);
  Future<void> clear();
}

/// AES-256-GCM under an Android Keystore key, out of backups (packages/mally_vault).
class VaultOfflineStore implements OfflineStore {
  const VaultOfflineStore();

  @override
  Future<Uint8List?> read(String name) => MallyVault.read(name);

  @override
  Future<void> write(String name, Uint8List data) => MallyVault.write(name, data, keep: OfflineCache.maxEntries);

  @override
  Future<void> clear() => MallyVault.clear();
}

/// Tests: kept in memory only.
class MemoryOfflineStore implements OfflineStore {
  final Map<String, Uint8List> files = {};

  @override
  Future<Uint8List?> read(String name) async => files[name];

  @override
  Future<void> write(String name, Uint8List data) async => files[name] = data;

  @override
  Future<void> clear() async => files.clear();
}

/// A copy the app saved earlier, shown while the server cannot be reached.
class OfflineCopy {
  const OfflineCopy(this.data, this.savedAt);

  final Object? data;
  final DateTime savedAt;
}

/// The encrypted offline read-only copy: the last answer of every read the
/// app made (GET), sealed on the phone, shown when the server cannot be
/// reached. Never sign-in, security, AI or admin answers. One account's copy
/// at a time: it is wiped on signing out, on an expired session and on every
/// new sign-in. Nothing is ever written from it back to the server.
class OfflineCache {
  OfflineCache(this._store);

  final OfflineStore _store;

  /// Bumped by every wipe: a read still in flight when the account changes never lands in the copy.
  int _generation = 0;
  int get generation => _generation;

  static const maxEntries = 400;

  /// Larger answers are not kept (a long export-like list).
  static const maxBytes = 1024 * 1024;

  static const _never = ['/auth/', '/account/sessions', '/account/security', '/account/mfa', '/account/password', '/account/delete', '/mfa', '/admin', '/ai/', '/push/', '/oauth', '/mcp'];

  /// Reads whose answers may be kept: everything but sign-in, security, AI, admin and device settings —
  /// except who is signed in (`/auth/session`), so the app opens offline.
  static bool cacheable(String path) => path == '/auth/session' || !_never.any(path.startsWith);

  /// The file name of a read: its path and query, hashed (the query's dates and ids stay inside the sealed file).
  static String nameFor(String path, Map<String, String>? query) {
    final keys = (query?.keys.toList() ?? <String>[])..sort();
    final text = '$path?${keys.map((k) => '$k=${query![k]}').join('&')}';
    // FNV-1a, 64 bits, twice with different seeds: a file name, not a secret.
    String fnv(int seed) {
      var h = seed;
      for (final b in utf8.encode(text)) {
        h ^= b;
        h = (h * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
      }
      // Two unsigned 32-bit halves: a Dart int is signed, and the vault takes lowercase hex only.
      return ((h >> 32) & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0') + (h & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0');
    }

    return '${fnv(0xcbf29ce484222325)}${fnv(0x84222325cbf29ce4)}';
  }

  Future<void> put(String name, Object? data, {required int generation, DateTime? at}) async {
    if (generation != _generation) return;
    final bytes = utf8.encode(jsonEncode({'savedAt': (at ?? DateTime.now()).toUtc().toIso8601String(), 'data': data}));
    if (bytes.length > maxBytes) return;
    try {
      await _store.write(name, Uint8List.fromList(bytes));
    } catch (_) {
      // The copy is a convenience: a failed write never fails the read.
    }
  }

  Future<OfflineCopy?> get(String name) async {
    try {
      final bytes = await _store.read(name);
      if (bytes == null) return null;
      final j = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      return OfflineCopy(j['data'], DateTime.parse(j['savedAt'] as String).toLocal());
    } catch (_) {
      return null;
    }
  }

  /// Signing out, an expired session, a new sign-in: the whole copy goes.
  Future<void> clear() async {
    _generation++;
    try {
      await _store.clear();
    } catch (_) {}
  }
}
