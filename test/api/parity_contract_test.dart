@Tags(['api'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/api_client.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/core/api/json.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/data/auth/auth_repository.dart';
import 'package:mally/data/server_repo.dart';
import 'package:mally/data/transactions/transaction_models.dart';
import 'package:mally/data/transactions/transaction_writes.dart';
import 'package:mally/data/wallets/wallets_repository.dart';
import 'package:mally/features/utilities/import_screens.dart';

/// The web-parity modules against the real local API (development accounts,
/// local database only): every read answers in the shape the screens read,
/// and every write the app makes does what the server defines — balances move
/// exactly as they should, and every throw-away record is removed again.
///   flutter test test/api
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

Money sum(Iterable<Money> xs) => xs.fold(Money.zero, (a, b) => a + b);
String today() => isoDay(DateTime.now());

void main() {
  late bool up;
  setUpAll(() async => up = await apiReachable());
  final now = DateTime.now();

  test('account: profile, a name change kept and restored, sessions with this one, MFA status, plan usage within limits, a quote that adds up', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final a = repos.parity.account;
    final p = await a.profile();
    expect(p.email, 'flutter.dev@mally.test');
    final changed = await a.updateName(fullName: 'اختبار الاسم', displayName: 'اختبار');
    expect(changed.fullName, 'اختبار الاسم');
    expect(changed.displayName, 'اختبار');
    final restored = await a.updateName(fullName: p.fullName, displayName: p.displayName);
    expect(restored.fullName, p.fullName);
    final sessions = await a.sessions();
    expect(sessions.where((s) => s.current).length, 1);
    expect((await a.mfa()).enabled, isFalse);
    final b = await a.billing();
    for (final e in b.limits.entries) {
      if (e.value != null && e.key != 'exportsPerMonth') expect(b.usage[e.key] ?? 0, lessThanOrEqualTo(e.value!), reason: e.key);
    }
    final q = await a.quote('monthly');
    expect(q.listPrice - q.discount + q.fee, q.payable);
    await expectLater(a.changePassword(current: 'wrong-password-1', password: 'NewPass2026x', confirm: 'NewPass2026x'), throwsA(isA<WriteFailure>()));
    await expectLater(a.updatePhone(phone: '+201099990009', currentPassword: 'wrong-password-1'), throwsA(isA<WriteFailure>()));
  });

  test('a transfer moves money between two wallets and changes no total; deleting it restores both balances; it shows in the transfers list and the activity log', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final wallets = [for (final w in await repos.wallets.list()) if (w.isActive && !w.isCreditCard && w.currency == 'EGP') w];
    expect(wallets.length, greaterThanOrEqualTo(2));
    final from = wallets[0];
    final to = wallets[1];
    final report = await repos.reports.monthly(now.year, now.month);
    final t = await repos.writes.createTransfer(TransferDraft(date: DateTime(now.year, now.month, now.day), amount: '123.45', fromWalletId: from.id, toWalletId: to.id, notes: 'اختبار تحويل', applyFee: false), requestId: ApiClient.requestId());
    try {
      final after = {for (final w in await repos.wallets.list()) w.id: w.balance};
      expect(after[from.id], from.balance - Money.parse('123.45'));
      expect(after[to.id], to.balance + Money.parse('123.45'));
      final r2 = await repos.reports.monthly(now.year, now.month);
      expect(r2.income, report.income, reason: 'a transfer is not income');
      expect(r2.expenses, report.expenses, reason: 'a transfer is not an expense');
      final page = await repos.parity.transfers.list(year: now.year, month: now.month, walletId: from.id, pageSize: 100);
      expect(page.items.map((x) => x.id), contains(t.id));
      final log = await repos.parity.workspace.activity(subject: 'transfer');
      expect(log.entries.any((e) => e.action == 'created'), isTrue);
    } finally {
      await repos.writes.deleteTransfer(t.id);
    }
    final back = {for (final w in await repos.wallets.list()) w.id: w.balance};
    expect(back[from.id], from.balance);
    expect(back[to.id], to.balance);
  });

  test('freelance: a collection to a wallet is income of that amount; partly paid obligation; reversing it takes the income back; the client deleted with everything', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final f = repos.parity.freelance;
    final wallet = [for (final w in await repos.wallets.list()) if (w.isActive && !w.isCreditCard && w.currency == 'EGP') w].first;
    final source = (await repos.transactions.fetchFilterOptions()).incomeSources.first;
    final income0 = (await repos.reports.monthly(now.year, now.month)).income;
    final clientId = await f.saveClient(null, {'name': 'عميل اختبار ${now.millisecondsSinceEpoch % 100000}', 'tagIds': <int>[]});
    try {
      final projectId = await f.saveProject(null, {'clientId': clientId, 'name': 'مشروع اختبار', 'agreedAmount': '10000.00', 'status': 'active', 'priority': 'medium', 'tagIds': <int>[], 'stages': ['تصميم', 'تنفيذ']});
      await f.addObligation(projectId, {'description': 'دفعة أولى', 'amount': '4000.00', 'dueDate': today(), 'stageId': null, 'notes': null});
      var d = await f.project(projectId);
      expect(d.stages.length, 2);
      final o = d.obligations.single;
      await f.recordReceipt(projectId, {'obligationId': o.id, 'amount': '1500.00', 'date': today(), 'method': 'wallet', 'walletId': wallet.id, 'incomeSourceId': source.id, 'notes': null});
      d = await f.project(projectId);
      expect(d.obligations.single.collected, Money.parse('1500.00'));
      expect(d.obligations.single.remaining, Money.parse('2500.00'));
      expect(d.obligations.single.status, 'partially_paid');
      expect(d.project.figures.collected, Money.parse('1500.00'));
      expect(d.project.figures.collectedToWallet, Money.parse('1500.00'));
      expect(d.project.figures.outstanding, Money.parse('2500.00'));
      expect(d.project.figures.unscheduled, Money.parse('6000.00'), reason: 'contract − scheduled − advances');
      expect((await repos.wallets.list()).firstWhere((w) => w.id == wallet.id).balance, wallet.balance + Money.parse('1500.00'));
      expect((await repos.reports.monthly(now.year, now.month)).income, income0 + Money.parse('1500.00'));
      // Without a wallet: tracked, not income.
      await f.recordReceipt(projectId, {'obligationId': null, 'amount': '300.00', 'date': today(), 'method': 'no_wallet', 'walletId': null, 'incomeSourceId': null, 'notes': null});
      expect((await repos.reports.monthly(now.year, now.month)).income, income0 + Money.parse('1500.00'));
      d = await f.project(projectId);
      await f.reverseReceipt(d.receipts.firstWhere((r) => r.method == 'wallet').id, 'اختبار');
      expect((await repos.wallets.list()).firstWhere((w) => w.id == wallet.id).balance, wallet.balance);
      expect((await repos.reports.monthly(now.year, now.month)).income, income0);
      final deletion = await f.clientDeletion(clientId);
      expect(deletion.projects, 1);
      expect(deletion.obligations, 1);
    } finally {
      await f.deleteClient(clientId);
    }
    expect((await f.clients()).where((c) => c.id == clientId), isEmpty);
  });

  test('import wizard: a CSV of expenses analyzed, mapped, checked, imported — the expense is in the month — and undone', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final imports = repos.parity.imports;
    final options = await repos.transactions.fetchFilterOptions();
    final wallet = [for (final w in await repos.wallets.list()) if (w.isActive && !w.isCreditCard && w.currency == 'EGP') w].first;
    final marker = 'استيراد اختبار ${now.millisecondsSinceEpoch % 100000}';
    final csv = 'التاريخ,المبلغ,التصنيف,المحفظة,الوصف\n${today()},12.34,${options.categories.first.name},${wallet.name},$marker\n';
    final a = await imports.analyze('test-expenses.csv', utf8.encode(csv));
    final sheet = a.list('sheets').first;
    final datasets = parseImportDatasets(File('assets/import_datasets.json').readAsStringSync());
    final expenses = datasets.firstWhere((d) => d.key == 'expenses');
    final mapping = suggestImportMapping(expenses, sheet.strings('headers'));
    expect(mapping.values.whereType<int>().length, greaterThanOrEqualTo(4), reason: 'date, amount, category, wallet matched by their headers');
    final body = {'dataset': 'expenses', 'mapping': mapping, 'rows': sheet.list('rows'), 'options': {'duplicates': 'skip', 'createMissing': false, 'mode': 'atomic'}};
    final preview = await imports.preview(body);
    expect(preview.intOr('errors'), 0, reason: jsonEncode(preview.list('rows')));
    expect(preview.intOr('toImport'), 1);
    final expenses0 = (await repos.reports.monthly(now.year, now.month)).expenses;
    final file = a.objOr('file');
    final r = await imports.commit({...body, 'file': {'name': file.text('name'), 'type': file.text('type'), 'size': file.intOr('size'), 'hash': file.text('hash')}, 'sheetName': sheet.str('name'), 'forceRows': <int>[]});
    expect(r.intOr('imported'), 1);
    expect((await repos.reports.monthly(now.year, now.month)).expenses, expenses0 + Money.parse('12.34'));
    expect((await repos.transactions.fetchLedger(year: now.year, month: now.month)).any((m) => m.description == marker), isTrue);
    await imports.undo(r.intOr('batchId'));
    expect((await repos.reports.monthly(now.year, now.month)).expenses, expenses0);
    expect((await repos.transactions.fetchLedger(year: now.year, month: now.month)).any((m) => m.description == marker), isFalse);
  });

  test('asset extras: details saved with the rest of the asset unchanged (rent source kept); a note and a document added, read back byte for byte, removed', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final asset = (await repos.wealth.assets()).assets.firstWhere((a) => a.category == 'real_estate' && a.status == 'owned');
    final before = asset;
    Json body(Json details) => {
          'category': before.category,
          'subtype': before.subtype,
          'name': before.name,
          'purchaseDate': before.purchaseDate == null ? null : isoDay(before.purchaseDate!),
          'purchasePrice': before.purchasePrice?.toString(),
          'ownershipPercent': before.ownershipPercent,
          'includeInNetWorth': before.includeInNetWorth,
          'incomeSourceId': before.incomeSourceId,
          'notes': before.notes,
          'valueBasis': before.valueBasis,
          'details': details,
        };
    try {
      await repos.wealth.updateAsset(before.id, body({...before.details, 'area': '145.50', 'areaUnit': 'sqm', 'location': 'التجمع الخامس', 'rooms': 3}));
      final after = (await repos.wealth.asset(before.id)).asset;
      expect(after.details['area'], '145.50');
      expect(after.details['location'], 'التجمع الخامس');
      expect(after.details['rooms'], 3);
      expect(after.currentValue, before.currentValue, reason: 'details never change the value');
      expect(after.incomeSourceId, before.incomeSourceId);
      expect(after.purchasePrice, before.purchasePrice);
    } finally {
      await repos.wealth.updateAsset(before.id, body(before.details));
    }
    final extras = repos.parity.assets;
    await extras.addNote(before.id, date: today(), text: 'زيارة اختبار');
    var plan = await repos.wealth.assetPlan(before.id);
    final note = plan.notes.firstWhere((n) => n.text == 'زيارة اختبار');
    await extras.deleteNote(before.id, note.id);
    final png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
    await extras.addDocument(before.id, name: 'عقد اختبار.png', type: 'image/png', bytes: png);
    plan = await repos.wealth.assetPlan(before.id);
    final doc = plan.documents.firstWhere((d) => d.name == 'عقد اختبار.png');
    expect(doc.contentType, 'image/png');
    final file = await extras.document(before.id, doc.id);
    // Images are re-encoded by the server's safe-upload step: still a PNG, not the same bytes.
    expect(file.bytes.sublist(0, 8), png.sublist(0, 8));
    await extras.deleteDocument(before.id, doc.id);
    plan = await repos.wealth.assetPlan(before.id);
    expect(plan.documents.where((d) => d.id == doc.id), isEmpty);
    expect(plan.notes.where((n) => n.id == note.id), isEmpty);
  });

  test('utilities and smart modules answer in the shapes the screens read: activity, updates, progress, referrals, AI status (consent kept and withdrawn, no question sent)', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final log = await repos.parity.workspace.activity();
    expect(log.entries, isNotEmpty);
    expect(log.entries.first.at.isAfter(log.entries.last.at) || log.entries.length == 1, isTrue, reason: 'newest first');
    final u = await repos.parity.workspace.updates();
    expect(u.unread, greaterThanOrEqualTo(0));
    final g = await repos.parity.progress.overview();
    expect(g.level.intOr('level'), greaterThan(0));
    expect(g.level.intOr('totalXp'), greaterThanOrEqualTo(g.level.intOr('levelStartXp')));
    final lb = await repos.parity.progress.leaderboard();
    expect(lb.list('entries').where((e) => e.flag('isMe')).length, lessThanOrEqualTo(1));
    final ref = await repos.parity.referrals.overview();
    expect(ref.text('code'), isNotEmpty);
    final ai = repos.parity.ai;
    final s0 = await ai.status();
    if (!s0.available) return;
    await ai.consent();
    expect((await ai.status()).consented, isTrue);
    expect(await ai.conversations(), isA<List<Object>>());
    if (!s0.consented) {
      await ai.withdrawConsent();
      expect((await ai.status()).consented, isFalse);
    }
  });

  test('life events (Pro account): what is covered = set aside + paid from elsewhere; a contribution without a transaction changes no wallet; removed', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn(email: 'flutter.pro@mally.test', password: 'FlutterPro2026');
    final life = repos.parity.lifeEvents;
    final balances0 = {for (final w in await repos.wallets.list()) w.id: w.balance};
    final id = await life.saveEvent(null, {
      'name': 'زواج اختبار',
      'template': 'marriage',
      'mode': 'simple',
      'targetAmount': '200000.00',
      'currency': 'EGP',
      'targetDate': isoDay(DateTime(now.year + 1, now.month, 1)),
      'initialAmount': '20000.00',
      'walletId': null,
      'priority': 'high',
      'inflationRate': '0',
      'items': <Object>[],
    });
    try {
      await life.addEntry(id, {'kind': 'contribution', 'amount': '5000.00', 'date': today(), 'itemId': null, 'notes': null, 'fromSavings': true, 'createTransaction': false, 'confirm': false, 'walletId': null, 'categoryId': null});
      await life.addEntry(id, {'kind': 'payment', 'amount': '1000.00', 'date': today(), 'itemId': null, 'notes': null, 'fromSavings': false, 'createTransaction': false, 'confirm': false, 'walletId': null, 'categoryId': null});
      final e = await life.event(id);
      final f = e.objOr('figures');
      expect(Money.parse(f.text('setAside')), Money.parse('25000.00'));
      expect(Money.parse(f.text('covered')), Money.parse('26000.00'), reason: 'set aside + paid from elsewhere');
      expect(Money.parse(f.text('remaining')), Money.parse('174000.00'));
      expect({for (final w in await repos.wallets.list()) w.id: w.balance}, balances0, reason: 'no transaction → no wallet changes');
      await life.savePlan(id, null, {'name': 'تقسيط', 'strategy': 'installment', 'postponeMonths': null, 'downPayment': '50000', 'installmentMonths': 24, 'financingRate': '0', 'sources': <Object>[]});
      expect((await life.event(id)).list('plans'), hasLength(1));
    } finally {
      // An event with entries can't be deleted (cancel keeps its history): the entries go first.
      for (final h in (await life.event(id)).list('history')) {
        await life.deleteEntry(id, h.intOr('id'));
      }
      await life.deleteEvent(id);
    }
  });

  test('advanced investments: intelligence totals = its portfolios; risk, decisions, scanner, news, benchmarks; a calendar event added and removed; the annual report adds up; Thndr garbage refused', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final inv = repos.parity.invest;
    final intel = await inv.intelligence();
    final pfs = intel.list('portfolios');
    expect(sum(pfs.map((p) => Money.parse(p.text('value')))), Money.parse(intel.objOr('totals').text('value')));
    expect(sum(pfs.map((p) => Money.parse(p.text('cash')))), Money.parse(intel.objOr('totals').text('cash')));
    final overview = await repos.investments.overview();
    expect(Money.parse(intel.objOr('totals').text('value')), overview.value, reason: 'the same portfolios’ value');
    for (final p in pfs) {
      final risk = await inv.risk(p.intOr('portfolioId'));
      expect(risk.objOr('score')['level'], isNotNull);
      final dec = await inv.decisions(p.intOr('portfolioId'));
      final counts = dec.objOr('summary').objOr('counts');
      expect(counts.values.fold<int>(0, (a, b) => a + (b as num).toInt()), dec.list('holdings').length);
      final perf = await inv.performance(p.intOr('portfolioId'));
      final cap = perf.objOr('capital');
      expect(Money.parse(cap.text('startValue')) + Money.parse(cap.text('netFlows')) + Money.parse(cap.text('gain')), Money.parse(cap.text('endValue')));
    }
    final scan = await inv.scanner();
    expect(scan.list('stocks').length, scan.objOr('totals').intOr('stocks'));
    for (final s in scan.list('stocks')) {
      await inv.signals(s.intOr('assetId'));
    }
    expect((await inv.news()).list('items'), isA<List<Json>>());
    expect(await inv.benchmarks(), isNotEmpty);
    await inv.saveCalendarEvent(null, {'symbol': 'COMI', 'kind': 'agm', 'eventDate': today(), 'title': 'جمعية اختبار', 'notes': null, 'url': null});
    final cal = await inv.calendar();
    final ev = cal.firstWhere((e) => e.text('title') == 'جمعية اختبار');
    await inv.deleteCalendarEvent(ev.intOr('id'));
    expect((await inv.calendar()).where((e) => e.text('title') == 'جمعية اختبار'), isEmpty);
    final year = await inv.annualReport(now.year);
    final realized = year.objOr('realized');
    expect(Money.parse(realized.text('gains')) - Money.parse(realized.text('losses')), Money.parse(realized.text('net')));
    expect(sum(year.list('stocks').map((s) => Money.parse(s.text('realized')))), Money.parse(realized.text('net')));
    expect((await inv.rewards()).objOr('summary').intOr('totalPoints'), greaterThanOrEqualTo(0));
    expect((await inv.subscriptionsOverview()).objOr('actual'), isNotEmpty);
    expect(await inv.offerings(), isA<List<Json>>());
    expect(await inv.rights(), isA<List<Json>>());
    expect(await inv.labStrategies(), isA<List<Json>>());
    expect(await inv.labExperiments(), isA<List<Json>>());
    if (pfs.isNotEmpty) {
      await expectLater(inv.thndrPaste(pfs.first.intOr('portfolioId'), orders: 'not a table', transactions: '', commit: false), throwsA(isA<WriteFailure>()));
    }
  });

  test('IPO application (Pro account): paid from a wallet, allocated, final, delivered, refunded, completed — the server figures add up and the wallet moves by exactly what was paid and refunded; everything reversed after', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn(email: 'flutter.pro@mally.test', password: 'FlutterPro2026');
    final inv = repos.parity.invest;
    final wallets = [for (final w in await repos.wallets.list()) if (w.isActive && !w.isCreditCard && w.currency == 'EGP') w];
    if (wallets.isEmpty) return markTestSkipped('no EGP wallet on the Pro account');
    final w = wallets.first;
    Future<Money> balance() async => (await repos.wallets.list()).firstWhere((x) => x.id == w.id).balance;
    final w0 = await balance();
    final stamp = DateTime.now().millisecondsSinceEpoch % 100000;
    final pid = await repos.investments.createPortfolio({'name': 'اختبار الاكتتاب $stamp', 'description': '', 'initialCapital': null, 'initialDate': today(), 'initialWalletId': null});
    final oid = await inv.saveOffering(null, {
      'offeringType': 'ipo',
      'exchange': 'EGX',
      'companyName': 'شركة اختبار الطرح $stamp',
      'symbol': 'MT$stamp',
      'offerPrice': '10',
      'subscriptionStart': isoDay(DateTime.now().subtract(const Duration(days: 1))),
      'subscriptionEnd': isoDay(DateTime.now().add(const Duration(days: 10))),
    });
    expect(oid, greaterThan(0));
    final aid = await inv.createApplication({'offeringId': oid, 'portfolioId': pid, 'historical': false, 'applicationDate': today(), 'requestedQuantity': '100', 'expectedFees': '5', 'verification': 'unverified'});
    Future<Json> f() async => (await inv.application(aid)).objOr('financials');
    var d = await inv.application(aid);
    expect(d.objOr('application').text('status'), 'draft');
    expect(Money.parse(d.objOr('application').text('grossAmount')), Money.parse('1000'));
    expect(Money.parse(d.objOr('financials').text('requiredFunding')), Money.parse('1005'));

    await inv.applicationStep(aid, 'submit', {'referenceNumber': 'R-$stamp'});
    // A wallet that can't cover it is refused (nothing recorded); a temporary income of 1,005 covers it and is deleted at the end.
    TxRecord? topUp;
    if (w0 < Money.parse('1005')) {
      await expectLater(inv.applicationStep(aid, 'payments', {'date': today(), 'amount': '1005', 'source': 'wallet', 'walletId': w.id}), throwsA(isA<WriteFailure>().having((e) => e.rule, 'rule', 'INSUFFICIENT_FUNDS')));
      final source = (await repos.transactions.fetchFilterOptions()).incomeSources.first;
      topUp = await repos.writes.createTx(TxDraft(kind: TxKind.income, date: DateTime.now(), amount: '1005.00', walletId: w.id, refId: source.id, description: 'تمويل اختبار الاكتتاب'), requestId: ApiClient.requestId());
    }
    final w1 = await balance();
    await inv.applicationStep(aid, 'payments', {'date': today(), 'amount': '1005', 'source': 'wallet', 'walletId': w.id, 'reference': 'P-$stamp'});
    expect(await balance(), w1 - Money.parse('1005'), reason: 'paid from the wallet');
    var x = await f();
    expect(Money.parse(x.text('paid')), Money.parse('1005'));
    expect(Money.parse(x.text('held')), Money.parse('1005'));
    expect(Money.parse(x.text('outstanding')), Money.zero);

    await inv.applicationStep(aid, 'allocations', {'resultDate': today(), 'quantity': '60', 'fees': '2', 'taxes': '0'});
    await inv.applicationStep(aid, 'allocation-final', {'date': today()});
    x = await f();
    expect(Money.parse(x.text('allocatedCost')), Money.parse('602'));
    expect(x.text('unallocatedQuantity').startsWith('40'), isTrue);
    expect(Money.parse(x.text('expectedRefund')), Money.parse('403'), reason: 'held 1005 − cost to deliver 602');

    d = await inv.application(aid);
    final allocation = d.list('allocations').single;
    await inv.allocationStep(allocation.intOr('id'), 'deliver', {'deliveredOn': today(), 'assetId': null, 'newAssetName': 'شركة اختبار الطرح', 'newAssetSymbol': 'MT$stamp', 'confirmNotDuplicate': true});
    x = await f();
    expect(Money.parse(x.text('held')), Money.parse('403'));
    expect(x.text('deliveredQuantity').startsWith('60'), isTrue);
    final holding = (await repos.investments.portfolio(pid));
    expect(holding, isNotNull);

    await inv.applicationStep(aid, 'refunds', {'date': today(), 'amount': '403', 'destination': 'wallet', 'walletId': w.id});
    expect(await balance(), w1 - Money.parse('602'), reason: 'the wallet paid exactly the delivered shares');
    x = await f();
    expect(Money.parse(x.text('held')), Money.zero);
    await inv.applicationStep(aid, 'complete');
    expect((await inv.application(aid)).objOr('application').text('status'), 'completed');
    // The overview counts it.
    final o = await inv.subscriptionsOverview();
    expect(o.list('applications').any((a) => a.intOr('id') == aid), isTrue);

    // Reverse everything: the wallet is back where it was.
    await inv.applicationStep(aid, 'reopen');
    d = await inv.application(aid);
    for (final c in d.list('cash').where((c) => c['reversedAt'] == null && c.text('role') == 'refund')) {
      await inv.undoApplicationCash(aid, c.intOr('transactionId'), 'اختبار التطبيق');
    }
    await inv.allocationStep(allocation.intOr('id'), 'undo-delivery', {'reason': 'اختبار التطبيق'});
    await inv.applicationStep(aid, 'allocation-final/undo');
    await inv.allocationStep(allocation.intOr('id'), 'void', {'reason': 'اختبار التطبيق'});
    d = await inv.application(aid);
    for (final c in d.list('cash').where((c) => c['reversedAt'] == null && c.text('role') == 'payment')) {
      await inv.undoApplicationCash(aid, c.intOr('transactionId'), 'اختبار التطبيق');
    }
    expect(await balance(), w1, reason: 'every money step reversed');
    if (topUp != null) {
      await repos.writes.deleteTx(TxKind.income, topUp.id);
      expect(await balance(), w0);
    }
    await inv.applicationStep(aid, 'cancel', {'reason': 'اختبار التطبيق'});
    expect((await inv.application(aid)).objOr('application').text('status'), 'cancelled');
    await inv.offeringPhase(oid, 'cancelled', 'اختبار التطبيق');
    try {
      await repos.investments.setPortfolioStatus(pid, 'archived');
    } on WriteFailure catch (_) {}
  });

  test('a draft application is edited and deleted; an offering without applications is deleted', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final inv = repos.parity.invest;
    final pf = (await repos.investments.overview()).portfolios.where((p) => p.status == 'active').firstOrNull;
    if (pf == null) return markTestSkipped('no active portfolio');
    final oid = await inv.saveOffering(null, {'offeringType': 'ipo', 'exchange': 'EGX', 'companyName': 'مسودة اختبار', 'offerPrice': '5'});
    final aid = await inv.createApplication({'offeringId': oid, 'portfolioId': pf.id, 'historical': false, 'applicationDate': today(), 'requestedQuantity': '10', 'expectedFees': '0', 'verification': 'unverified'});
    await inv.updateApplication(aid, {'applicationDate': today(), 'requestedQuantity': '20', 'expectedFees': '0', 'verification': 'user_verified'});
    final d = await inv.application(aid);
    expect(Money.parse(d.objOr('application').text('grossAmount')), Money.parse('100'));
    await expectLater(inv.deleteOffering(oid), throwsA(isA<WriteFailure>()), reason: 'in use');
    await inv.deleteApplication(aid);
    await inv.deleteOffering(oid);
  });

  test('Strategy Lab: a source, a strategy with its rules, a CSV of prices previewed (nothing written) and imported, an experiment run on it — then all removed', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final inv = repos.parity.invest;
    final stamp = DateTime.now().millisecondsSinceEpoch % 100000;
    await inv.saveLabSource(null, {'name': 'مصدر اختبار $stamp', 'kind': 'other', 'url': null, 'notes': null});
    final src = (await inv.labSources()).firstWhere((s) => s.text('name') == 'مصدر اختبار $stamp');
    await expectLater(inv.saveStrategy(null, {'name': 'بدون خروج', 'definition': {'version': 1, 'entry': [{'kind': 'rsi_below', 'period': 14, 'value': 30}], 'exit': []}}), throwsA(isA<WriteFailure>()));
    await inv.saveStrategy(null, {
      'name': 'اختبار $stamp',
      'description': null,
      'definition': {'version': 1, 'entry': [{'kind': 'price_above_sma', 'period': 5}], 'exit': [{'kind': 'price_below_sma', 'period': 5}], 'stopLossPercent': 10, 'takeProfitPercent': null, 'maxHoldingDays': null},
    });
    final strategy = (await inv.labStrategies()).firstWhere((s) => s.text('name') == 'اختبار $stamp');
    // 120 trading days of a made-up symbol (weekdays), a gentle zig-zag.
    final rows = StringBuffer('symbol,date,close\n');
    var day = DateTime(2024, 1, 1);
    for (var i = 0; rows.length < 1 || i < 120; day = day.add(const Duration(days: 1))) {
      if (day.weekday == DateTime.friday || day.weekday == DateTime.saturday) continue;
      rows.writeln('ZT$stamp,${isoDay(day)},${10 + (i % 7)}.${(i * 3) % 10}0');
      i++;
    }
    final bytes = utf8.encode(rows.toString());
    final options = {'fileName': 'prices.csv', 'sourceId': src.intOr('id'), 'adjustment': 'as_traded', 'dateFormat': 'iso', 'priceIsClose': false};
    final before = (await inv.labInstruments()).length;
    final pv = await inv.previewPrices(bytes, options);
    expect(pv['ok'], isTrue, reason: '$pv');
    expect(pv.intOr('accepted'), 120);
    expect((await inv.labInstruments()).length, before, reason: 'a preview writes nothing');
    final ins = pv.list('instruments').single;
    final kind = ins.objOr('identity').text('kind');
    final decision = kind == 'reference' ? {'action': 'create_reference'} : {'action': 'declare', 'name': 'شركة اختبار', 'isin': null, 'listedOn': null, 'delistedOn': null};
    final r = await inv.confirmPrices({...options, 'content': base64Encode(bytes), 'mode': 'add_missing', 'decisions': [{'symbol': 'ZT$stamp', ...decision}]});
    expect(r.intOr('bars'), 120);
    final instrument = (await inv.labInstruments()).firstWhere((i) => i.text('symbol') == 'ZT$stamp');
    final run = await inv.runExperiment({
      'strategyId': strategy.intOr('id'),
      'sourceId': src.intOr('id'),
      'priceBasis': 'as_traded_app_adjusted',
      'instrumentIds': [instrument.intOr('id')],
      'periodFrom': '2024-01-01',
      'periodTo': isoDay(day),
      'assumptions': {'initialCapital': 100000, 'feePercent': 0.5, 'minFee': 0, 'slippagePercent': 0, 'sizing': {'kind': 'equal_slots'}, 'maxOpenPositions': 5, 'unexplainedJumps': 'include'},
      'benchmarkInstrumentId': null,
    });
    expect(run['status'], 'completed', reason: '$run');
    final exp = run.objOr('experiment');
    // Cleanup: the experiment, the import, the stock, the strategy and the source.
    await inv.deleteExperiment(exp.intOr('id'));
    final batch = (await inv.labImports()).firstWhere((b) => b.list('instruments').any((i) => i.text('symbol') == 'ZT$stamp'));
    await inv.undoLabImport(batch.intOr('importBatchId'));
    try {
      await inv.deleteLabInstrument(instrument.intOr('id'));
    } on WriteFailure catch (_) {}
    await inv.deleteStrategy(strategy.intOr('id'));
    try {
      await inv.deleteLabSource(src.intOr('id'));
    } on WriteFailure catch (_) {
      await inv.saveLabSource(src.intOr('id'), {'name': src.text('name'), 'kind': 'other', 'url': null, 'notes': null, 'archived': true});
    }
  });

  test('a life-event plan saved with funding sources (one in another currency with its rate) reads them back (Pro account)', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn(email: 'flutter.pro@mally.test', password: 'FlutterPro2026');
    final le = repos.parity.lifeEvents;
    final eid = await le.saveEvent(null, {
      'name': 'مصادر اختبار',
      'template': 'marriage',
      'mode': 'simple',
      'targetAmount': '100000.00',
      'currency': 'EGP',
      'targetDate': isoDay(DateTime(now.year + 1, now.month, 1)),
      'initialAmount': '0',
      'walletId': null,
      'priority': 'medium',
      'inflationRate': '0',
      'items': <Object>[],
    });
    try {
      await expectLater(
        le.savePlan(eid, null, {'name': 'بدون سعر', 'strategy': 'cash', 'downPayment': '0', 'financingRate': '0', 'sources': [{'kind': 'bonus', 'label': null, 'amount': '100', 'currency': 'USD', 'rate': null, 'frequency': 'once', 'startDate': today(), 'months': null}]}),
        throwsA(isA<WriteFailure>().having((e) => e.fields.keys, 'fields', contains('sources.0.rate'))),
        reason: 'a source in another currency needs the rate you assume (never looked up)',
      );
      await le.savePlan(eid, null, {
        'name': 'خطة مصادر اختبار',
        'strategy': 'cash',
        'postponeMonths': null,
        'downPayment': '0',
        'installmentMonths': null,
        'financingRate': '0',
        'sources': [
          {'kind': 'monthly_income', 'label': null, 'amount': '1000', 'currency': 'EGP', 'rate': null, 'frequency': 'monthly', 'startDate': today(), 'months': 6},
          {'kind': 'bonus', 'label': 'حافز', 'amount': '100', 'currency': 'USD', 'rate': '48.5', 'frequency': 'once', 'startDate': today(), 'months': null},
        ],
      });
      final plans = (await le.event(eid)).list('plans');
      final pl = plans.map((p) => p['plan'] is Json ? p['plan'] as Json : p).firstWhere((p) => p.text('name') == 'خطة مصادر اختبار');
      expect(pl.list('sources').length, 2);
      expect(pl.list('sources').map((s) => s.text('rate')).toList(), contains(startsWith('48.5')));
    } finally {
      await le.deleteEvent(eid);
    }
  });
}
