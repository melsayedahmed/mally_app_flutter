import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:mally_notify/mally_notify.dart';

import '../../app/repositories.dart' show apiBaseUrl;
import '../api/api_client.dart';
import '../api/cookie_store.dart';
import '../api/json.dart';

/// Notices on the phone, outside the app, like a messaging app (Firebase
/// Cloud Messaging → the app → the phone's notification shade).
///
/// The server's wake carries no text (lib/fcm.ts on the API): on a wake —
/// even with the app closed — the app asks the API, with its own session,
/// for the unread notifications it has not shown yet and shows each one
/// (banner, sound, lock screen). A tap opens the app on that notice.
///
/// Firebase is configured at build time (`--dart-define-from-file=firebase.json`,
/// the values of the project's google-services.json); without it, this is off.
class AppPush {
  AppPush._();

  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

  static FirebaseOptions? get options =>
      _apiKey.isEmpty || _appId.isEmpty || _senderId.isEmpty || _projectId.isEmpty ? null : const FirebaseOptions(apiKey: _apiKey, appId: _appId, messagingSenderId: _senderId, projectId: _projectId);

  /// Built with Firebase settings, on Android.
  static bool get available => options != null && !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static const _storage = FlutterSecureStorage();
  static const _lastShownKey = 'mally.push.lastShown';

  static String? _token;
  static StreamSubscription<String>? _refresh;
  static StreamSubscription<RemoteMessage>? _foreground;

  static Future<void> _initFirebase() async {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: options);
  }

  /// Called at launch (before runApp): the background wake handler.
  static Future<void> setUp() async {
    if (!available) return;
    try {
      await _initFirebase();
      FirebaseMessaging.onBackgroundMessage(appPushBackground);
    } catch (e) {
      debugPrint('AppPush: Firebase not started ($e)');
    }
  }

  /// Signed in: ask the phone's permission, register this phone with the API, show notices from now on.
  /// [onNew] runs when notices arrive while the app is open (the bell's badge); [open] handles a tap.
  static Future<void> start(ApiClient api, {required VoidCallback onNew, required void Function(OpenedNotice notice) open}) async {
    if (!available) return;
    MallyNotify.onOpened(open);
    try {
      await _initFirebase();
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      // The classic registration token on purpose: the server sends with FCM HTTP v1 (messages:send to a token);
      // register()/onRegistered give an installation id for the newer direct send instead.
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (token == null) return;
      // Only what arrives from now on: notices already unread when the phone registers are in the app's bell.
      if (await _storage.read(key: _lastShownKey) == null) await _storage.write(key: _lastShownKey, value: '${await _newestUnreadId(api)}');
      await _register(api, token);
      await _refresh?.cancel();
      // ignore: deprecated_member_use
      _refresh = messaging.onTokenRefresh.listen((t) => _register(api, t).catchError((_) {}));
      await _foreground?.cancel();
      _foreground = FirebaseMessaging.onMessage.listen((m) async {
        await showNewNotices(api, test: m.data['kind'] == 'test');
        onNew();
      });
      final launch = await MallyNotify.takeLaunch();
      if (launch != null) open(launch);
    } catch (e) {
      debugPrint('AppPush: not started ($e)');
    }
  }

  static Future<void> _register(ApiClient api, String token) async {
    _token = token;
    await api.post('/push/mobile', {'token': token, 'platform': 'android'});
  }

  /// Signing out: this phone stops receiving this account's notices, and the shown ones go.
  static Future<void> stop(ApiClient api) async {
    await _refresh?.cancel();
    await _foreground?.cancel();
    _refresh = _foreground = null;
    if (!available) return;
    MallyNotify.onOpened(null);
    try {
      // ignore: deprecated_member_use
      final token = _token ?? await FirebaseMessaging.instance.getToken();
      if (token != null) await api.delete('/push/mobile', {'token': token});
    } catch (_) {
      // Signed out on the phone regardless; the server drops tokens Firebase no longer knows.
    }
    try {
      await _storage.delete(key: _lastShownKey);
      await MallyNotify.cancelAll();
    } catch (_) {}
  }

  /// Asks the phone to send a test wake to itself (through the server).
  static Future<void> sendTest(ApiClient api) => api.post('/push/mobile/test');

  static Future<int> _newestUnreadId(ApiClient api) async {
    final j = await api.get('/notifications', query: {'status': 'unread', 'limit': 1}) as Json;
    final items = j.list('items');
    return items.isEmpty ? 0 : items.first['id'] as int;
  }

  /// Shows the unread notices newer than the last one shown (oldest first, at most 5).
  static Future<void> showNewNotices(ApiClient api, {bool test = false}) async {
    if (test) {
      await MallyNotify.show(
        id: 0,
        title: 'مالي',
        body: 'تمام — الإشعارات شغّالة على هذا الموبايل.',
        channelName: 'إشعارات مالي',
        channelDescription: 'تنبيهات حسابك: الميزانيات والتذكيرات والاستحقاقات.',
      );
      return;
    }
    final last = int.tryParse(await _storage.read(key: _lastShownKey) ?? '') ?? 0;
    final j = await api.get('/notifications', query: {'status': 'unread', 'limit': 5}) as Json;
    final fresh = [
      for (final n in j.list('items'))
        if ((n['id'] as int) > last) n,
    ]..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
    for (final n in fresh) {
      await MallyNotify.show(
        id: n['id'] as int,
        title: n['title'] as String,
        body: n['message'] as String,
        url: n['actionUrl'] as String?,
        channelName: 'إشعارات مالي',
        channelDescription: 'تنبيهات حسابك: الميزانيات والتذكيرات والاستحقاقات.',
      );
    }
    if (fresh.isNotEmpty) await _storage.write(key: _lastShownKey, value: '${fresh.last['id']}');
  }
}

/// A wake while the app is in the background or closed (its own isolate): fetch and show.
@pragma('vm:entry-point')
Future<void> appPushBackground(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: AppPush.options);
    final api = ApiClient(baseUrl: Uri.parse(apiBaseUrl), cookies: CookieStore(const SecureCookiePersistence()));
    await AppPush.showNewNotices(api, test: message.data['kind'] == 'test');
  } catch (e) {
    debugPrint('AppPush: background wake failed ($e)');
  }
}
