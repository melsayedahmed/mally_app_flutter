import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/api/api_client.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/core/push/app_push.dart';

/// Notices outside the app: on a wake the app fetches the unread notifications
/// from the API and shows on the phone only those it has not shown yet —
/// oldest first, each with its own id and link — and remembers the newest.
/// A test wake shows a fixed line. (Built without Firebase settings, the
/// settings card says it is off; the plugin's Android side is checked on the phone.)
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // A real local server stands in for the API (the test binding otherwise answers every request with 400).
  HttpOverrides.global = null;
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late HttpServer server;
  late ApiClient api;
  late List<Map<String, Object?>> unread;
  final shown = <Map<String, Object?>>[];
  final stored = <String, String>{};

  setUp(() async {
    shown.clear();
    stored.clear();
    unread = [];
    messenger.setMockMethodCallHandler(const MethodChannel('app.mali/notify'), (call) async {
      if (call.method == 'show') shown.add(Map<String, Object?>.from(call.arguments as Map));
      return true;
    });
    messenger.setMockMethodCallHandler(const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'), (call) async {
      final args = Map<String, Object?>.from(call.arguments as Map);
      final key = args['key'] as String?;
      switch (call.method) {
        case 'read':
          return stored[key];
        case 'write':
          stored[key!] = args['value'] as String;
        case 'delete':
          stored.remove(key);
      }
      return null;
    });
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) {
      expect(req.uri.path, '/api/notifications');
      expect(req.uri.queryParameters['status'], 'unread');
      final limit = int.parse(req.uri.queryParameters['limit']!);
      final newestFirst = [...unread]..sort((a, b) => (b['id'] as int).compareTo(a['id'] as int));
      req.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'data': {'items': newestFirst.take(limit).toList(), 'nextCursor': null, 'unreadCount': unread.length}}))
        ..close();
    });
    api = ApiClient(baseUrl: Uri.parse('http://127.0.0.1:${server.port}'), cookies: CookieStore(MemoryCookiePersistence()));
  });

  tearDown(() => server.close(force: true));

  Map<String, Object?> notice(int id, {String? url}) => {
        'id': id,
        'category': 'financial',
        'type': 'budget_threshold',
        'title': 'تنبيه الميزانية $id',
        'message': 'وصلت 80% من ميزانية الطعام',
        'actionUrl': url,
        'createdAt': '2026-12-06T10:00:00.000Z',
        'readAt': null,
      };

  test('shows only what is new since the last shown, oldest first, and remembers the newest', () async {
    stored['mally.push.lastShown'] = '10';
    unread = [notice(9), notice(12, url: '/budgets'), notice(11)];
    await AppPush.showNewNotices(api);
    expect(shown.map((s) => s['id']), [11, 12]);
    expect(shown.last['title'], 'تنبيه الميزانية 12');
    expect(shown.last['body'], 'وصلت 80% من ميزانية الطعام');
    expect(shown.last['url'], '/budgets');
    expect(shown.first['url'], isNull);
    expect(shown.first['channelName'], 'إشعارات مالي');
    expect(stored['mally.push.lastShown'], '12');

    // A second wake with nothing new shows nothing again.
    shown.clear();
    await AppPush.showNewNotices(api);
    expect(shown, isEmpty);
    unread.add(notice(13));
    await AppPush.showNewNotices(api);
    expect(shown.map((s) => s['id']), [13]);
  });

  test('a test wake shows a fixed line without asking the API', () async {
    await server.close(force: true);
    await AppPush.showNewNotices(api, test: true);
    expect(shown, hasLength(1));
    expect(shown.single['title'], 'مالي');
    expect(shown.single['body'], contains('الإشعارات شغّالة'));
  });

  test('built without Firebase settings: off, and signing out still works', () async {
    expect(AppPush.options, isNull);
    expect(AppPush.available, isFalse);
    await AppPush.stop(api);
  });
}
