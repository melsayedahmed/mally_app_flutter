import 'package:flutter/services.dart';

/// The phone's own unlock prompt (Android BiometricPrompt, iOS LocalAuthentication): fingerprint or face, with the
/// phone's screen lock (PIN, pattern, password) as the fallback, so a finger that isn't read never locks anyone out.
/// Nothing is stored by the plugin and nothing leaves the phone: the answer is only "the owner unlocked it" or not.
class MallyLock {
  MallyLock._();

  static const _channel = MethodChannel('app.mali/lock');

  /// Whether the phone can ask: a screen lock is set (fingerprints and faces are only offered on top of one).
  static Future<bool> available() async => await _channel.invokeMethod<bool>('available') ?? false;

  /// Shows the prompt; true once the owner unlocked, false when cancelled or refused.
  static Future<bool> authenticate({required String title, required String subtitle}) async =>
      await _channel.invokeMethod<bool>('authenticate', {'title': title, 'subtitle': subtitle}) ?? false;
}
