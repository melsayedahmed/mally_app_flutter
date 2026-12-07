@Tags(['api'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/core/api/json.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/data/auth/auth_repository.dart';
import 'package:mally/data/server_repo.dart';
import 'package:mally/data/wallets/wallets_repository.dart';
import 'package:mally/features/extras/currency_screens.dart' show ratePair;

/// The pages that were on the website only, against the real local API (development
/// accounts, local database only): every read answers in the shape the screens read, and
/// every write does what the server defines. Every throw-away record is removed again.
///   flutter test test/api/extras_contract_test.dart
final apiBase = Uri.parse(Platform.environment['MALLY_TEST_API'] ?? 'http://127.0.0.1:4000');

Future<bool> apiReachable() async {
  try {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    final res = await (await client.getUrl(apiBase.replace(path: '/api/health'))).close();
    client.close(force: true);
    return res.statusCode == 200;
  } catch (_) {
    return false;
  }
}

Future<AppRepositories> signedIn({String email = 'flutter.dev@mally.test', String password = 'FlutterDev2026'}) async {
  final repos = AppRepositories.api(baseUrl: apiBase, persistence: MemoryCookiePersistence());
  expect(await repos.auth.signIn(email: email, password: password), isA<SignedIn>());
  return repos;
}

void main() {
  late bool up;
  setUpAll(() async => up = await apiReachable());
  final stamp = DateTime.now().millisecondsSinceEpoch % 1000000;

  test('categories and income sources: listed with usage; one added, paused and deleted again', () async {
    if (!up) return markTestSkipped('no local API');
    final x = (await signedIn()).parity.extras;
    for (final resource in ['categories', 'income-sources']) {
      final before = await x.master(resource);
      expect(before, isNotEmpty);
      expect(before.first.containsKey('usageCount'), isTrue);
      final name = 'اختبار $stamp';
      await x.saveMaster(resource, null, resource == 'categories' ? {'name': name, 'kind': 'lifestyle', 'color': '#2563eb', 'monthlyBudget': '150.00'} : {'name': name, 'type': 'other', 'expectedMonthlyAmount': '99.50'});
      final created = (await x.master(resource)).firstWhere((r) => r.text('name') == name);
      expect(created.intOr('usageCount'), 0);
      expect(created.text('status'), 'active');
      await x.saveMaster(resource, created.intOr('id'), {'status': 'inactive'});
      expect((await x.master(resource)).firstWhere((r) => r.intOr('id') == created.intOr('id')).text('status'), 'inactive');
      await x.deleteMaster(resource, created.intOr('id'));
      expect((await x.master(resource)).where((r) => r.intOr('id') == created.intOr('id')), isEmpty);
    }
  });

  test('transaction tags: one added, renamed and recoloured, then deleted', () async {
    if (!up) return markTestSkipped('no local API');
    final x = (await signedIn()).parity.extras;
    final name = 'وسم $stamp';
    await x.saveTag(null, name: name, color: 'teal');
    final tag = (await x.tags()).firstWhere((t) => t.text('name') == name);
    expect(tag.text('color'), 'teal');
    expect(tag.intOr('usageCount'), 0);
    await x.saveTag(tag.intOr('id'), name: '$name ب', color: 'pink');
    final renamed = (await x.tags()).firstWhere((t) => t.intOr('id') == tag.intOr('id'));
    expect(renamed.text('name'), '$name ب');
    expect(renamed.text('color'), 'pink');
    await x.deleteTag(tag.intOr('id'));
    expect((await x.tags()).where((t) => t.intOr('id') == tag.intOr('id')), isEmpty);
  });

  test('language and currency: the settings and the currencies; an exchange rate added and deleted', () async {
    if (!up) return markTestSkipped('no local API');
    final x = (await signedIn()).parity.extras;
    final settings = await x.settings();
    expect(settings.text('currencyCode'), matches(RegExp(r'^[A-Z]{3}$')));
    expect(['ar', 'en'], contains(settings.text('language')));
    // The same language again: saved, nothing changes.
    await x.saveSettings({'language': settings.text('language')});
    final currencies = await x.currencies();
    final account = currencies.text('account');
    expect(account, settings.text('currencyCode'));
    final other = account == 'USD' ? 'EGP' : 'USD';
    final (base, quote) = ratePair(account, other, account);
    await x.saveRate(null, {'baseCurrency': base, 'quoteCurrency': quote, 'effectiveDate': '2026-12-01', 'buyRate': '48.1', 'sellRate': '48.25', 'midRate': null, 'notes': 'اختبار $stamp'});
    final rate = (await x.exchangeRates()).firstWhere((r) => r['notes'] == 'اختبار $stamp');
    expect(rate.text('baseCurrency'), base);
    expect(rate.text('buyRate'), startsWith('48.1'));
    await x.saveRate(rate.intOr('id'), {'sellRate': '48.3'});
    expect((await x.exchangeRates()).firstWhere((r) => r.intOr('id') == rate.intOr('id')).text('sellRate'), startsWith('48.3'));
    // A selling rate below the buying rate is refused with the server's reason.
    await expectLater(x.saveRate(rate.intOr('id'), {'sellRate': '40'}), throwsA(isA<WriteFailure>()));
    await x.deleteRate(rate.intOr('id'));
    expect((await x.exchangeRates()).where((r) => r.intOr('id') == rate.intOr('id')), isEmpty);
  });

  test('AI clients: a Free account sees the address and no token; a Pro account creates one, allows writes, and revokes it', () async {
    if (!up) return markTestSkipped('no local API');
    final free = (await signedIn()).parity.extras;
    final status = await free.mcp();
    expect(status.flag('pro'), isFalse);
    expect(status.text('endpoint'), contains('/mcp'));
    await expectLater(free.createMcpToken(name: 'test', canWrite: false, days: 30), throwsA(isA<WriteFailure>()));

    final pro = (await signedIn(email: 'flutter.pro@mally.test', password: 'FlutterPro2026')).parity.extras;
    if (!(await pro.mcp()).flag('pro')) return markTestSkipped('the Pro test account has no active Pro plan');
    final created = await pro.createMcpToken(name: 'اختبار $stamp', canWrite: false, days: 30);
    expect(created.text('token'), isNotEmpty);
    final id = created.objOr('connection').intOr('id');
    await pro.setMcpWrite(id, true);
    final connection = [for (final c in (await pro.mcp())['connections'] as List) c as Json].firstWhere((c) => c.intOr('id') == id);
    expect(connection.flag('canWrite'), isTrue);
    expect(connection.text('kind'), 'token');
    await pro.revokeMcpConnection(id);
    expect([for (final c in (await pro.mcp())['connections'] as List) (c as Json).intOr('id')], isNot(contains(id)));
  });

  test('freelance payments, the gold report and the intelligence settings read as the screens expect', () async {
    if (!up) return markTestSkipped('no local API');
    final x = (await signedIn()).parity.extras;
    final obligations = await x.obligations();
    if (obligations.isNotEmpty) {
      final o = await x.obligation(obligations.first.intOr('id'));
      expect(o['receipts'], isA<List<dynamic>>());
      expect(Money.parse(o.text('amount')), Money.parse(o.text('collected')) + Money.parse(o.text('remaining')));
    }
    for (final metal in ['gold', 'silver']) {
      final r = await x.goldReport({'metal': metal, 'type': 'all', 'granularity': 'month'});
      expect(r.objOr('holdings').containsKey('totalGrams'), isTrue);
      expect(r['periods'], isA<List<dynamic>>());
      expect(r['rows'], isA<List<dynamic>>());
      // Realized + unrealized is the server's own sum.
      expect(Money.parse(r.text('combinedProfit')), Money.parse(r.objOr('realizedAllTime').text('realizedProfit')) + Money.parse(r.objOr('holdings').text('totalProfit')));
    }
    final center = await x.commandCenter();
    expect(center.objOr('market').containsKey('state'), isTrue);
    expect(center['portfolios'], isA<List<dynamic>>());
    expect((await x.notificationPreferences()).containsKey('inAppFinancial'), isTrue);
  });

  test('savings clouds: one created in a portfolio, a deposit from outside, reversed, then the cloud deleted', () async {
    if (!up) return markTestSkipped('no local API');
    final x = (await signedIn()).parity.extras;
    final overview = await x.clouds();
    expect(overview.objOr('totals').containsKey('balance'), isTrue);
    final portfolios = [
      for (final p in ((await x.investments())['portfolios'] as List? ?? const []))
        if ((p as Json).objOr('portfolio').text('status') == 'active') p.objOr('portfolio').intOr('id'),
    ];
    if (portfolios.isEmpty) return markTestSkipped('the development account has no active investment portfolio');
    final today = isoDay(DateTime.now());
    final name = 'سحابة $stamp';
    await x.createCloud({'portfolioId': portfolios.first, 'name': name, 'icon': 'shield', 'displayMode': 'daily', 'returnMode': 'simulated', 'apy': '18', 'startDate': today, 'startingBalance': null, 'fromPortfolioCash': false, 'walletId': null});
    final cloud = [for (final c in (await x.clouds())['clouds'] as List) c as Json].firstWhere((c) => c.objOr('cloud').text('name') == name).objOr('cloud');
    final id = cloud.intOr('id');
    await x.cloudMove(id, {'type': 'deposit', 'amount': '1000.00', 'date': today, 'notes': null, 'fromPortfolioCash': false, 'walletId': null});
    var detail = await x.cloud(id);
    expect(Money.parse(detail.objOr('replay').text('balance')), Money.parse('1000.00'), reason: 'no completed day has accrued yet');
    expect(Money.parse(detail.objOr('replay').text('netContributions')), Money.parse('1000.00'));
    expect(detail.objOr('projection').text('apy'), '18.00');
    final tx = [for (final t in detail['transactions'] as List) t as Json].single;
    await x.reverseCloudMove(tx.intOr('id'), 'اختبار');
    detail = await x.cloud(id);
    expect(Money.parse(detail.objOr('replay').text('balance')), Money.zero);
    await x.deleteCloud(id);
    expect([for (final c in (await x.clouds())['clouds'] as List) (c as Json).objOr('cloud').intOr('id')], isNot(contains(id)));
  });

  test('corporate actions: the history with its portfolios and stocks; a bonus issue previewed without saving', () async {
    if (!up) return markTestSkipped('no local API');
    final x = (await signedIn()).parity.extras;
    final view = await x.corporateActions(const {});
    expect(view['rows'], isA<List<dynamic>>());
    final assets = [for (final a in (view['assets'] as List? ?? const [])) a as Json];
    if (assets.isEmpty) return markTestSkipped('the development account has no stocks');
    final before = (view['rows'] as List).length;
    final preview = await x.previewCorporateAction({
      'actionType': 'bonus',
      'assetId': assets.first.intOr('id'),
      'effectiveDate': isoDay(DateTime.now()),
      'ratioNew': '1',
      'ratioBase': '5',
      'eligibleQuantity': '100',
      'fractionTreatment': 'round_down',
      'cashInLieu': '',
      'source': 'manual',
      'verification': 'unverified',
    });
    expect(preview.containsKey('result'), isTrue);
    expect(preview.containsKey('problem'), isTrue);
    expect(((await x.corporateActions(const {}))['rows'] as List).length, before, reason: 'a preview saves nothing');
  });
}
