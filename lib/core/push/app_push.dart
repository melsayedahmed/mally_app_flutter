import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:mally_notify/mally_notify.dart';

import '../../app/repositories.dart' show apiBaseUrl;
import '../widgets/home_widgets.dart';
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
/// On the iPhone, iOS shows the notice itself (an APNs alert sent by the server for iOS phones):
/// a closed app cannot wake to fetch it the way Android does. A tap opens the app on that notice.
///
/// Firebase is configured at build time (`--dart-define-from-file=firebase.json`,
/// the values of the project's google-services.json and, for the iPhone, GoogleService-Info.plist);
/// without them, this is off.
class AppPush {
  AppPush._();

  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  // The iPhone app's own entries in the same Firebase project (GoogleService-Info.plist: GOOGLE_APP_ID, API_KEY).
  static const _iosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  static const _iosApiKey = String.fromEnvironment('FIREBASE_IOS_API_KEY');
  static const iosBundleId = 'app.mali.mally';

  static bool get _ios => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  static bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static FirebaseOptions? get options {
    if (_senderId.isEmpty || _projectId.isEmpty) return null;
    if (_ios) {
      final apiKey = _iosApiKey.isEmpty ? _apiKey : _iosApiKey;
      return _iosAppId.isEmpty || apiKey.isEmpty ? null : FirebaseOptions(apiKey: apiKey, appId: _iosAppId, messagingSenderId: _senderId, projectId: _projectId, iosBundleId: iosBundleId);
    }
    return _apiKey.isEmpty || _appId.isEmpty ? null : const FirebaseOptions(apiKey: _apiKey, appId: _appId, messagingSenderId: _senderId, projectId: _projectId);
  }

  /// Built with Firebase settings, on Android or the iPhone.
  static bool get available => options != null && (_android || _ios);

  static const _storage = FlutterSecureStorage();
  static const _lastShownKey = 'mally.push.lastShown';

  /// What this phone last registered with the server: «account|token|time». Opening the app registers again
  /// only when the token or the account changed, or a week has passed (the server keeps the token meanwhile;
  /// the weekly one brings back a token it dropped after failed deliveries).
  static const _registeredKey = 'mally.push.registered';
  static const _registerAgainAfter = Duration(days: 7);
  static int _account = 0;

  static String? _token;

  /// Whether this phone is registered with the API for the signed-in account (false until it is, or
  /// after a failed attempt — e.g. signed in while the server did not take phones yet).
  static bool _registered = false;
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
      // The iPhone shows the server's alert itself; only Android wakes the app to fetch and show.
      if (_android) FirebaseMessaging.onBackgroundMessage(appPushBackground);
    } catch (e) {
      debugPrint('AppPush: Firebase not started ($e)');
    }
  }

  /// Signed in: ask the phone's permission, register this phone with the API, show notices from now on.
  /// [onNew] runs when notices arrive while the app is open (the bell's badge); [open] handles a tap.
  static Future<void> start(ApiClient api, {required VoidCallback onNew, required void Function(OpenedNotice notice) open, int account = 0}) async {
    if (!available) return;
    _account = account;
    if (_android) MallyNotify.onOpened(open);
    try {
      await _initFirebase();
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      if (_ios) {
        // Shown as a banner (with sound) while the app is open too, like Android's.
        await messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
      }
      final token = await _fcmToken();
      if (token == null) return;
      // Only what arrives from now on: notices already unread when the phone registers are in the app's bell.
      if (await _storage.read(key: _lastShownKey) == null) await _storage.write(key: _lastShownKey, value: '${await _newestUnreadId(api)}');
      if (await _alreadyRegistered(token)) {
        _token = token;
        _registered = true;
      } else {
        await _register(api, token).catchError((Object e) => debugPrint('AppPush: not registered yet ($e)'));
      }
      await _refresh?.cancel();
      // ignore: deprecated_member_use
      _refresh = messaging.onTokenRefresh.listen((t) => _register(api, t).catchError((_) {}));
      await _foreground?.cancel();
      _foreground = FirebaseMessaging.onMessage.listen((m) async {
        if (_android) await showNewNotices(api, test: m.data['kind'] == 'test');
        onNew();
      });
      if (_android) {
        final launch = await MallyNotify.takeLaunch();
        if (launch != null) open(launch);
      } else {
        await _opened?.cancel();
        _opened = FirebaseMessaging.onMessageOpenedApp.listen((m) {
          final notice = _notice(m);
          if (notice != null) open(notice);
        });
        final launch = _notice(await messaging.getInitialMessage());
        if (launch != null) open(launch);
      }
    } catch (e) {
      debugPrint('AppPush: not started ($e)');
    }
  }

  static StreamSubscription<RemoteMessage>? _opened;

  /// The notice a tapped iPhone alert carries (the server's notification id and link).
  static OpenedNotice? _notice(RemoteMessage? m) {
    final id = int.tryParse('${m?.data['id'] ?? ''}');
    if (m == null || id == null) return null;
    final url = m.data['url'];
    return (id: id, url: url is String && url.isNotEmpty ? url : null);
  }

  /// This install's FCM token. The classic registration token on purpose: the server sends with FCM HTTP v1
  /// (messages:send to a token). On the iPhone, Firebase needs the APNs token first; it arrives shortly after
  /// the permission prompt.
  static Future<String?> _fcmToken() async {
    final messaging = FirebaseMessaging.instance;
    if (_ios) {
      for (var i = 0; i < 20 && await messaging.getAPNSToken() == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      if (await messaging.getAPNSToken() == null) return null;
    }
    // ignore: deprecated_member_use
    return messaging.getToken();
  }

  static Future<void> _register(ApiClient api, String token) async {
    _token = token;
    _registered = false;
    await api.post('/push/mobile', {'token': token, 'platform': _ios ? 'ios' : 'android'});
    _registered = true;
    try {
      await _storage.write(key: _registeredKey, value: '$_account|$token|${DateTime.now().toUtc().millisecondsSinceEpoch}');
    } catch (_) {}
  }

  /// At launch: registered already with this account and token, less than a week ago (nothing to send).
  static Future<bool> _alreadyRegistered(String token) async {
    try {
      final parts = (await _storage.read(key: _registeredKey))?.split('|');
      if (parts == null || parts.length != 3 || parts[0] != '$_account' || parts[1] != token) return false;
      final at = DateTime.fromMillisecondsSinceEpoch(int.tryParse(parts[2]) ?? 0, isUtc: true);
      return DateTime.now().toUtc().difference(at) < _registerAgainAfter;
    } catch (_) {
      return false;
    }
  }

  /// Registers this phone again (the same token is kept by the server): when the app returns to the
  /// foreground after a failed registration, and before a test. Throws the API's error.
  static Future<void> register(ApiClient api) async {
    if (!available) return;
    await _initFirebase();
    final token = await _fcmToken();
    if (token == null) {
      throw ApiException(
        status: 0,
        code: 'NO_TOKEN',
        message: _ios ? 'تعذر الحصول على رمز الإشعارات من الآيفون. اسمح لمالي بالإشعارات من الإعدادات وتأكد من الاتصال بالإنترنت.' : 'تعذر الحصول على رمز الإشعارات من الموبايل. تأكد من خدمات Google Play والاتصال بالإنترنت.',
      );
    }
    await _register(api, token);
  }

  /// Back in the foreground: retries a registration that failed (quietly).
  static Future<void> retryIfNeeded(ApiClient api) async {
    if (!available || _registered) return;
    try {
      await register(api);
    } catch (e) {
      debugPrint('AppPush: still not registered ($e)');
    }
  }

  /// Signing out: this phone stops receiving this account's notices, and the shown ones go.
  static Future<void> stop(ApiClient api) async {
    await _refresh?.cancel();
    await _foreground?.cancel();
    await _opened?.cancel();
    _refresh = _foreground = _opened = null;
    _registered = false;
    if (!available) return;
    if (_android) MallyNotify.onOpened(null);
    try {
      // ignore: deprecated_member_use
      final token = _token ?? await FirebaseMessaging.instance.getToken();
      if (token != null) await api.delete('/push/mobile', {'token': token});
    } catch (_) {
      // Signed out on the phone regardless; the server drops tokens Firebase no longer knows.
    }
    try {
      await _storage.delete(key: _registeredKey);
      await _storage.delete(key: _lastShownKey);
      if (_android) await MallyNotify.cancelAll();
    } catch (_) {}
  }

  /// Asks the phone to send a test wake to itself (through the server), registering it first so the
  /// test reaches this phone even if its first registration failed.
  static Future<void> sendTest(ApiClient api) async {
    await register(api);
    await api.post('/push/mobile/test');
  }

  /// The phone lets the app show notices.
  static Future<bool> phoneAllows() async {
    if (!available) return false;
    if (_android) return MallyNotify.enabled();
    await _initFirebase();
    final status = (await FirebaseMessaging.instance.getNotificationSettings()).authorizationStatus;
    return status == AuthorizationStatus.authorized || status == AuthorizationStatus.provisional;
  }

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
    // «عم فلوس»'s new comment on the home-screen widget too.
    final uncle = fresh.where((n) => n['type'] == 'uncle_money').lastOrNull;
    if (uncle != null) {
      await HomeWidgetsSync.uncle(text: uncle['message'] as String?, at: DateTime.tryParse(uncle['createdAt'] as String? ?? '')?.toLocal()).catchError((_) {});
    }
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
