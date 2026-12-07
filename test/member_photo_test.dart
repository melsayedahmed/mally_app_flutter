import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/ui/widgets/member_photo.dart';
import 'package:material_ui/material_ui.dart';

/// Member photos (leaderboards, the account card): downloaded once with the
/// session and kept in memory; the initial shows until then, and when there is
/// no photo or the download fails.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // A real local server stands in for the API (the test binding otherwise answers every request with 400).
  HttpOverrides.global = null;

  // A 1×1 PNG.
  final png = <int>[
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00,
    0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0, 0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99,
    0x3D, 0x1D, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
  ];
  late HttpServer server;
  late AppRepositories repos;
  final requests = <String>[];

  setUp(() async {
    requests.clear();
    MemberPhoto.forgetAll();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) {
      requests.add(req.uri.toString());
      if (req.uri.path == '/api/avatars/key-1' || req.uri.path == '/api/account/avatar') {
        req.response
          ..headers.contentType = ContentType('image', 'png')
          ..add(png)
          ..close();
      } else {
        req.response
          ..statusCode = 404
          ..headers.contentType = ContentType.json
          ..write('{"error":{"code":"NOT_FOUND","message":"لا توجد صورة"}}')
          ..close();
      }
    });
    repos = AppRepositories.api(baseUrl: Uri.parse('http://127.0.0.1:${server.port}'), persistence: MemoryCookiePersistence(), offline: null);
  });
  tearDown(() => server.close(force: true));

  /// The HTTP client's own timers (idle connections, timeouts) end before the test does.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => server.close(force: true));
    await tester.pump(const Duration(minutes: 2));
  }

  Future<void> show(WidgetTester tester, List<String?> paths) async {
    await tester.pumpWidget(Repos(
      repositories: repos,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Row(children: [for (final p in paths) MemberPhoto(path: p, size: 32, fallback: const Text('س'))]),
      ),
    ));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('a member photo is downloaded once and shown; the same photo twice is one request', (tester) async {
    await show(tester, [MemberPhoto.member('key-1'), MemberPhoto.member('key-1')]);
    expect(find.byType(Image), findsNWidgets(2));
    expect(find.text('س'), findsNothing);
    expect(requests, ['/api/avatars/key-1'], reason: 'kept in memory after the first download');
    await finish(tester);
  });

  testWidgets('no photo, a missing one, or no key: the initial', (tester) async {
    await show(tester, [null, MemberPhoto.member(''), MemberPhoto.member('gone')]);
    expect(find.byType(Image), findsNothing);
    expect(find.text('س'), findsNWidgets(3));
    expect(requests, ['/api/avatars/gone']);
    await finish(tester);
  });

  testWidgets('the account’s own photo by its version: a new version is a new download', (tester) async {
    await show(tester, [MemberPhoto.own('3')]);
    await show(tester, [MemberPhoto.own('4')]);
    expect(find.byType(Image), findsOneWidget);
    expect(requests, ['/api/account/avatar?v=3', '/api/account/avatar?v=4']);
    expect(MemberPhoto.own(null), isNull);
    await finish(tester);
  });
}
