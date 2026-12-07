import 'package:flutter/services.dart';

/// Mally's sealed files on the phone: AES-256-GCM under a key held by the phone
/// (Android Keystore; iOS Keychain, this device only), out of backups. Names are short lowercase hex.
class MallyVault {
  MallyVault._();

  static const _channel = MethodChannel('app.mali/vault');

  /// Seals and saves [data] as [name], keeping at most [keep] files (oldest dropped).
  static Future<void> write(String name, Uint8List data, {int keep = 400}) => _channel.invokeMethod<void>('write', {'name': name, 'data': data, 'keep': keep});

  /// The opened file, or null (missing, tampered, or its key is gone).
  static Future<Uint8List?> read(String name) => _channel.invokeMethod<Uint8List>('read', {'name': name});

  /// Deletes every file.
  static Future<void> clear() => _channel.invokeMethod<void>('clear');
}
