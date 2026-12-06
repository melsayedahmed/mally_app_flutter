import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The cookies the API sets (the session `pfm_session`, the known device
/// `pfm_device`), kept the way a browser keeps them: by name, with their path,
/// removed when the server expires them (`Max-Age=0`). Only this API's cookies
/// ever land here — the app talks to one server.
class CookieStore {
  CookieStore(this._persistence);

  final CookiePersistence _persistence;
  Map<String, _Cookie>? _cookies;

  Future<Map<String, _Cookie>> _load() async {
    if (_cookies != null) return _cookies!;
    final saved = await _persistence.read();
    final now = DateTime.now();
    return _cookies = {
      for (final e in saved.entries)
        if (_Cookie.fromJson(e.value) case final c? when c.expires == null || c.expires!.isAfter(now)) e.key: c,
    };
  }

  /// `Cookie:` header for a request to [path] (a cookie with Path=/api/auth goes only under it).
  Future<String> headerFor(String path) async {
    final cookies = await _load();
    final now = DateTime.now();
    return [
      for (final e in cookies.entries)
        if (path.startsWith(e.value.path) && (e.value.expires == null || e.value.expires!.isAfter(now))) '${e.key}=${e.value.value}',
    ].join('; ');
  }

  /// Takes in a response's `Set-Cookie` headers.
  Future<void> absorb(List<String> headers) async {
    if (headers.isEmpty) return;
    final cookies = await _load();
    for (final header in headers) {
      final parts = header.split(';');
      final eq = parts.first.indexOf('=');
      if (eq <= 0) continue;
      final name = parts.first.substring(0, eq).trim();
      final value = parts.first.substring(eq + 1).trim();
      var path = '/';
      DateTime? expires;
      for (final attr in parts.skip(1)) {
        final i = attr.indexOf('=');
        final key = (i < 0 ? attr : attr.substring(0, i)).trim().toLowerCase();
        final v = i < 0 ? '' : attr.substring(i + 1).trim();
        if (key == 'path' && v.isNotEmpty) path = v;
        if (key == 'max-age') expires = DateTime.now().add(Duration(seconds: int.tryParse(v) ?? 0));
      }
      if (value.isEmpty || (expires != null && !expires.isAfter(DateTime.now()))) {
        cookies.remove(name);
      } else {
        cookies[name] = _Cookie(value, path, expires);
      }
    }
    await _persistence.write({for (final e in cookies.entries) e.key: e.value.toJson()});
  }

  /// Signing out on this phone: the session goes; the known-device mark stays (as in a browser).
  Future<void> clearSession() async {
    final cookies = await _load();
    cookies.remove('pfm_session');
    await _persistence.write({for (final e in cookies.entries) e.key: e.value.toJson()});
  }

  Future<bool> get hasSession async => (await _load()).containsKey('pfm_session');
}

class _Cookie {
  const _Cookie(this.value, this.path, this.expires);

  final String value;
  final String path;
  final DateTime? expires;

  String toJson() => jsonEncode({'v': value, 'p': path, if (expires != null) 'e': expires!.toIso8601String()});

  static _Cookie? fromJson(String raw) {
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return _Cookie(m['v'] as String, m['p'] as String? ?? '/', m['e'] == null ? null : DateTime.parse(m['e'] as String));
    } catch (_) {
      return null;
    }
  }
}

/// Where the cookies rest between launches.
abstract interface class CookiePersistence {
  Future<Map<String, String>> read();
  Future<void> write(Map<String, String> cookies);
}

/// Encrypted with the Android Keystore (flutter_secure_storage), one entry.
class SecureCookiePersistence implements CookiePersistence {
  const SecureCookiePersistence();

  static const _storage = FlutterSecureStorage();
  static const _key = 'mally.api.cookies';

  @override
  Future<Map<String, String>> read() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return {};
      return (jsonDecode(raw) as Map<String, dynamic>).map((k, v) => MapEntry(k, v as String));
    } catch (_) {
      return {};
    }
  }

  @override
  Future<void> write(Map<String, String> cookies) => _storage.write(key: _key, value: jsonEncode(cookies));
}

/// Tests: kept in memory only.
class MemoryCookiePersistence implements CookiePersistence {
  final Map<String, String> saved = {};

  @override
  Future<Map<String, String>> read() async => Map.of(saved);

  @override
  Future<void> write(Map<String, String> cookies) async => saved
    ..clear()
    ..addAll(cookies);
}
