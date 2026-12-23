import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/core/api/api_client.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/core/api/offline_cache.dart';
import 'package:mally/core/i18n/strings.dart' show loadServerEnglish;
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/data/auth/auth_repository.dart';
import 'package:material_ui/material_ui.dart';

/// The encrypted offline read-only copy: reads are kept (sealed by the
/// phone's vault; memory here), shown when the server cannot be reached —
/// with when they were saved — and never for writes; sign-in, security and
/// AI answers are never kept; the copy is wiped on sign-out, an expired
/// session and every new sign-in, and a read in flight while it is wiped
/// never lands in it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // A real local server stands in for the API (the test binding otherwise answers every request with 400).
  HttpOverrides.global = null;

  late HttpServer server;
  late int port;
  late MemoryOfflineStore store;
  late OfflineCache cache;
  late ApiClient api;
  var balance = '1500.00';
  var unauthorized = false;

  Future<void> serve([int? fixedPort]) async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, fixedPort ?? 0);
    port = server.port;
    server.listen((req) async {
      await req.drain<void>();
      final res = req.response..headers.contentType = ContentType.json;
      if (unauthorized) {
        res.statusCode = 401;
        res.write(jsonEncode({'error': {'code': 'UNAUTHORIZED', 'message': 'انتهت الجلسة'}}));
      } else if (req.uri.path == '/api/auth/logout') {
        res.statusCode = 204;
      } else {
        res.write(jsonEncode({'data': {'path': req.uri.path, 'month': req.uri.queryParameters['month'], 'balance': balance}}));
      }
      await res.close();
    });
  }

  setUp(() async {
    balance = '1500.00';
    unauthorized = false;
    await serve();
    store = MemoryOfflineStore();
    cache = OfflineCache(store);
    api = ApiClient(baseUrl: Uri.parse('http://127.0.0.1:$port'), cookies: CookieStore(MemoryCookiePersistence()), offline: cache, timeout: const Duration(seconds: 3));
  });

  tearDown(() => server.close(force: true));

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 50));

  test('a read is kept, and shown with when it was saved while the server cannot be reached; writes are not', () async {
    final before = DateTime.now();
    expect((await api.get('/dashboard', query: {'month': '2026-12'}) as Map)['balance'], '1500.00');
    await settle();
    expect(store.files, hasLength(1));
    // The query's month is not readable in the file's name.
    expect(store.files.keys.single, isNot(contains('2026')));
    expect(api.offlineSince.value, isNull);

    await server.close(force: true);
    final copy = await api.get('/dashboard', query: {'month': '2026-12'}) as Map;
    expect(copy['balance'], '1500.00');
    expect(api.offlineSince.value, isNotNull);
    expect(api.offlineSince.value!.isBefore(before), isFalse);
    // Another month was never read: no copy, the usual "could not reach the server".
    await expectLater(api.get('/dashboard', query: {'month': '2026-11'}), throwsA(isA<ApiException>().having((e) => e.isNetwork, 'network', true)));
    // Read-only: a write never comes from the copy.
    await expectLater(api.post('/transactions', {'amount': '10.00'}), throwsA(isA<ApiException>().having((e) => e.isNetwork, 'network', true)));

    // The server is back: fresh answers, and the strip goes.
    balance = '1490.00';
    await serve(port);
    expect((await api.get('/dashboard', query: {'month': '2026-12'}) as Map)['balance'], '1490.00');
    expect(api.offlineSince.value, isNull);
  });

  test('the saved answer of a read, without asking the server: same query only, never what is not kept', () async {
    expect(await api.savedCopy('/dashboard', query: {'month': '2026-12'}), isNull);
    await api.get('/dashboard', query: {'month': '2026-12'});
    await api.get('/account/sessions');
    await settle();
    balance = '1.00';
    final saved = await api.savedCopy('/dashboard', query: {'month': '2026-12'}) as Map;
    expect(saved['balance'], '1500.00');
    expect(await api.savedCopy('/dashboard', query: {'month': '2026-11'}), isNull);
    expect(await api.savedCopy('/account/sessions'), isNull);
    // Reading the copy is not being offline: the strip stays hidden.
    expect(api.offlineSince.value, isNull);
  });

  test('sign-in, security, AI and admin answers are never kept; who is signed in is', () async {
    for (final path in ['/auth/login', '/account/sessions', '/account/security', '/account/mfa/status', '/ai/history', '/admin/users', '/push/mobile', '/mcp/tokens']) {
      expect(OfflineCache.cacheable(path), isFalse, reason: path);
    }
    for (final path in ['/auth/session', '/dashboard', '/wallets', '/transactions', '/notifications']) {
      expect(OfflineCache.cacheable(path), isTrue, reason: path);
    }
    await api.get('/account/sessions');
    await api.get('/auth/session');
    await settle();
    expect(store.files, hasLength(1));
  });

  test('an expired session wipes the copy', () async {
    await api.get('/wallets');
    await settle();
    expect(store.files, isNotEmpty);
    unauthorized = true;
    await expectLater(api.get('/wallets'), throwsA(isA<ApiException>()));
    await settle();
    expect(store.files, isEmpty);
    expect(api.sessionExpired.value, 1);
  });

  test('signing out and signing in wipe the copy', () async {
    final cookies = CookieStore(MemoryCookiePersistence());
    final auth = ApiAuthRepository(api, cookies);
    await api.get('/wallets');
    await settle();
    await auth.signOut();
    expect(store.files, isEmpty);

    await api.get('/wallets');
    await settle();
    expect(store.files, isNotEmpty);
    await expectLater(auth.signIn(email: 'other@example.com', password: 'Password2026'), throwsA(anything));
    // (This fake server's login answer is not a session; the copy still went before the answer was read.)
    expect(store.files, isEmpty);
  });

  test('a read in flight while the copy is wiped never lands in it', () async {
    final generation = cache.generation;
    await cache.clear();
    await cache.put(OfflineCache.nameFor('/wallets', null), {'balance': '1'}, generation: generation);
    expect(store.files, isEmpty);
  });

  test('file names: the same read is one file whatever the order of its query; different reads differ', () {
    final a = OfflineCache.nameFor('/transactions', {'month': '2026-12', 'type': 'expense'});
    expect(OfflineCache.nameFor('/transactions', {'type': 'expense', 'month': '2026-12'}), a);
    expect(OfflineCache.nameFor('/transactions', {'month': '2026-11', 'type': 'expense'}), isNot(a));
    expect(OfflineCache.nameFor('/dashboard', null), isNot(OfflineCache.nameFor('/wallets', null)));
    expect(a, matches(RegExp(r'^[0-9a-f]{32}$')));
  });

  testWidgets('the strip says the data is saved and read-only, and retry reloads the screens', (tester) async {
    await tester.runAsync(() => loadServerEnglish(rootBundle));
    final since = ValueNotifier<int>(0);
    final shown = ApiClient(baseUrl: Uri.parse('http://127.0.0.1:1'), cookies: CookieStore(MemoryCookiePersistence()));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: OfflineFrame(api: shown, changes: since, child: const Scaffold(body: Text('المحتوى'))),
    ));
    expect(find.textContaining('غير متصل'), findsNothing);
    shown.offlineSince.value = DateTime(2026, 12, 6, 9, 5);
    await tester.pump();
    expect(find.textContaining('غير متصل — بيانات محفوظة من 6 ديسمبر 09:05، للقراءة فقط'), findsOneWidget);
    expect(find.text('المحتوى'), findsOneWidget);
    await tester.tap(find.text('إعادة المحاولة'));
    expect(since.value, 1);
    shown.offlineSince.value = null;
    await tester.pump();
    expect(find.textContaining('غير متصل'), findsNothing);
  });
}
