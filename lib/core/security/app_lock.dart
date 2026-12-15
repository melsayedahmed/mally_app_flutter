import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:mally_lock/mally_lock.dart';
import 'package:material_ui/material_ui.dart';

/// «قفل التطبيق»: when the user turns it on, Mally opens only after the phone's own prompt (fingerprint or face, the
/// screen lock as the fallback) — on start, and when it comes back after [grace] in the background (a share sheet,
/// a file picker or the prompt itself never lock it). Off by default, kept on this phone only (secure storage), and
/// turned off by its switch or by signing out from the lock screen. Nothing about the finger ever reaches the app.
class AppLock {
  AppLock({
    Future<bool> Function()? available,
    Future<bool> Function(String title, String subtitle)? authenticate,
    Future<String?> Function()? readFlag,
    Future<void> Function(bool on)? writeFlag,
    DateTime Function()? clock,
    this.grace = const Duration(minutes: 1),
  })  : _available = available ?? _platformAvailable,
        _authenticate = authenticate ?? ((t, s) => MallyLock.authenticate(title: t, subtitle: s)),
        _readFlag = readFlag ?? (() => _storage.read(key: _key)),
        _writeFlag = writeFlag ?? ((on) => on ? _storage.write(key: _key, value: '1') : _storage.delete(key: _key)),
        _clock = clock ?? DateTime.now;

  static final instance = AppLock();

  static const _storage = FlutterSecureStorage();
  static const _key = 'app_lock_v1';

  final Future<bool> Function() _available;
  final Future<bool> Function(String title, String subtitle) _authenticate;
  final Future<String?> Function() _readFlag;
  final Future<void> Function(bool on) _writeFlag;
  final DateTime Function() _clock;

  /// Time in the background after which coming back asks again.
  final Duration grace;

  /// The switch in «الإعدادات».
  final enabled = ValueNotifier<bool>(false);

  /// Whether the lock screen covers the app right now.
  final locked = ValueNotifier<bool>(false);

  bool _loaded = false;
  bool _prompting = false;
  DateTime? _leftAt;

  static Future<bool> _platformAvailable() async {
    try {
      return await MallyLock.available();
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Reads the switch once at start: on means the app opens locked. The app starts on its splash (the session is
  /// checked first), so it locks before any record can show.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    String? flag;
    try {
      flag = await _readFlag();
    } catch (_) {
      flag = null;
    }
    enabled.value = flag == '1';
    if (enabled.value) locked.value = true;
  }

  /// Whether the phone can ask (a screen lock is set).
  Future<bool> available() => _available();

  Future<bool> _ask(String title, String subtitle) async {
    if (_prompting) return false;
    _prompting = true;
    try {
      return await _authenticate(title, subtitle);
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } finally {
      _prompting = false;
      // The prompt itself sends the app to the background on some phones: that never counts as leaving it.
      _leftAt = null;
    }
  }

  /// The lock screen's prompt; true once unlocked.
  Future<bool> unlock({required String title, required String subtitle}) async {
    if (!locked.value) return true;
    final ok = await _ask(title, subtitle);
    if (ok) locked.value = false;
    return ok;
  }

  /// Turning the switch on: only after the prompt succeeds, so the user knows it works before it locks anything.
  /// Returns null when on, else why not: 'unavailable' (no screen lock on the phone) or 'cancelled'.
  Future<String?> turnOn({required String title, required String subtitle}) async {
    if (!await _available()) return 'unavailable';
    if (!await _ask(title, subtitle)) return 'cancelled';
    await _writeFlag(true);
    enabled.value = true;
    return null;
  }

  /// Turning the switch off (or signing out from the lock screen).
  Future<void> turnOff() async {
    await _writeFlag(false);
    enabled.value = false;
    locked.value = false;
  }

  /// The app went to the background.
  void left() {
    if (!_prompting) _leftAt ??= _clock();
  }

  /// The app came back: locked again after [grace] away.
  void returned() {
    final at = _leftAt;
    _leftAt = null;
    if (enabled.value && at != null && _clock().difference(at) >= grace) locked.value = true;
  }
}

/// Watches the app going to the background and back for [AppLock].
class AppLockObserver with WidgetsBindingObserver {
  AppLockObserver(this.lock);

  final AppLock lock;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        lock.left();
      case AppLifecycleState.resumed:
        lock.returned();
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }
}
